"""Implementation of the `blood_bench` rule backed by `hermetic_launcher` and `blood_runner`."""

load("@hermetic_launcher//launcher:lib.bzl", "launcher")
load("@rules_cc//cc/common:cc_info.bzl", "CcInfo")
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
load("//blood/private/common:manifest.bzl", "parse_dep_caps")
load("//blood/private/providers:blood_package_info.bzl", "BloodPackageInfo")

DOC = """\
Runs Blood statistical benchmarks (`blood bench`) via `bazel run`.

Discovers and runs public `bench_*` functions (`pub fn bench_*(mut b: std.perf.Bencher) -> u64`)
in the target package or linked `lib`. Extra CLI flags (such as `--samples`, `--compare`,
`--json`, or `-k`) can be forwarded via `bazel run //pkg:my_bench -- --samples 5`.

A `BloodCheck` validation action is also registered so `bazel build //pkg:my_bench`
typechecks benchmarks without running them.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_bench")

blood_bench(
    name = "math_bench",
    srcs = ["math_bench.blood"],
    deps = [":math"],
)
```
"""

ATTRS = PACKAGE_ATTRS | {
    "lib": attr.label(
        doc = "Optional `blood_library` target under benchmark. Inherits its package namespace, sources, deps, and FFI config.",
        providers = [BloodPackageInfo],
    ),
    "filter": attr.string(
        doc = "Optional substring filter passed via `-k` to `blood bench`.",
        default = "",
    ),
    "samples": attr.int(
        doc = "Optional sample count (`--samples N`; 0 uses Blood's default).",
        default = 0,
    ),
    "warmup_ms": attr.int(
        doc = "Optional warmup duration in milliseconds (`--warmup-ms MS`; 0 uses Blood's default).",
        default = 0,
    ),
    "min_ms": attr.int(
        doc = "Optional minimum measurement duration in milliseconds (`--min-ms MS`; 0 uses Blood's default).",
        default = 0,
    ),
    "hw": attr.bool(
        doc = "Enable hardware performance counters (`--hw`).",
        default = False,
    ),
    "extra_args": attr.string_list(
        doc = "Additional flags passed verbatim to `blood bench`.",
        default = [],
    ),
    "env": attr.string_dict(
        doc = "Additional environment variables exposed when running the benchmark.",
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

def _blood_bench_impl(ctx):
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
        stage_kwargs = dict(root_pkg = pkg)
        extra_runfiles_targets = []

    staged_check = stage_blood_workspace(ctx, suffix = "bench_check", for_runfiles = False, **stage_kwargs)
    staged_run = stage_blood_workspace(ctx, suffix = "bench_run", for_runfiles = True, **stage_kwargs)

    check_marker, lint_marker = register_check_and_lint_actions(
        ctx,
        env_info = env_info,
        staged = staged_check,
    )

    bench_flags = []
    if ctx.attr.filter:
        bench_flags.extend(["-k", ctx.attr.filter])
    if ctx.attr.samples > 0:
        bench_flags.extend(["--samples", str(ctx.attr.samples)])
    if ctx.attr.warmup_ms > 0:
        bench_flags.extend(["--warmup-ms", str(ctx.attr.warmup_ms)])
    if ctx.attr.min_ms > 0:
        bench_flags.extend(["--min-ms", str(ctx.attr.min_ms)])
    if ctx.attr.hw:
        bench_flags.append("--hw")
    bench_flags.extend(ctx.attr.extra_args)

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
            "kind": "bench",
            "blood": toolchain.runfiles_blood_path,
            "std_store_sysroot": sysroot_rloc,
            "is_path_toolchain": toolchain.is_path_toolchain,
            "manifest": manifest_rloc,
            "target": staged_run.member_dir,
            "suite_name": str(ctx.label),
            "select_flags": [],
            "exec_flags": bench_flags,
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

blood_bench = rule(
    implementation = _blood_bench_impl,
    attrs = ATTRS,
    executable = True,
    fragments = FRAGMENTS,
    toolchains = TOOLCHAINS + [
        launcher.finalizer_toolchain_type,
        launcher.template_toolchain_type,
    ],
    doc = DOC,
)
