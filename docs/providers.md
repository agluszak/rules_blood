<!-- Generated with Stardoc: http://skydoc.bazel.build -->

Public providers exported by rules_blood.

<a id="BloodPackageInfo"></a>

## BloodPackageInfo

<pre>
load("@rules_blood//blood:providers.bzl", "BloodPackageInfo")

BloodPackageInfo(<a href="#BloodPackageInfo-name">name</a>, <a href="#BloodPackageInfo-owner">owner</a>, <a href="#BloodPackageInfo-package_dir">package_dir</a>, <a href="#BloodPackageInfo-bazel_package">bazel_package</a>, <a href="#BloodPackageInfo-src_root">src_root</a>, <a href="#BloodPackageInfo-srcs">srcs</a>, <a href="#BloodPackageInfo-c_srcs">c_srcs</a>, <a href="#BloodPackageInfo-c_hdrs">c_hdrs</a>,
                 <a href="#BloodPackageInfo-extra_srcs">extra_srcs</a>, <a href="#BloodPackageInfo-manifest">manifest</a>, <a href="#BloodPackageInfo-caps">caps</a>, <a href="#BloodPackageInfo-test_caps">test_caps</a>, <a href="#BloodPackageInfo-ffi_symbols">ffi_symbols</a>, <a href="#BloodPackageInfo-allow_libc">allow_libc</a>, <a href="#BloodPackageInfo-c_flags">c_flags</a>,
                 <a href="#BloodPackageInfo-include_dirs">include_dirs</a>, <a href="#BloodPackageInfo-libs">libs</a>, <a href="#BloodPackageInfo-lib_dirs">lib_dirs</a>, <a href="#BloodPackageInfo-frameworks">frameworks</a>, <a href="#BloodPackageInfo-ld_flags">ld_flags</a>, <a href="#BloodPackageInfo-has_ffi">has_ffi</a>, <a href="#BloodPackageInfo-dep_specs">dep_specs</a>, <a href="#BloodPackageInfo-direct_cdeps">direct_cdeps</a>,
                 <a href="#BloodPackageInfo-transitive_packages">transitive_packages</a>, <a href="#BloodPackageInfo-transitive_srcs">transitive_srcs</a>, <a href="#BloodPackageInfo-transitive_cdeps">transitive_cdeps</a>)
</pre>

Metadata and transitive closure for a Blood package target.

**FIELDS**

| Name  | Description |
| :------------- | :------------- |
| <a id="BloodPackageInfo-name"></a>name |  str: Blood package name declared in `package.blood` (e.g. `mylib` or `ui.app`).    |
| <a id="BloodPackageInfo-owner"></a>owner |  Label: Bazel label of the target that produced this package.    |
| <a id="BloodPackageInfo-package_dir"></a>package_dir |  str: Workspace-relative directory name under `pkgs/` in the staged Blood workspace.    |
| <a id="BloodPackageInfo-bazel_package"></a>bazel_package |  str: Bazel package path (`ctx.label.package`) used to compute package-relative source paths.    |
| <a id="BloodPackageInfo-src_root"></a>src_root |  str: Optional relative source subdirectory (`src:` field in `package.blood`).    |
| <a id="BloodPackageInfo-srcs"></a>srcs |  depset[File]: Direct `.blood` source files belonging to this package.    |
| <a id="BloodPackageInfo-c_srcs"></a>c_srcs |  depset[File]: Direct C/ObjC source files compiled through Blood FFI `Link.c_sources`.    |
| <a id="BloodPackageInfo-c_hdrs"></a>c_hdrs |  depset[File]: Direct C/ObjC header files staged alongside `c_srcs`.    |
| <a id="BloodPackageInfo-extra_srcs"></a>extra_srcs |  depset[File]: Additional compile-time files staged inside this package.    |
| <a id="BloodPackageInfo-manifest"></a>manifest |  File \| None: Optional user-provided `package.blood` file; generated automatically when `None`.    |
| <a id="BloodPackageInfo-caps"></a>caps |  tuple[str, ...] \| None: Allowed Blood capabilities (`None` means unconstrained/derived; `()` means pure).    |
| <a id="BloodPackageInfo-test_caps"></a>test_caps |  tuple[str, ...] \| None: Additional Blood capabilities allowed for tests (`None` means omitted).    |
| <a id="BloodPackageInfo-ffi_symbols"></a>ffi_symbols |  tuple[str, ...]: Allowed FFI symbol names or trailing-`*` globs.    |
| <a id="BloodPackageInfo-allow_libc"></a>allow_libc |  bool: Whether to emit an empty `Ffi {}` block permitting `std.os.Libc` without extra symbols.    |
| <a id="BloodPackageInfo-c_flags"></a>c_flags |  tuple[str, ...]: C compiler flags for `Ffi.common.c_flags`.    |
| <a id="BloodPackageInfo-include_dirs"></a>include_dirs |  tuple[str, ...]: Package-relative include directories for `Ffi.common.include_dirs`.    |
| <a id="BloodPackageInfo-libs"></a>libs |  tuple[str, ...]: Native library names for `Ffi.common.libs`.    |
| <a id="BloodPackageInfo-lib_dirs"></a>lib_dirs |  tuple[str, ...]: Package-relative library search directories for `Ffi.common.lib_dirs`.    |
| <a id="BloodPackageInfo-frameworks"></a>frameworks |  tuple[str, ...]: Apple framework names for `Ffi.common.frameworks`.    |
| <a id="BloodPackageInfo-ld_flags"></a>ld_flags |  tuple[str, ...]: Linker flags for `Ffi.common.ld_flags`.    |
| <a id="BloodPackageInfo-has_ffi"></a>has_ffi |  bool: Whether this package or any transitive dependency uses FFI or native C dependencies.    |
| <a id="BloodPackageInfo-dep_specs"></a>dep_specs |  tuple[struct, ...]: Direct Blood dependency entries (`struct(name, caps, allow_ffi, allow_callbacks)`).    |
| <a id="BloodPackageInfo-direct_cdeps"></a>direct_cdeps |  tuple[CcInfo, ...]: Direct `CcInfo` dependencies attached to this package.    |
| <a id="BloodPackageInfo-transitive_packages"></a>transitive_packages |  depset[BloodPackageInfo]: Postorder depset of this package and all transitive Blood package dependencies.    |
| <a id="BloodPackageInfo-transitive_srcs"></a>transitive_srcs |  depset[File]: All transitive `.blood`, C, header, manifest, and extra source files.    |
| <a id="BloodPackageInfo-transitive_cdeps"></a>transitive_cdeps |  depset[CcInfo]: All transitive `CcInfo` dependencies.    |


<a id="BloodSettingsInfo"></a>

## BloodSettingsInfo

<pre>
load("@rules_blood//blood:providers.bzl", "BloodSettingsInfo")

BloodSettingsInfo(<a href="#BloodSettingsInfo-mode">mode</a>, <a href="#BloodSettingsInfo-opt">opt</a>, <a href="#BloodSettingsInfo-lto">lto</a>, <a href="#BloodSettingsInfo-pgo">pgo</a>, <a href="#BloodSettingsInfo-sanitizer">sanitizer</a>, <a href="#BloodSettingsInfo-symbols">symbols</a>, <a href="#BloodSettingsInfo-cpu">cpu</a>, <a href="#BloodSettingsInfo-cc">cc</a>, <a href="#BloodSettingsInfo-wasm_ld">wasm_ld</a>, <a href="#BloodSettingsInfo-ld">ld</a>, <a href="#BloodSettingsInfo-musl_sysroot">musl_sysroot</a>,
                  <a href="#BloodSettingsInfo-check_libraries">check_libraries</a>, <a href="#BloodSettingsInfo-use_worker">use_worker</a>, <a href="#BloodSettingsInfo-runner">runner</a>, <a href="#BloodSettingsInfo-bootstrapped">bootstrapped</a>, <a href="#BloodSettingsInfo-bloodopts">bloodopts</a>)
</pre>

Resolved Blood compilation settings derived from Bazel flags and build settings.

**FIELDS**

| Name  | Description |
| :------------- | :------------- |
| <a id="BloodSettingsInfo-mode"></a>mode |  str: Build profile (`dev` or `release`).    |
| <a id="BloodSettingsInfo-opt"></a>opt |  str: Explicit optimization level (`0`, `1`, `2`, `3`, `s`, `z`), or empty for compiler default.    |
| <a id="BloodSettingsInfo-lto"></a>lto |  str: LTO mode (`off`, `thin`, `full`), or empty for compiler default.    |
| <a id="BloodSettingsInfo-pgo"></a>pgo |  str: PGO mode (`off`, `generate`, `generate=<dir>`, `use=<path>`), or empty for compiler default.    |
| <a id="BloodSettingsInfo-sanitizer"></a>sanitizer |  str: Sanitizer mode (`none`, `asan`, `tsan`, `ubsan`).    |
| <a id="BloodSettingsInfo-symbols"></a>symbols |  bool: Whether to pass `--symbols` (DWARF debug info).    |
| <a id="BloodSettingsInfo-cpu"></a>cpu |  str: Value for `BLOOD_CPU` (e.g. `generic`), or empty for compiler default.    |
| <a id="BloodSettingsInfo-cc"></a>cc |  str: Explicit Clang override for `BLOOD_CC`, or empty.    |
| <a id="BloodSettingsInfo-wasm_ld"></a>wasm_ld |  str: Explicit `wasm-ld` override for `BLOOD_WASM_LD`, or empty.    |
| <a id="BloodSettingsInfo-ld"></a>ld |  str: Explicit linker override for `BLOOD_LD`, or empty.    |
| <a id="BloodSettingsInfo-musl_sysroot"></a>musl_sysroot |  str: Explicit musl sysroot for `BLOOD_MUSL_SYSROOT`, or empty.    |
| <a id="BloodSettingsInfo-check_libraries"></a>check_libraries |  bool: Whether `blood_library` targets register `BloodCheck` validation actions.    |
| <a id="BloodSettingsInfo-use_worker"></a>use_worker |  bool: Whether Blood compile/check/lint actions use the Bazel JSON multiplex persistent worker.    |
| <a id="BloodSettingsInfo-runner"></a>runner |  str: Action runner backend when not using workers (`sh` or `blood`). Windows hosts always use `blood`.    |
| <a id="BloodSettingsInfo-bootstrapped"></a>bootstrapped |  bool: False while building the internal tools that run Blood actions.    |
| <a id="BloodSettingsInfo-bloodopts"></a>bloodopts |  list[str]: Additional compiler flags appended to `blood build`.    |


<a id="BloodTargetInfo"></a>

## BloodTargetInfo

<pre>
load("@rules_blood//blood:providers.bzl", "BloodTargetInfo")

BloodTargetInfo(<a href="#BloodTargetInfo-triple">triple</a>, <a href="#BloodTargetInfo-os">os</a>, <a href="#BloodTargetInfo-cpu">cpu</a>, <a href="#BloodTargetInfo-abi">abi</a>, <a href="#BloodTargetInfo-exe_ext">exe_ext</a>, <a href="#BloodTargetInfo-shared_lib_prefix">shared_lib_prefix</a>, <a href="#BloodTargetInfo-shared_lib_ext">shared_lib_ext</a>, <a href="#BloodTargetInfo-static_lib_prefix">static_lib_prefix</a>,
                <a href="#BloodTargetInfo-static_lib_ext">static_lib_ext</a>, <a href="#BloodTargetInfo-supports_staticlib">supports_staticlib</a>, <a href="#BloodTargetInfo-is_wasm">is_wasm</a>)
</pre>

Resolved Blood compilation target triple and platform naming conventions.

**FIELDS**

| Name  | Description |
| :------------- | :------------- |
| <a id="BloodTargetInfo-triple"></a>triple |  str: Canonical LLVM target triple accepted by `blood build --target`.    |
| <a id="BloodTargetInfo-os"></a>os |  str: Target OS family (`linux`, `macos`, `windows`, `wasm`, `ios`, `android`).    |
| <a id="BloodTargetInfo-cpu"></a>cpu |  str: Target CPU family (`x86_64`, `aarch64`, `wasm32`).    |
| <a id="BloodTargetInfo-abi"></a>abi |  str: Target ABI (`gnu`, `musl`, `msvc`, `wasip1`, `unknown`, or empty).    |
| <a id="BloodTargetInfo-exe_ext"></a>exe_ext |  str: Executable file suffix (e.g. ``, `.exe`, `.wasm`).    |
| <a id="BloodTargetInfo-shared_lib_prefix"></a>shared_lib_prefix |  str: Shared library filename prefix (e.g. `lib` or ``).    |
| <a id="BloodTargetInfo-shared_lib_ext"></a>shared_lib_ext |  str: Shared library filename suffix (e.g. `.so`, `.dylib`, `.dll`, `.wasm`).    |
| <a id="BloodTargetInfo-static_lib_prefix"></a>static_lib_prefix |  str: Static library filename prefix (e.g. `lib`).    |
| <a id="BloodTargetInfo-static_lib_ext"></a>static_lib_ext |  str: Static library filename suffix (e.g. `.a`).    |
| <a id="BloodTargetInfo-supports_staticlib"></a>supports_staticlib |  bool: Whether Blood supports `--emit staticlib` for this target.    |
| <a id="BloodTargetInfo-is_wasm"></a>is_wasm |  bool: Whether this target compiles to WebAssembly.    |


<a id="BloodToolchainInfo"></a>

## BloodToolchainInfo

<pre>
load("@rules_blood//blood:providers.bzl", "BloodToolchainInfo")

BloodToolchainInfo(<a href="#BloodToolchainInfo-blood_exe">blood_exe</a>, <a href="#BloodToolchainInfo-blood_exe_path">blood_exe_path</a>, <a href="#BloodToolchainInfo-blood_dev_exe">blood_dev_exe</a>, <a href="#BloodToolchainInfo-std_store_dir">std_store_dir</a>, <a href="#BloodToolchainInfo-std_store_files">std_store_files</a>,
                   <a href="#BloodToolchainInfo-version">version</a>, <a href="#BloodToolchainInfo-cc">cc</a>, <a href="#BloodToolchainInfo-wasm_ld">wasm_ld</a>, <a href="#BloodToolchainInfo-validation">validation</a>, <a href="#BloodToolchainInfo-all_files">all_files</a>, <a href="#BloodToolchainInfo-runfiles_blood_path">runfiles_blood_path</a>,
                   <a href="#BloodToolchainInfo-runfiles_std_store_dir">runfiles_std_store_dir</a>, <a href="#BloodToolchainInfo-is_path_toolchain">is_path_toolchain</a>, <a href="#BloodToolchainInfo-exec_windows">exec_windows</a>)
</pre>

Resolved Blood compiler toolchain for the execution platform.

**FIELDS**

| Name  | Description |
| :------------- | :------------- |
| <a id="BloodToolchainInfo-blood_exe"></a>blood_exe |  File \| None: Hermetic `blood` compiler executable file, or `None` for path toolchains.    |
| <a id="BloodToolchainInfo-blood_exe_path"></a>blood_exe_path |  str: Execution path to the `blood` compiler (either `blood_exe.path` or an absolute host path).    |
| <a id="BloodToolchainInfo-blood_dev_exe"></a>blood_dev_exe |  File \| None: Optional `blood-dev` executable bundled in the SDK.    |
| <a id="BloodToolchainInfo-std_store_dir"></a>std_store_dir |  str: Path to the precompiled `std-store` directory (either execroot-relative or absolute).    |
| <a id="BloodToolchainInfo-std_store_files"></a>std_store_files |  depset[File]: All files belonging to the precompiled `std-store`.    |
| <a id="BloodToolchainInfo-version"></a>version |  str: Expected Blood compiler semantic version (e.g. `0.0.22`).    |
| <a id="BloodToolchainInfo-cc"></a>cc |  str: Optional default Clang executable path configured on this toolchain (`BLOOD_CC`).    |
| <a id="BloodToolchainInfo-wasm_ld"></a>wasm_ld |  str: Optional default `wasm-ld` executable path configured on this toolchain (`BLOOD_WASM_LD`).    |
| <a id="BloodToolchainInfo-validation"></a>validation |  File: Version validation marker artifact.    |
| <a id="BloodToolchainInfo-all_files"></a>all_files |  depset[File]: All files required when executing actions or tests with this toolchain.    |
| <a id="BloodToolchainInfo-runfiles_blood_path"></a>runfiles_blood_path |  str: Runfiles-relative path to `blood`, or absolute path for path toolchains.    |
| <a id="BloodToolchainInfo-runfiles_std_store_dir"></a>runfiles_std_store_dir |  str: Runfiles-relative path to `std-store`, or absolute path for path toolchains.    |
| <a id="BloodToolchainInfo-is_path_toolchain"></a>is_path_toolchain |  bool: True when backed by absolute host paths rather than Bazel-managed files.    |
| <a id="BloodToolchainInfo-exec_windows"></a>exec_windows |  bool: True when the compiler runs on Windows, where actions cannot use `/bin/sh`.    |


