"""Platform transition helper building a Blood target for wasm32_unknown."""

def _wasm_transition_impl(_settings, attr):
    return {
        "//command_line_option:platforms": str(attr.platform),
    }

_wasm_transition = transition(
    implementation = _wasm_transition_impl,
    inputs = [],
    outputs = ["//command_line_option:platforms"],
)

def _wasm_build_impl(ctx):
    return [DefaultInfo(files = ctx.attr.target[0][DefaultInfo].files)]

wasm_build = rule(
    implementation = _wasm_build_impl,
    attrs = {
        "target": attr.label(
            cfg = _wasm_transition,
            mandatory = True,
        ),
        "platform": attr.label(
            default = Label("@rules_blood//blood/platforms:wasm32_unknown"),
        ),
    },
)
