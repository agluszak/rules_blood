"""Implementation of the `blood_test` rule backed by `hermetic_launcher` and `blood_runner`."""

load("@hermetic_launcher//launcher:lib.bzl", "launcher")
load("@rules_cc//cc/common:cc_info.bzl", "CcInfo")
load("//blood/private:settings.bzl", "SANITIZER_VALUES")
load(
    "//blood/private/common:blood_build.bzl",
    "FRAGMENTS",
    "PACKAGE_ATTRS",
    "TOOLCHAINS",
    "collect_blood_package",
    "collect_runfiles",
    "register_check_and_lint_actions",
    "resolve_tool_env",
    "stage_blood_workspace",
)
load("//blood/private/common:manifest.bzl", "UNCONSTRAINED_CAPS", "parse_dep_caps", "validate_caps")
load("//blood/private/providers:blood_package_info.bzl", "BloodPackageInfo")

DOC = """\
Runs Blood unit, property, and model-checking tests under `bazel test`.

Supports two idiomatic styles:
1. **White-box / inline library testing**: set `lib = ":my_lib"` (optionally
   adding sibling `*_tests.blood` files in `srcs` and test-only `deps`).
   Tests run inside `my_lib`'s package namespace and can access `priv` items.
2. **Standalone integration tests**: omit `lib`, provide test `.blood` files
   in `srcs` and dependencies in `deps`.

Bazel's `--test_filter=<substr>`, Bazel test sharding (`shard_count`), and
JUnit XML (`XML_OUTPUT_FILE`) are supported natively via `hermetic_launcher`
and the pure-Blood `blood_runner` (no POSIX shell required). A `BloodCheck`
validation action is also registered so `bazel build //pkg:my_test` catches
type and ownership errors early.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_test")

blood_test(
    name = "math_test",
    lib = ":math",
)
```
"""

ATTRS = PACKAGE_ATTRS | {
    "lib": attr.label(
        doc = "Optional `blood_library` target under test. Inherits its package name, sources, deps, capabilities, and FFI config for white-box testing.",
        providers = [BloodPackageInfo],
    ),
    "test_caps": attr.string_list(
        doc = "Additional Blood capabilities granted only during test execution (`test_caps:` in `package.blood`).",
        default = UNCONSTRAINED_CAPS,
    ),
    "engine": attr.string(
        doc = "Blood test execution engine (`auto`, `vm`, or `native`).",
        default = "auto",
        values = ["auto", "vm", "native"],
    ),
    "mode": attr.string(
        doc = "Override test build mode (`dev` or `release`). Leave empty to follow `//blood/settings:mode`.",
        default = "",
        values = ["", "dev", "release"],
    ),
    "guard": attr.string(
        doc = "Enable Blood guard allocator (`off`, `on`, or `underflow`).",
        default = "off",
        values = ["off", "on", "underflow"],
    ),
    "sanitizer": attr.string(
        doc = "Override sanitizer (`none`, `asan`, `tsan`, `ubsan`).",
        default = "",
        values = [""] + SANITIZER_VALUES,
    ),
    "filter": attr.string_list(
        doc = "Substring filters passed via `-k` to `blood test`.",
        default = [],
    ),
    "exact": attr.bool(
        doc = "Pass `--exact` so `-k` filters match test names verbatim.",
        default = False,
    ),
    "blood_tags": attr.string_list(
        doc = "Select only Blood tests carrying these tags (`--tag`).",
        default = [],
    ),
    "skip_blood_tags": attr.string_list(
        doc = "Skip Blood tests carrying these tags (`--skip-tag`).",
        default = [],
    ),
    "seed": attr.string(
        doc = "Deterministic property-test seed (`--seed`).",
        default = "",
    ),
    "seeds": attr.string(
        doc = "Property-test seed batch (`--seeds N` or `START:COUNT`).",
        default = "",
    ),
    "fuzz": attr.string(
        doc = "Enable fuzz search budget passed via `--fuzz` (e.g. `'50'` candidates or `'10s'`).",
        default = "",
    ),
    "trials": attr.int(
        doc = "Number of property-test trials (`--trials`, 0 uses Blood default).",
        default = 0,
    ),
    "shrink_probes": attr.int(
        doc = "Maximum property-test shrink probes (`--shrink-probes`, 0 uses Blood default).",
        default = 0,
    ),
    "all_reaching": attr.bool(
        doc = "Pass `--all-reaching` to lift Blood's 500-test default cap.",
        default = True,
    ),
    "show_output": attr.bool(
        doc = "Pass `--show-output` to print captured stdout/stderr for passing tests.",
        default = False,
    ),
    "fail_fast": attr.bool(
        doc = "Stop on the first failing test (`--fail-fast`).",
        default = False,
    ),
    "extra_args": attr.string_list(
        doc = "Additional flags passed verbatim to `blood test`.",
        default = [],
    ),
    "env": attr.string_dict(
        doc = "Additional environment variables exposed to the test process.",
        default = {},
    ),
    "_blood_runner": attr.label(
        default = Label("//blood/private/tools:blood_runner"),
        executable = True,
        cfg = "target",
    ),
}

def _execroot_to_runfiles(workspace_name, path):
    if not path or path.startswith("/"):
        return path
    if path.startswith("external/"):
        return path[len("external/"):]
    return workspace_name + "/" + path

def _collect_extra_deps_for_lib(ctx, base_pkg):
    blood_deps = []
    blood_dep_by_label = {}
    cdeps = []

    for dep in ctx.attr.deps:
        if BloodPackageInfo in dep:
            info = dep[BloodPackageInfo]
            if info.owner == base_pkg.owner:
                continue
            blood_deps.append(info)
            blood_dep_by_label[dep.label] = info
        elif CcInfo in dep:
            cdeps.append(dep[CcInfo])

    parsed_dep_caps = {}
    for dep_target, raw_caps in ctx.attr.dep_caps.items():
        if dep_target.label not in blood_dep_by_label:
            fail("{}: `dep_caps` key '{}' must also appear in `deps`.".format(ctx.label, dep_target.label))
        derr, dcaps = parse_dep_caps(raw_caps)
        if derr != None:
            fail("{}: {}".format(ctx.label, derr))
        parsed_dep_caps[dep_target.label] = dcaps

    dep_specs = [
        struct(
            name = info.name,
            caps = tuple(parsed_dep_caps[info.owner]) if info.owner in parsed_dep_caps else (info.caps if info.caps != None else ()),
            allow_ffi = info.has_ffi,
            allow_callbacks = (),
        )
        for info in blood_deps
    ]
    return blood_deps, dep_specs, cdeps

def _blood_test_impl(ctx):
    tcap_err, normalized_test_caps = validate_caps(ctx.attr.test_caps, attr_name = "test_caps")
    if tcap_err != None:
        fail("{}: {}".format(ctx.label, tcap_err))

    env_info = resolve_tool_env(ctx)

    if ctx.attr.lib != None:
        base_pkg = ctx.attr.lib[BloodPackageInfo]
        extra_blood_deps, extra_dep_specs, extra_cdeps = _collect_extra_deps_for_lib(ctx, base_pkg)
        stage_kwargs = dict(
            root_pkg = base_pkg,
            extra_root_srcs = ctx.files.srcs,
            extra_root_c_srcs = ctx.files.c_srcs,
            extra_root_c_hdrs = ctx.files.c_hdrs,
            extra_root_extra_srcs = ctx.files.extra_srcs,
            extra_root_bazel_package = ctx.label.package,
            extra_root_deps = extra_blood_deps,
            extra_root_dep_specs = extra_dep_specs,
            extra_root_cdeps = extra_cdeps,
            extra_root_test_caps = normalized_test_caps,
            extra_root_ffi_symbols = ctx.attr.ffi_symbols,
            extra_root_allow_libc = ctx.attr.allow_libc,
            extra_root_c_flags = ctx.attr.c_flags,
            extra_root_include_dirs = ctx.attr.include_dirs,
            extra_root_libs = ctx.attr.libs,
            extra_root_lib_dirs = ctx.attr.lib_dirs,
            extra_root_frameworks = ctx.attr.frameworks,
            extra_root_ld_flags = ctx.attr.ld_flags,
        )
        extra_runfiles_targets = [ctx.attr.lib]
    else:
        pkg = collect_blood_package(ctx)
        stage_kwargs = dict(
            root_pkg = pkg,
            extra_root_test_caps = normalized_test_caps,
        )
        extra_runfiles_targets = []

    staged_check = stage_blood_workspace(ctx, suffix = "test_check", for_runfiles = False, **stage_kwargs)
    staged_run = stage_blood_workspace(ctx, suffix = "test_run", for_runfiles = True, **stage_kwargs)

    check_marker, lint_marker = register_check_and_lint_actions(
        ctx,
        env_info = env_info,
        staged = staged_check,
    )

    if ctx.attr.trials > 0 and (ctx.attr.seed or ctx.attr.seeds or ctx.attr.fuzz):
        fail("{}: `trials` cannot combine with `seed`, `seeds`, or `fuzz`.".format(ctx.label))

    mode = ctx.attr.mode or env_info.settings.mode
    sanitizer = ctx.attr.sanitizer or env_info.settings.sanitizer
    has_search_cases = bool(ctx.attr.seed or ctx.attr.seeds or ctx.attr.fuzz)
    select_flags = []
    if ctx.attr.all_reaching and not has_search_cases:
        select_flags.append("--all-reaching")
    if ctx.attr.exact:
        select_flags.append("--exact")
    for flt in ctx.attr.filter:
        select_flags.extend(["-k", flt])
    for tag in ctx.attr.blood_tags:
        select_flags.extend(["--tag", tag])
    for stag in ctx.attr.skip_blood_tags:
        select_flags.extend(["--skip-tag", stag])

    exec_flags = ["--release" if mode == "release" else "--dev"]
    if ctx.attr.engine != "auto":
        exec_flags.extend(["--engine", ctx.attr.engine])
    if ctx.attr.guard == "on":
        exec_flags.append("--guard")
    elif ctx.attr.guard == "underflow":
        exec_flags.append("--guard=underflow")
    if sanitizer and sanitizer != "none":
        exec_flags.append("--" + sanitizer)
    if ctx.attr.show_output:
        exec_flags.append("--show-output")
    if ctx.attr.fail_fast:
        exec_flags.append("--fail-fast")
    if ctx.attr.seed:
        exec_flags.extend(["--seed", ctx.attr.seed])
    if ctx.attr.seeds:
        exec_flags.extend(["--seeds", ctx.attr.seeds])
    if ctx.attr.fuzz:
        exec_flags.extend(["--fuzz", ctx.attr.fuzz])
    if ctx.attr.trials > 0:
        exec_flags.extend(["--trials", str(ctx.attr.trials)])
    if ctx.attr.shrink_probes > 0:
        exec_flags.extend(["--shrink-probes", str(ctx.attr.shrink_probes)])
    exec_flags.extend(ctx.attr.extra_args)

    toolchain = env_info.toolchain
    sysroot_rloc = (
        toolchain.std_store_dir if toolchain.is_path_toolchain else toolchain.runfiles_std_store_dir + "/sysroot.k2"
    )
    short = staged_run.manifest_file.short_path
    manifest_rloc = short[3:] if short.startswith("../") else ctx.workspace_name + "/" + short

    config_file = ctx.actions.declare_file(ctx.label.name + ".runner.json")
    ctx.actions.write(
        output = config_file,
        content = json.encode({
            "kind": "test",
            "blood": toolchain.runfiles_blood_path,
            "std_store_sysroot": sysroot_rloc,
            "is_path_toolchain": toolchain.is_path_toolchain,
            "manifest": manifest_rloc,
            "target": staged_run.member_dir,
            "suite_name": str(ctx.label),
            "select_flags": select_flags,
            "exec_flags": exec_flags,
            "cc": _execroot_to_runfiles(ctx.workspace_name, env_info.cc_path),
            "ld": _execroot_to_runfiles(ctx.workspace_name, env_info.ld),
            "wasm_ld": _execroot_to_runfiles(ctx.workspace_name, env_info.wasm_ld),
            "cpu": env_info.cpu,
            "musl_sysroot": _execroot_to_runfiles(ctx.workspace_name, env_info.musl_sysroot),
        }),
    )

    runner = ctx.actions.declare_file(ctx.label.name + env_info.target.exe_ext)
    launcher.entrypoint(ctx.executable._blood_runner).runfiles(config_file).compile(
        ctx,
        output_file = runner,
        build_mode = "prebuilt",
        export_runfiles_env = "always",
    )

    base_runfiles = collect_runfiles(ctx)
    extra_rfs = [t[DefaultInfo].default_runfiles for t in extra_runfiles_targets] + [
        ctx.attr._blood_runner[DefaultInfo].default_runfiles,
    ]
    tool_runfiles = ctx.runfiles(
        files = [ctx.executable._blood_runner, config_file],
        transitive_files = depset(
            transitive = [
                toolchain.all_files,
                env_info.cc_tool_files,
                staged_run.input_files,
            ],
        ),
    )
    runfiles = base_runfiles.merge(tool_runfiles).merge_all(extra_rfs)

    providers = [
        DefaultInfo(
            executable = runner,
            files = depset([runner]),
            runfiles = runfiles,
        ),
        OutputGroupInfo(
            _validation = depset([check_marker]),
            blood_check = depset([check_marker]),
            blood_lint = depset([lint_marker]),
        ),
    ]
    if ctx.attr.env:
        expanded_env = {
            k: ctx.expand_location(v, targets = ctx.attr.data)
            for k, v in ctx.attr.env.items()
        }
        providers.append(RunEnvironmentInfo(environment = expanded_env))

    return providers

blood_test = rule(
    implementation = _blood_test_impl,
    attrs = ATTRS,
    test = True,
    fragments = FRAGMENTS,
    toolchains = TOOLCHAINS + [
        launcher.finalizer_toolchain_type,
        launcher.template_toolchain_type,
    ],
    doc = DOC,
)
