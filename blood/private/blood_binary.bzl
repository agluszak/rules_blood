"""Implementation of the `blood_binary` rule."""

load(
    "//blood/private/common:blood_build.bzl",
    "BUILD_MODE_ATTRS",
    "FRAGMENTS",
    "PACKAGE_ATTRS",
    "TOOLCHAINS",
    "collect_blood_package",
    "collect_runfiles",
    "register_blood_action",
    "register_check_and_lint_actions",
    "resolve_build_flags",
    "resolve_tool_env",
    "stage_blood_workspace",
)

DOC = """\
Builds a native or WebAssembly executable from Blood sources.

Build with `bazel build //pkg:app` and run with `bazel run //pkg:app`.

Additional output groups:
- `--output_groups=blood_ir`: Emit the compiler's LLVM IR shard directory (`--emit ir`).
- `--output_groups=blood_check`: Run `blood check` without linking.
- `--output_groups=blood_lint`: Run `blood lint`.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_binary")

blood_binary(
    name = "hello",
    srcs = ["main.blood"],
    deps = [":math"],
)
```
"""

ATTRS = PACKAGE_ATTRS | BUILD_MODE_ATTRS | {
    "entry": attr.string(
        doc = "Qualified Blood entry function (defaults to `<package_name>.main`).",
        default = "",
    ),
    "export_rt": attr.bool(
        doc = "Pass `--export-rt` to export the Blood runtime symbols for pairing with hot-reload `dylib` plugins.",
        default = False,
    ),
    "env": attr.string_dict(
        doc = "Environment variables applied when executing the binary via `bazel run`.",
        default = {},
    ),
}

def _blood_binary_impl(ctx):
    pkg = collect_blood_package(ctx)
    entry = ctx.attr.entry or "{}.main".format(pkg.name)
    env_info = resolve_tool_env(ctx)
    staged = stage_blood_workspace(ctx, root_pkg = pkg, suffix = "bin", entry = entry)

    exe_name = ctx.label.name + env_info.target.exe_ext
    exe_file = ctx.actions.declare_file(exe_name)

    build_flags = resolve_build_flags(ctx, env_info)
    if ctx.attr.export_rt:
        # Blood rejects combining `--emit exe` with `--export-rt`; `--export-rt`
        # selects the HostExport executable build kind directly.
        blood_args = ["build", entry, "--export-rt"] + build_flags
    else:
        blood_args = ["build", entry, "--emit", "exe"] + build_flags

    register_blood_action(
        ctx,
        env_info = env_info,
        staged = staged,
        blood_args = blood_args,
        outputs = [exe_file],
        out_file = exe_file,
        pgo_profile = ctx.file.pgo_profile,
        mnemonic = "BloodBinary",
        progress_message = "Building Blood binary %{label}",
    )

    ir_dir = ctx.actions.declare_directory(ctx.label.name + ".ir")
    ir_flags = resolve_build_flags(ctx, env_info)
    register_blood_action(
        ctx,
        env_info = env_info,
        staged = staged,
        blood_args = ["build", entry, "--emit", "ir"] + ir_flags,
        outputs = [ir_dir],
        out_file = ir_dir,
        is_ir = True,
        mnemonic = "BloodEmitIr",
        progress_message = "Emitting Blood LLVM IR %{label}",
    )

    check_marker, lint_marker = register_check_and_lint_actions(
        ctx,
        env_info = env_info,
        staged = staged,
    )

    runfiles = collect_runfiles(ctx, direct_files = [])
    providers = [
        DefaultInfo(
            executable = exe_file,
            files = depset([exe_file]),
            runfiles = runfiles,
        ),
        pkg,
        OutputGroupInfo(
            blood_ir = depset([ir_dir]),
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

blood_binary = rule(
    implementation = _blood_binary_impl,
    attrs = ATTRS,
    executable = True,
    fragments = FRAGMENTS,
    toolchains = TOOLCHAINS,
    doc = DOC,
)
