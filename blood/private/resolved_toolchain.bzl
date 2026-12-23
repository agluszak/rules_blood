"""Alias rule exposing the resolved Blood compiler toolchain."""

def _resolved_toolchain_impl(ctx):
    toolchain_info = ctx.toolchains["//blood:toolchain_type"]
    return [
        toolchain_info,
        toolchain_info.default,
        toolchain_info.blood_toolchain_info,
        toolchain_info.template_variables,
    ]

resolved_toolchain = rule(
    implementation = _resolved_toolchain_impl,
    toolchains = ["//blood:toolchain_type"],
    doc = "Exposes the concrete resolved Blood compiler toolchain for the current execution platform.",
)
