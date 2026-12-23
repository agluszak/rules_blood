"""Implementation of the `blood_static_library` rule."""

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
Builds a C-ABI static library archive (`.a`) from Blood `@export` functions.

Produces a static archive and (by default) an auto-generated C11 header via
`blood build --emit staticlib --emit-header`, and exposes both through `CcInfo`
so `cc_binary` and `cc_library` targets can depend on it directly.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_static_library")

blood_static_library(
    name = "capi",
    srcs = ["lib.blood"],
    ffi_symbols = ["blood_add"],
)
```
"""

ATTRS = PACKAGE_ATTRS | BUILD_MODE_ATTRS | {
    "target_scope": attr.string(
        doc = "Blood package or namespace scope whose `@export` definitions are compiled (defaults to `<package_name>`).",
        default = "",
    ),
    "emit_header": attr.bool(
        doc = "Emit a generated C11 header (`--emit-header`) and expose it via `CcInfo` and the `header` output group.",
        default = True,
    ),
    "header_name": attr.string(
        doc = "Filename for the generated C header (defaults to `<name>.h`).",
        default = "",
    ),
    "rt_prefix": attr.string(
        doc = "Optional runtime symbol prefix passed via `--rt-prefix` to avoid symbol collisions across multiple embedded Blood archives.",
        default = "",
    ),
}

def _archive_filename(name, target):
    prefix = target.static_lib_prefix
    if prefix and not name.startswith(prefix):
        stem = prefix + name
    else:
        stem = name
    return stem + target.static_lib_ext

def _blood_static_library_impl(ctx):
    env_info = resolve_tool_env(ctx)
    if not env_info.target.supports_staticlib:
        fail("{}: Blood does not support `--emit staticlib` for target '{}'.".format(
            ctx.label,
            env_info.target.triple,
        ))

    pkg = collect_blood_package(ctx)
    scope = ctx.attr.target_scope or pkg.name
    staged = stage_blood_workspace(ctx, root_pkg = pkg, suffix = "staticlib")

    archive_file = ctx.actions.declare_file(_archive_filename(ctx.label.name, env_info.target))
    header_file = None
    outputs = [archive_file]
    if ctx.attr.emit_header:
        header_file = ctx.actions.declare_file(ctx.attr.header_name or (ctx.label.name + ".h"))
        outputs.append(header_file)

    build_flags = resolve_build_flags(ctx, env_info)
    if ctx.attr.rt_prefix:
        build_flags.extend(["--rt-prefix", ctx.attr.rt_prefix])

    register_blood_action(
        ctx,
        env_info = env_info,
        staged = staged,
        blood_args = ["build", scope, "--emit", "staticlib"] + build_flags,
        outputs = outputs,
        out_file = archive_file,
        header_file = header_file,
        pgo_profile = ctx.file.pgo_profile,
        mnemonic = "BloodStaticLibrary",
        progress_message = "Building Blood static library %{label}",
    )

    check_marker, lint_marker = register_check_and_lint_actions(
        ctx,
        env_info = env_info,
        staged = staged,
    )

    default_outputs = [archive_file] + ([header_file] if header_file != None else [])
    output_groups = {
        "blood_check": depset([check_marker]),
        "blood_lint": depset([lint_marker]),
    }
    if header_file != None:
        output_groups["header"] = depset([header_file])

    providers = [
        DefaultInfo(
            files = depset(default_outputs),
            runfiles = collect_runfiles(ctx),
        ),
        pkg,
        OutputGroupInfo(**output_groups),
    ]

    cc_info = cc_helper.create_blood_cc_info(
        ctx,
        env_info.cc_toolchain,
        env_info.feature_configuration,
        static_library = archive_file,
        header = header_file,
        transitive_cc_infos = pkg.transitive_cdeps.to_list(),
    )
    if cc_info != None:
        providers.append(cc_info)

    return providers

blood_static_library = rule(
    implementation = _blood_static_library_impl,
    attrs = ATTRS,
    fragments = FRAGMENTS,
    toolchains = TOOLCHAINS,
    doc = DOC,
)
