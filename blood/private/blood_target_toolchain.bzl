"""Implementation of the `blood_target_toolchain` rule."""

load("//blood/private/providers:blood_target_info.bzl", "BloodTargetInfo")

def _blood_target_toolchain_impl(ctx):
    info = BloodTargetInfo(
        triple = ctx.attr.triple,
        os = ctx.attr.os,
        cpu = ctx.attr.cpu,
        abi = ctx.attr.abi,
        exe_ext = ctx.attr.exe_ext,
        shared_lib_prefix = ctx.attr.shared_lib_prefix,
        shared_lib_ext = ctx.attr.shared_lib_ext,
        static_lib_prefix = ctx.attr.static_lib_prefix,
        static_lib_ext = ctx.attr.static_lib_ext,
        supports_staticlib = ctx.attr.supports_staticlib,
        is_wasm = ctx.attr.os == "wasm",
    )

    out = ctx.actions.declare_file(ctx.label.name + ".json")
    ctx.actions.write(out, json.encode(info), is_executable = False)

    template_variables = platform_common.TemplateVariableInfo({
        "BLOOD_TARGET": info.triple,
    })
    default = DefaultInfo(files = depset([out]))
    toolchain_info = platform_common.ToolchainInfo(
        blood_target_info = info,
        template_variables = template_variables,
        default = default,
    )

    return [
        default,
        info,
        toolchain_info,
        template_variables,
    ]

blood_target_toolchain = rule(
    implementation = _blood_target_toolchain_impl,
    attrs = {
        "triple": attr.string(
            doc = "Canonical LLVM target triple passed to `blood build --target`.",
            mandatory = True,
        ),
        "os": attr.string(
            doc = "Target OS family.",
            mandatory = True,
            values = ["linux", "macos", "windows", "wasm", "ios", "android"],
        ),
        "cpu": attr.string(
            doc = "Target CPU architecture.",
            mandatory = True,
            values = ["x86_64", "aarch64", "wasm32"],
        ),
        "abi": attr.string(
            doc = "Target ABI.",
            default = "",
        ),
        "exe_ext": attr.string(
            doc = "Executable filename extension (e.g. ``, `.exe`, `.wasm`).",
            default = "",
        ),
        "shared_lib_prefix": attr.string(
            doc = "Shared library filename prefix.",
            default = "lib",
        ),
        "shared_lib_ext": attr.string(
            doc = "Shared library filename extension.",
            mandatory = True,
        ),
        "static_lib_prefix": attr.string(
            doc = "Static library filename prefix.",
            default = "lib",
        ),
        "static_lib_ext": attr.string(
            doc = "Static library filename extension.",
            default = ".a",
        ),
        "supports_staticlib": attr.bool(
            doc = "Whether Blood supports `--emit staticlib` for this target.",
            default = True,
        ),
    },
    doc = """\
Defines a Blood compilation target configuration (LLVM triple and artifact naming).

Decouples the target platform from the Blood compiler's execution platform so
cross-compilation targets can be registered independently of host SDK binaries.
""",
)
