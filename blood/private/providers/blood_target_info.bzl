"""BloodTargetInfo provider."""

BloodTargetInfo = provider(
    doc = "Resolved Blood compilation target triple and platform naming conventions.",
    fields = {
        "triple": "str: Canonical LLVM target triple accepted by `blood build --target`.",
        "os": "str: Target OS family (`linux`, `macos`, `windows`, `wasm`, `ios`, `android`).",
        "cpu": "str: Target CPU family (`x86_64`, `aarch64`, `wasm32`).",
        "abi": "str: Target ABI (`gnu`, `musl`, `msvc`, `wasip1`, `unknown`, or empty).",
        "exe_ext": "str: Executable file suffix (e.g. ``, `.exe`, `.wasm`).",
        "shared_lib_prefix": "str: Shared library filename prefix (e.g. `lib` or ``).",
        "shared_lib_ext": "str: Shared library filename suffix (e.g. `.so`, `.dylib`, `.dll`, `.wasm`).",
        "static_lib_prefix": "str: Static library filename prefix (e.g. `lib`).",
        "static_lib_ext": "str: Static library filename suffix (e.g. `.a`).",
        "supports_staticlib": "bool: Whether Blood supports `--emit staticlib` for this target.",
        "is_wasm": "bool: Whether this target compiles to WebAssembly.",
    },
)
