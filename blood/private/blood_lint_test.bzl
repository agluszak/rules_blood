"""Implementation of the `blood_lint_test` rule backed by `hermetic_launcher` and `blood_runner`."""

load("@hermetic_launcher//launcher:lib.bzl", "launcher")
load(
    "//blood/private/common:blood_build.bzl",
    "BLOOD_ONLY_TOOLCHAINS",
    "PACKAGE_ATTRS",
    "collect_blood_package",
    "resolve_tool_env",
    "stage_blood_workspace",
)
load("//blood/private/providers:blood_package_info.bzl", "BloodPackageInfo")

DOC = """\
Runs `blood lint` as a Bazel test target (`bazel test`).

Point `target` at a `blood_library`, `blood_binary`, `blood_static_library`, or
`blood_shared_library`, or provide `srcs` and `deps` directly.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_lint_test")

blood_lint_test(
    name = "math_lint_test",
    target = ":math",
)
```
"""

ATTRS = PACKAGE_ATTRS | {
    "target": attr.label(
        doc = "Optional Blood target (`BloodPackageInfo`) to lint.",
        providers = [BloodPackageInfo],
    ),
    "dead": attr.bool(
        doc = "Enable dead-code linting (`--dead`).",
        default = False,
    ),
    "entries": attr.string_list(
        doc = "Entry symbols for dead-code linting (`--entry`, requires `dead = True`).",
        default = [],
    ),
    "extra_args": attr.string_list(
        doc = "Additional flags passed to `blood lint`.",
        default = [],
    ),
    "_blood_runner": attr.label(
        default = Label("//blood/private/tools:blood_runner"),
        executable = True,
        cfg = "target",
    ),
}

def _blood_lint_test_impl(ctx):
    if ctx.attr.entries and not ctx.attr.dead:
        fail("{}: `entries` requires `dead = True`.".format(ctx.label))

    if ctx.attr.target != None:
        pkg = ctx.attr.target[BloodPackageInfo]
    else:
        pkg = collect_blood_package(ctx)

    env_info = resolve_tool_env(ctx, need_cc = False)
    staged_run = stage_blood_workspace(ctx, root_pkg = pkg, suffix = "lint_run", for_runfiles = True)

    lint_flags = []
    if ctx.attr.dead:
        lint_flags.append("--dead")
    for entry in ctx.attr.entries:
        lint_flags.extend(["--entry", entry])
    lint_flags.extend(ctx.attr.extra_args)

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
            "kind": "lint",
            "blood": toolchain.runfiles_blood_path,
            "std_store_sysroot": sysroot_rloc,
            "is_path_toolchain": toolchain.is_path_toolchain,
            "manifest": manifest_rloc,
            "target": staged_run.member_dir,
            "suite_name": str(ctx.label),
            "select_flags": [],
            "exec_flags": lint_flags,
            "cc": "",
            "ld": "",
            "wasm_ld": "",
            "cpu": "",
            "musl_sysroot": "",
        }),
    )

    runner = ctx.actions.declare_file(ctx.label.name + env_info.target.exe_ext)
    launcher.entrypoint(ctx.executable._blood_runner).runfiles(config_file).compile(
        ctx,
        output_file = runner,
        build_mode = "prebuilt",
        export_runfiles_env = "always",
    )

    runfiles = ctx.runfiles(
        files = [ctx.executable._blood_runner, config_file],
        transitive_files = depset(
            transitive = [
                toolchain.all_files,
                staged_run.input_files,
            ],
        ),
    ).merge(ctx.attr._blood_runner[DefaultInfo].default_runfiles)

    return [
        DefaultInfo(
            executable = runner,
            files = depset([runner]),
            runfiles = runfiles,
        ),
    ]

blood_lint_test = rule(
    implementation = _blood_lint_test_impl,
    attrs = ATTRS,
    test = True,
    toolchains = BLOOD_ONLY_TOOLCHAINS + [
        launcher.finalizer_toolchain_type,
        launcher.template_toolchain_type,
    ],
    doc = DOC,
)
