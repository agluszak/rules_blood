"""BloodSettingsInfo provider."""

BloodSettingsInfo = provider(
    doc = "Resolved Blood compilation settings derived from Bazel flags and build settings.",
    fields = {
        "mode": "str: Build profile (`dev` or `release`).",
        "opt": "str: Explicit optimization level (`0`, `1`, `2`, `3`, `s`, `z`), or empty for compiler default.",
        "lto": "str: LTO mode (`off`, `thin`, `full`), or empty for compiler default.",
        "pgo": "str: PGO mode (`off`, `generate`, `generate=<dir>`, `use=<path>`), or empty for compiler default.",
        "sanitizer": "str: Sanitizer mode (`none`, `asan`, `tsan`, `ubsan`).",
        "symbols": "bool: Whether to pass `--symbols` (DWARF debug info).",
        "cpu": "str: Value for `BLOOD_CPU` (e.g. `generic`), or empty for compiler default.",
        "cc": "str: Explicit Clang override for `BLOOD_CC`, or empty.",
        "wasm_ld": "str: Explicit `wasm-ld` override for `BLOOD_WASM_LD`, or empty.",
        "ld": "str: Explicit linker override for `BLOOD_LD`, or empty.",
        "musl_sysroot": "str: Explicit musl sysroot for `BLOOD_MUSL_SYSROOT`, or empty.",
        "check_libraries": "bool: Whether `blood_library` targets register `BloodCheck` validation actions.",
        "use_worker": "bool: Whether Blood compile/check/lint actions use the Bazel JSON multiplex persistent worker.",
        "runner": "str: Action runner backend when not using workers (`sh` or `blood`). Windows hosts always use `blood`.",
        "bootstrapped": "bool: False while building the internal tools that run Blood actions.",
        "bloodopts": "list[str]: Additional compiler flags appended to `blood build`.",
    },
)
