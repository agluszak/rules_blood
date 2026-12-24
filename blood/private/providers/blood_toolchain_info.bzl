"""BloodToolchainInfo provider."""

BloodToolchainInfo = provider(
    doc = "Resolved Blood compiler toolchain for the execution platform.",
    fields = {
        "blood_exe": "File | None: Hermetic `blood` compiler executable file, or `None` for path toolchains.",
        "blood_exe_path": "str: Execution path to the `blood` compiler (either `blood_exe.path` or an absolute host path).",
        "blood_dev_exe": "File | None: Optional `blood-dev` executable bundled in the SDK.",
        "std_store_dir": "str: Path to the precompiled `std-store` directory (either execroot-relative or absolute).",
        "std_store_files": "depset[File]: All files belonging to the precompiled `std-store`.",
        "version": "str: Expected Blood compiler semantic version (e.g. `0.0.22`).",
        "cc": "str: Optional default Clang executable path configured on this toolchain (`BLOOD_CC`).",
        "wasm_ld": "str: Optional default `wasm-ld` executable path configured on this toolchain (`BLOOD_WASM_LD`).",
        "validation": "File: Version validation marker artifact.",
        "all_files": "depset[File]: All files required when executing actions or tests with this toolchain.",
        "runfiles_blood_path": "str: Runfiles-relative path to `blood`, or absolute path for path toolchains.",
        "runfiles_std_store_dir": "str: Runfiles-relative path to `std-store`, or absolute path for path toolchains.",
        "is_path_toolchain": "bool: True when backed by absolute host paths rather than Bazel-managed files.",
        "exec_windows": "bool: True when the compiler runs on Windows, where actions cannot use `/bin/sh`.",
    },
)
