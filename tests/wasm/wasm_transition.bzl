"""Test helper rule applying a platform transition to `//blood/platforms:wasm32_unknown`."""

def _wasm32_transition_impl(_settings, attr):
    return {
        "//command_line_option:platforms": str(attr.platform),
    }

_wasm32_transition = transition(
    implementation = _wasm32_transition_impl,
    inputs = [],
    outputs = ["//command_line_option:platforms"],
)

def _wasm_build_impl(ctx):
    target = ctx.attr.target[0]
    return [DefaultInfo(files = target[DefaultInfo].files)]

wasm_build = rule(
    implementation = _wasm_build_impl,
    attrs = {
        "target": attr.label(
            cfg = _wasm32_transition,
            mandatory = True,
        ),
        "platform": attr.label(
            default = Label("//blood/platforms:wasm32_unknown"),
        ),
    },
    doc = "Builds a Blood target under the `wasm32_unknown` target platform via a Bazel transition.",
)
