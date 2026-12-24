"""Collector rule for Blood build settings."""

load("@bazel_skylib//rules:common_settings.bzl", "BuildSettingInfo")
load("//blood/private/providers:blood_settings_info.bzl", "BloodSettingsInfo")

MODE_VALUES = ["auto", "dev", "release"]
OPT_VALUES = ["", "0", "1", "2", "3", "s", "z"]
LTO_VALUES = ["", "off", "thin", "full"]
SANITIZER_VALUES = ["none", "asan", "tsan", "ubsan"]
SYMBOLS_VALUES = ["auto", "on", "off"]
RUNNER_VALUES = ["sh", "blood"]

_COMPILATION_MODE_TO_BLOOD_MODE = {
    "dbg": "dev",
    "fastbuild": "dev",
    "opt": "release",
}

def _resolve_mode(ctx, mode):
    if mode != "auto":
        return mode
    comp_mode = ctx.var["COMPILATION_MODE"]
    if comp_mode not in _COMPILATION_MODE_TO_BLOOD_MODE:
        fail("Unrecognized Bazel compilation mode '{}'.".format(comp_mode))
    return _COMPILATION_MODE_TO_BLOOD_MODE[comp_mode]

def _resolve_symbols(ctx, symbols):
    if symbols == "on":
        return True
    if symbols == "off":
        return False
    if symbols == "auto":
        return ctx.var["COMPILATION_MODE"] == "dbg"
    fail("Unrecognized symbols setting '{}'.".format(symbols))

def validate_pgo(pgo):
    """Validate a Blood `--pgo` value (`off`, `generate`, `generate=<dir>`, `use=<path>`).

    Args:
        pgo: Raw PGO flag string.

    Returns:
        Error message string if invalid, or `None` if valid.
    """
    if not pgo or pgo in ("off", "generate"):
        return None
    if pgo.startswith("generate=") and len(pgo) > len("generate="):
        return None
    if pgo.startswith("use=") and len(pgo) > len("use="):
        return None
    return "Invalid Blood PGO setting '{}'; expected 'off', 'generate', 'generate=<dir>', or 'use=<path>'.".format(pgo)

def _blood_settings_impl(ctx):
    mode = _resolve_mode(ctx, ctx.attr.mode[BuildSettingInfo].value)
    opt = ctx.attr.opt[BuildSettingInfo].value
    lto = ctx.attr.lto[BuildSettingInfo].value
    pgo = ctx.attr.pgo[BuildSettingInfo].value
    sanitizer = ctx.attr.sanitizer[BuildSettingInfo].value
    symbols = _resolve_symbols(ctx, ctx.attr.symbols[BuildSettingInfo].value)

    if lto and lto != "off" and mode != "release":
        fail("--@rules_blood//blood/settings:lto='{}' requires release mode (use -c opt or --@rules_blood//blood/settings:mode=release).".format(lto))

    pgo_err = validate_pgo(pgo)
    if pgo_err != None:
        fail(pgo_err)

    info = BloodSettingsInfo(
        mode = mode,
        opt = opt,
        lto = lto,
        pgo = pgo,
        sanitizer = sanitizer,
        symbols = symbols,
        cpu = ctx.attr.cpu[BuildSettingInfo].value,
        cc = ctx.attr.cc[BuildSettingInfo].value,
        wasm_ld = ctx.attr.wasm_ld[BuildSettingInfo].value,
        ld = ctx.attr.ld[BuildSettingInfo].value,
        musl_sysroot = ctx.attr.musl_sysroot[BuildSettingInfo].value,
        check_libraries = ctx.attr.check_libraries[BuildSettingInfo].value,
        use_worker = ctx.attr.bootstrapped[BuildSettingInfo].value and ctx.attr.use_worker[BuildSettingInfo].value,
        runner = ctx.attr.runner[BuildSettingInfo].value if ctx.attr.bootstrapped[BuildSettingInfo].value else "sh",
        bootstrapped = ctx.attr.bootstrapped[BuildSettingInfo].value,
        bloodopts = ctx.attr.bloodopt[BuildSettingInfo].value,
    )

    out = ctx.actions.declare_file(ctx.label.name + ".json")
    ctx.actions.write(out, json.encode(info), is_executable = False)

    return [
        DefaultInfo(files = depset([out])),
        info,
    ]

blood_settings = rule(
    implementation = _blood_settings_impl,
    attrs = {
        "mode": attr.label(mandatory = True),
        "opt": attr.label(mandatory = True),
        "lto": attr.label(mandatory = True),
        "pgo": attr.label(mandatory = True),
        "sanitizer": attr.label(mandatory = True),
        "symbols": attr.label(mandatory = True),
        "cpu": attr.label(mandatory = True),
        "cc": attr.label(mandatory = True),
        "wasm_ld": attr.label(mandatory = True),
        "ld": attr.label(mandatory = True),
        "musl_sysroot": attr.label(mandatory = True),
        "check_libraries": attr.label(mandatory = True),
        "use_worker": attr.label(mandatory = True),
        "runner": attr.label(mandatory = True),
        "bootstrapped": attr.label(mandatory = True),
        "bloodopt": attr.label(mandatory = True),
    },
    doc = "Internal rule collecting all Blood build settings into a BloodSettingsInfo provider.",
)
