"""Alias rule exposing the resolved Blood target toolchain."""

def _resolved_target_toolchain_impl(ctx):
    toolchain_info = ctx.toolchains["//blood/target:toolchain_type"]
    return [
        toolchain_info,
        toolchain_info.default,
        toolchain_info.blood_target_info,
        toolchain_info.template_variables,
    ]

resolved_target_toolchain = rule(
    implementation = _resolved_target_toolchain_impl,
    toolchains = ["//blood/target:toolchain_type"],
    doc = "Exposes the concrete resolved Blood target toolchain for the current target platform.",
)
