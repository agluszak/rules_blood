"""Implementation of the `blood_shared_library` rule."""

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
load("//blood/private/common:cc_helper.bzl", "cc_helper")

DOC = """\
Builds a shared library (`cdylib` or Blood hot-reload `dylib`) from Blood sources.

With `emit = "cdylib"` (the default), builds a hidden-runtime C-ABI shared
library (`.so`, `.dylib`, `.dll`, or `.wasm`) plus an optional generated C11
header and exposes them via `CcInfo` for C/C++ consumers.

With `emit = "dylib"`, builds a Blood hot-reload dynamic image for a host
binary compiled with `export_rt = True`.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_shared_library")

blood_shared_library(
    name = "capi_shared",
    srcs = ["lib.blood"],
    ffi_symbols = ["blood_add"],
)
```
"""

ATTRS = PACKAGE_ATTRS | BUILD_MODE_ATTRS | {
    "emit": attr.string(
        doc = "Shared library kind: `cdylib` (C-ABI shared library) or `dylib` (Blood hot-reload image).",
        default = "cdylib",
        values = ["cdylib", "dylib"],
    ),
    "target_scope": attr.string(
        doc = "Package/namespace scope (`cdylib`) or entry function (`dylib`). Defaults to `<package_name>`.",
        default = "",
    ),
    "state_type": attr.string(
        doc = "Qualified state type passed via `--state-type` when `emit = 'dylib'`.",
        default = "",
    ),
    "emit_header": attr.bool(
        doc = "Emit a generated C11 header (`--emit-header`) for `cdylib` targets.",
        default = True,
    ),
    "header_name": attr.string(
        doc = "Filename for the generated C header (defaults to `<name>.h`).",
        default = "",
    ),
    "rt_prefix": attr.string(
        doc = "Optional runtime symbol prefix passed via `--rt-prefix` for `cdylib` targets.",
        default = "",
    ),
}

def _shared_filename(name, target):
    prefix = target.shared_lib_prefix
    if prefix and not name.startswith(prefix):
        stem = prefix + name
    else:
        stem = name
    return stem + target.shared_lib_ext

def _blood_shared_library_impl(ctx):
    env_info = resolve_tool_env(ctx)
    emit_kind = ctx.attr.emit
    if emit_kind == "dylib" and env_info.target.is_wasm:
        fail("{}: Blood does not support `--emit dylib` for target '{}'.".format(
            ctx.label,
            env_info.target.triple,
        ))

    pkg = collect_blood_package(ctx)
    scope = ctx.attr.target_scope or pkg.name
    staged = stage_blood_workspace(ctx, root_pkg = pkg, suffix = emit_kind)

    lib_file = ctx.actions.declare_file(_shared_filename(ctx.label.name, env_info.target))
    outputs = [lib_file]
    header_file = None
    if emit_kind == "cdylib" and ctx.attr.emit_header and not env_info.target.is_wasm:
        header_file = ctx.actions.declare_file(ctx.attr.header_name or (ctx.label.name + ".h"))
        outputs.append(header_file)
    state_abi_file = None
    if ctx.attr.state_type:
        state_abi_file = ctx.actions.declare_file(lib_file.basename + ".state-abi.json")
        outputs.append(state_abi_file)

    build_flags = resolve_build_flags(ctx, env_info)
    if ctx.attr.rt_prefix:
        build_flags.extend(["--rt-prefix", ctx.attr.rt_prefix])
    if ctx.attr.state_type:
        build_flags.extend(["--state-type", ctx.attr.state_type])

    register_blood_action(
        ctx,
        env_info = env_info,
        staged = staged,
        blood_args = ["build", scope, "--emit", emit_kind] + build_flags,
        outputs = outputs,
        out_file = lib_file,
        header_file = header_file,
        pgo_profile = ctx.file.pgo_profile,
        mnemonic = "BloodSharedLibrary",
        progress_message = "Building Blood shared library %{label}",
    )

    check_marker, lint_marker = register_check_and_lint_actions(
        ctx,
        env_info = env_info,
        staged = staged,
    )

    default_outputs = [lib_file]
    if header_file != None:
        default_outputs.append(header_file)
    if state_abi_file != None:
        default_outputs.append(state_abi_file)
    output_groups = {
        "library": depset([lib_file]),
        "blood_check": depset([check_marker]),
        "blood_lint": depset([lint_marker]),
    }
    if header_file != None:
        output_groups["header"] = depset([header_file])
    if state_abi_file != None:
        output_groups["state_abi"] = depset([state_abi_file])

    providers = [
        DefaultInfo(
            files = depset(default_outputs),
            runfiles = collect_runfiles(ctx, direct_files = [lib_file]),
        ),
        pkg,
        OutputGroupInfo(**output_groups),
    ]

    if emit_kind == "cdylib" and not env_info.target.is_wasm:
        cc_info = cc_helper.create_blood_cc_info(
            ctx,
            env_info.cc_toolchain,
            env_info.feature_configuration,
            dynamic_library = lib_file,
            header = header_file,
            transitive_cc_infos = pkg.transitive_cdeps.to_list(),
        )
        if cc_info != None:
            providers.append(cc_info)

    return providers

blood_shared_library = rule(
    implementation = _blood_shared_library_impl,
    attrs = ATTRS,
    fragments = FRAGMENTS,
    toolchains = TOOLCHAINS,
    doc = DOC,
)
