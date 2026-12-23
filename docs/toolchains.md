<!-- Generated with Stardoc: http://skydoc.bazel.build -->

Public toolchain rules for rules_blood.

<a id="blood_path_toolchain"></a>

## blood_path_toolchain

<pre>
load("@rules_blood//blood:toolchain.bzl", "blood_path_toolchain")

blood_path_toolchain(<a href="#blood_path_toolchain-name">name</a>, <a href="#blood_path_toolchain-blood_exe_path">blood_exe_path</a>, <a href="#blood_path_toolchain-cc">cc</a>, <a href="#blood_path_toolchain-std_store_path">std_store_path</a>, <a href="#blood_path_toolchain-version">version</a>, <a href="#blood_path_toolchain-wasm_ld">wasm_ld</a>)
</pre>

Defines a non-hermetic Blood compiler toolchain backed by absolute host paths.

Useful when pointing Bazel at a locally built or pre-installed Blood compiler.

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_path_toolchain-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_path_toolchain-blood_exe_path"></a>blood_exe_path |  Absolute path to an existing `blood` compiler executable on the execution machine.   | String | required |  |
| <a id="blood_path_toolchain-cc"></a>cc |  Optional default Clang path passed via `BLOOD_CC`.   | String | optional |  `""`  |
| <a id="blood_path_toolchain-std_store_path"></a>std_store_path |  Absolute path to the matching `std-store` directory on the execution machine.   | String | required |  |
| <a id="blood_path_toolchain-version"></a>version |  Expected Blood compiler version (e.g. `0.0.20`).   | String | required |  |
| <a id="blood_path_toolchain-wasm_ld"></a>wasm_ld |  Optional default `wasm-ld` path passed via `BLOOD_WASM_LD`.   | String | optional |  `""`  |


<a id="blood_target_toolchain"></a>

## blood_target_toolchain

<pre>
load("@rules_blood//blood:toolchain.bzl", "blood_target_toolchain")

blood_target_toolchain(<a href="#blood_target_toolchain-name">name</a>, <a href="#blood_target_toolchain-abi">abi</a>, <a href="#blood_target_toolchain-cpu">cpu</a>, <a href="#blood_target_toolchain-exe_ext">exe_ext</a>, <a href="#blood_target_toolchain-os">os</a>, <a href="#blood_target_toolchain-shared_lib_ext">shared_lib_ext</a>, <a href="#blood_target_toolchain-shared_lib_prefix">shared_lib_prefix</a>,
                       <a href="#blood_target_toolchain-static_lib_ext">static_lib_ext</a>, <a href="#blood_target_toolchain-static_lib_prefix">static_lib_prefix</a>, <a href="#blood_target_toolchain-supports_staticlib">supports_staticlib</a>, <a href="#blood_target_toolchain-triple">triple</a>)
</pre>

Defines a Blood compilation target configuration (LLVM triple and artifact naming).

Decouples the target platform from the Blood compiler's execution platform so
cross-compilation targets can be registered independently of host SDK binaries.

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_target_toolchain-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_target_toolchain-abi"></a>abi |  Target ABI.   | String | optional |  `""`  |
| <a id="blood_target_toolchain-cpu"></a>cpu |  Target CPU architecture.   | String | required |  |
| <a id="blood_target_toolchain-exe_ext"></a>exe_ext |  Executable filename extension (e.g. ``, `.exe`, `.wasm`).   | String | optional |  `""`  |
| <a id="blood_target_toolchain-os"></a>os |  Target OS family.   | String | required |  |
| <a id="blood_target_toolchain-shared_lib_ext"></a>shared_lib_ext |  Shared library filename extension.   | String | required |  |
| <a id="blood_target_toolchain-shared_lib_prefix"></a>shared_lib_prefix |  Shared library filename prefix.   | String | optional |  `"lib"`  |
| <a id="blood_target_toolchain-static_lib_ext"></a>static_lib_ext |  Static library filename extension.   | String | optional |  `".a"`  |
| <a id="blood_target_toolchain-static_lib_prefix"></a>static_lib_prefix |  Static library filename prefix.   | String | optional |  `"lib"`  |
| <a id="blood_target_toolchain-supports_staticlib"></a>supports_staticlib |  Whether Blood supports `--emit staticlib` for this target.   | Boolean | optional |  `True`  |
| <a id="blood_target_toolchain-triple"></a>triple |  Canonical LLVM target triple passed to `blood build --target`.   | String | required |  |


<a id="blood_toolchain"></a>

## blood_toolchain

<pre>
load("@rules_blood//blood:toolchain.bzl", "blood_toolchain")

blood_toolchain(<a href="#blood_toolchain-name">name</a>, <a href="#blood_toolchain-blood_dev_exe">blood_dev_exe</a>, <a href="#blood_toolchain-blood_exe">blood_exe</a>, <a href="#blood_toolchain-cc">cc</a>, <a href="#blood_toolchain-std_store_files">std_store_files</a>, <a href="#blood_toolchain-std_store_sysroot">std_store_sysroot</a>, <a href="#blood_toolchain-version">version</a>,
                <a href="#blood_toolchain-wasm_ld">wasm_ld</a>)
</pre>

Defines a hermetic Blood compiler toolchain for an execution platform.

Pair this rule with a `toolchain()` target referencing
`@rules_blood//blood:toolchain_type`. Most users should configure toolchains via
the `blood` module extension in `@rules_blood//blood:extensions.bzl` instead of
instantiating this rule directly.

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_toolchain-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_toolchain-blood_dev_exe"></a>blood_dev_exe |  Optional `blood-dev` executable bundled with the Blood SDK.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_toolchain-blood_exe"></a>blood_exe |  Hermetic `blood` compiler executable for the execution platform.   | <a href="https://bazel.build/concepts/labels">Label</a> | required |  |
| <a id="blood_toolchain-cc"></a>cc |  Optional default Clang path passed via `BLOOD_CC`.   | String | optional |  `""`  |
| <a id="blood_toolchain-std_store_files"></a>std_store_files |  All files belonging to the Blood SDK's precompiled `std-store` directory.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | required |  |
| <a id="blood_toolchain-std_store_sysroot"></a>std_store_sysroot |  The `std-store/sysroot.k2` file inside the Blood SDK.   | <a href="https://bazel.build/concepts/labels">Label</a> | required |  |
| <a id="blood_toolchain-version"></a>version |  Expected Blood compiler version (e.g. `0.0.20`).   | String | required |  |
| <a id="blood_toolchain-wasm_ld"></a>wasm_ld |  Optional default `wasm-ld` path passed via `BLOOD_WASM_LD`.   | String | optional |  `""`  |


