<!-- Generated with Stardoc: http://skydoc.bazel.build -->

Public rules and symbolic macros for building and testing Blood code with Bazel 9+.

<a id="blood_bench"></a>

## blood_bench

<pre>
load("@rules_blood//blood:defs.bzl", "blood_bench")

blood_bench(<a href="#blood_bench-name">name</a>, <a href="#blood_bench-deps">deps</a>, <a href="#blood_bench-srcs">srcs</a>, <a href="#blood_bench-data">data</a>, <a href="#blood_bench-allow_libc">allow_libc</a>, <a href="#blood_bench-c_flags">c_flags</a>, <a href="#blood_bench-c_hdrs">c_hdrs</a>, <a href="#blood_bench-c_srcs">c_srcs</a>, <a href="#blood_bench-caps">caps</a>, <a href="#blood_bench-dep_caps">dep_caps</a>, <a href="#blood_bench-env">env</a>,
            <a href="#blood_bench-extra_args">extra_args</a>, <a href="#blood_bench-extra_srcs">extra_srcs</a>, <a href="#blood_bench-ffi_symbols">ffi_symbols</a>, <a href="#blood_bench-filter">filter</a>, <a href="#blood_bench-frameworks">frameworks</a>, <a href="#blood_bench-hw">hw</a>, <a href="#blood_bench-include_dirs">include_dirs</a>, <a href="#blood_bench-ld_flags">ld_flags</a>, <a href="#blood_bench-lib">lib</a>,
            <a href="#blood_bench-lib_dirs">lib_dirs</a>, <a href="#blood_bench-libs">libs</a>, <a href="#blood_bench-manifest">manifest</a>, <a href="#blood_bench-min_ms">min_ms</a>, <a href="#blood_bench-package_name">package_name</a>, <a href="#blood_bench-samples">samples</a>, <a href="#blood_bench-src_root">src_root</a>, <a href="#blood_bench-warmup_ms">warmup_ms</a>)
</pre>

Runs Blood statistical benchmarks (`blood bench`) via `bazel run`.

Discovers and runs public `bench_*` functions (`pub fn bench_*(mut b: std.perf.Bencher) -> u64`)
in the target package or linked `lib`. Extra CLI flags (such as `--samples`, `--compare`,
`--json`, or `-k`) can be forwarded via `bazel run //pkg:my_bench -- --samples 5`.

A `BloodCheck` validation action is also registered so `bazel build //pkg:my_bench`
typechecks benchmarks without running them.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_bench")

blood_bench(
    name = "math_bench",
    srcs = ["math_bench.blood"],
    deps = [":math"],
)
```

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_bench-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_bench-deps"></a>deps |  Blood library (`BloodPackageInfo`) and C/C++ library (`CcInfo`) dependencies.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_bench-srcs"></a>srcs |  Blood (`.blood`) source files belonging to this package.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_bench-data"></a>data |  Files required at runtime and exposed via Bazel runfiles.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_bench-allow_libc"></a>allow_libc |  Emit an `Ffi {}` block permitting `std.os.Libc` without listing additional FFI symbols.   | Boolean | optional |  `False`  |
| <a id="blood_bench-c_flags"></a>c_flags |  C compiler flags passed via `Ffi.common.c_flags`.   | List of strings | optional |  `[]`  |
| <a id="blood_bench-c_hdrs"></a>c_hdrs |  C/ObjC header files staged alongside `c_srcs`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_bench-c_srcs"></a>c_srcs |  C/ObjC source files compiled by Blood via `Ffi.common.c_sources`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_bench-caps"></a>caps |  Allowed Blood capabilities (e.g. `['Fs', 'Stdio']`). Omit to derive from `needs`; pass `[]` for pure.   | List of strings | optional |  `["*"]`  |
| <a id="blood_bench-dep_caps"></a>dep_caps |  Optional comma-separated Blood capability grants per dependency (e.g. `{':http': 'Fs,Net'}`).   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: Label -> String</a> | optional |  `{}`  |
| <a id="blood_bench-env"></a>env |  Additional environment variables exposed when running the benchmark.   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: String -> String</a> | optional |  `{}`  |
| <a id="blood_bench-extra_args"></a>extra_args |  Additional flags passed verbatim to `blood bench`.   | List of strings | optional |  `[]`  |
| <a id="blood_bench-extra_srcs"></a>extra_srcs |  Additional compile-time files staged inside the Blood package directory.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_bench-ffi_symbols"></a>ffi_symbols |  Allowed C FFI symbol names or trailing-`*` globs for `extern service` and `@export`.   | List of strings | optional |  `[]`  |
| <a id="blood_bench-filter"></a>filter |  Optional substring filter passed via `-k` to `blood bench`.   | String | optional |  `""`  |
| <a id="blood_bench-frameworks"></a>frameworks |  Apple framework names passed via `Ffi.common.frameworks`.   | List of strings | optional |  `[]`  |
| <a id="blood_bench-hw"></a>hw |  Enable hardware performance counters (`--hw`).   | Boolean | optional |  `False`  |
| <a id="blood_bench-include_dirs"></a>include_dirs |  Package-relative include directories passed via `Ffi.common.include_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_bench-ld_flags"></a>ld_flags |  Linker flags passed via `Ffi.common.ld_flags` (e.g. `-pthread`, `--export-memory`).   | List of strings | optional |  `[]`  |
| <a id="blood_bench-lib"></a>lib |  Optional `blood_library` target under benchmark. Inherits its package namespace, sources, deps, and FFI config.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_bench-lib_dirs"></a>lib_dirs |  Package-relative library directories passed via `Ffi.common.lib_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_bench-libs"></a>libs |  Native library names passed via `Ffi.common.libs` (without leading `-l`).   | List of strings | optional |  `[]`  |
| <a id="blood_bench-manifest"></a>manifest |  Optional explicit `package.blood` file. When omitted, one is generated from rule attributes.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_bench-min_ms"></a>min_ms |  Optional minimum measurement duration in milliseconds (`--min-ms MS`; 0 uses Blood's default).   | Integer | optional |  `0`  |
| <a id="blood_bench-package_name"></a>package_name |  Blood package name declared in `package.blood` (defaults to the Bazel target `name`).   | String | optional |  `""`  |
| <a id="blood_bench-samples"></a>samples |  Optional sample count (`--samples N`; 0 uses Blood's default).   | Integer | optional |  `0`  |
| <a id="blood_bench-src_root"></a>src_root |  Optional package-relative subdirectory containing `.blood` sources (the `src:` field in `package.blood`).   | String | optional |  `""`  |
| <a id="blood_bench-warmup_ms"></a>warmup_ms |  Optional warmup duration in milliseconds (`--warmup-ms MS`; 0 uses Blood's default).   | Integer | optional |  `0`  |


<a id="blood_binary"></a>

## blood_binary

<pre>
load("@rules_blood//blood:defs.bzl", "blood_binary")

blood_binary(<a href="#blood_binary-name">name</a>, <a href="#blood_binary-deps">deps</a>, <a href="#blood_binary-srcs">srcs</a>, <a href="#blood_binary-data">data</a>, <a href="#blood_binary-allow_libc">allow_libc</a>, <a href="#blood_binary-bloodopts">bloodopts</a>, <a href="#blood_binary-c_flags">c_flags</a>, <a href="#blood_binary-c_hdrs">c_hdrs</a>, <a href="#blood_binary-c_srcs">c_srcs</a>, <a href="#blood_binary-caps">caps</a>, <a href="#blood_binary-dep_caps">dep_caps</a>,
             <a href="#blood_binary-entry">entry</a>, <a href="#blood_binary-env">env</a>, <a href="#blood_binary-export_rt">export_rt</a>, <a href="#blood_binary-extra_srcs">extra_srcs</a>, <a href="#blood_binary-ffi_symbols">ffi_symbols</a>, <a href="#blood_binary-frameworks">frameworks</a>, <a href="#blood_binary-include_dirs">include_dirs</a>, <a href="#blood_binary-ld_flags">ld_flags</a>,
             <a href="#blood_binary-lib_dirs">lib_dirs</a>, <a href="#blood_binary-libs">libs</a>, <a href="#blood_binary-lto">lto</a>, <a href="#blood_binary-manifest">manifest</a>, <a href="#blood_binary-mode">mode</a>, <a href="#blood_binary-opt">opt</a>, <a href="#blood_binary-package_name">package_name</a>, <a href="#blood_binary-pgo">pgo</a>, <a href="#blood_binary-pgo_profile">pgo_profile</a>, <a href="#blood_binary-sanitizer">sanitizer</a>,
             <a href="#blood_binary-src_root">src_root</a>, <a href="#blood_binary-symbols">symbols</a>)
</pre>

Builds a native or WebAssembly executable from Blood sources.

Build with `bazel build //pkg:app` and run with `bazel run //pkg:app`.

Additional output groups:
- `--output_groups=blood_ir`: Emit the compiler's LLVM IR shard directory (`--emit ir`).
- `--output_groups=blood_check`: Run `blood check` without linking.
- `--output_groups=blood_lint`: Run `blood lint`.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_binary")

blood_binary(
    name = "hello",
    srcs = ["main.blood"],
    deps = [":math"],
)
```

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_binary-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_binary-deps"></a>deps |  Blood library (`BloodPackageInfo`) and C/C++ library (`CcInfo`) dependencies.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_binary-srcs"></a>srcs |  Blood (`.blood`) source files belonging to this package.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_binary-data"></a>data |  Files required at runtime and exposed via Bazel runfiles.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_binary-allow_libc"></a>allow_libc |  Emit an `Ffi {}` block permitting `std.os.Libc` without listing additional FFI symbols.   | Boolean | optional |  `False`  |
| <a id="blood_binary-bloodopts"></a>bloodopts |  Additional flags passed to `blood build`.   | List of strings | optional |  `[]`  |
| <a id="blood_binary-c_flags"></a>c_flags |  C compiler flags passed via `Ffi.common.c_flags`.   | List of strings | optional |  `[]`  |
| <a id="blood_binary-c_hdrs"></a>c_hdrs |  C/ObjC header files staged alongside `c_srcs`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_binary-c_srcs"></a>c_srcs |  C/ObjC source files compiled by Blood via `Ffi.common.c_sources`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_binary-caps"></a>caps |  Allowed Blood capabilities (e.g. `['Fs', 'Stdio']`). Omit to derive from `needs`; pass `[]` for pure.   | List of strings | optional |  `["*"]`  |
| <a id="blood_binary-dep_caps"></a>dep_caps |  Optional comma-separated Blood capability grants per dependency (e.g. `{':http': 'Fs,Net'}`).   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: Label -> String</a> | optional |  `{}`  |
| <a id="blood_binary-entry"></a>entry |  Qualified Blood entry function (defaults to `<package_name>.main`).   | String | optional |  `""`  |
| <a id="blood_binary-env"></a>env |  Environment variables applied when executing the binary via `bazel run`.   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: String -> String</a> | optional |  `{}`  |
| <a id="blood_binary-export_rt"></a>export_rt |  Pass `--export-rt` to export the Blood runtime symbols for pairing with hot-reload `dylib` plugins.   | Boolean | optional |  `False`  |
| <a id="blood_binary-extra_srcs"></a>extra_srcs |  Additional compile-time files staged inside the Blood package directory.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_binary-ffi_symbols"></a>ffi_symbols |  Allowed C FFI symbol names or trailing-`*` globs for `extern service` and `@export`.   | List of strings | optional |  `[]`  |
| <a id="blood_binary-frameworks"></a>frameworks |  Apple framework names passed via `Ffi.common.frameworks`.   | List of strings | optional |  `[]`  |
| <a id="blood_binary-include_dirs"></a>include_dirs |  Package-relative include directories passed via `Ffi.common.include_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_binary-ld_flags"></a>ld_flags |  Linker flags passed via `Ffi.common.ld_flags` (e.g. `-pthread`, `--export-memory`).   | List of strings | optional |  `[]`  |
| <a id="blood_binary-lib_dirs"></a>lib_dirs |  Package-relative library directories passed via `Ffi.common.lib_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_binary-libs"></a>libs |  Native library names passed via `Ffi.common.libs` (without leading `-l`).   | List of strings | optional |  `[]`  |
| <a id="blood_binary-lto"></a>lto |  Override LTO mode (`off`, `thin`, `full`). Requires release mode when enabled.   | String | optional |  `""`  |
| <a id="blood_binary-manifest"></a>manifest |  Optional explicit `package.blood` file. When omitted, one is generated from rule attributes.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_binary-mode"></a>mode |  Override the Blood build mode (`dev` or `release`). Leave empty to follow `//blood/settings:mode`.   | String | optional |  `""`  |
| <a id="blood_binary-opt"></a>opt |  Override the optimization level (`0`, `1`, `2`, `3`, `s`, `z`).   | String | optional |  `""`  |
| <a id="blood_binary-package_name"></a>package_name |  Blood package name declared in `package.blood` (defaults to the Bazel target `name`).   | String | optional |  `""`  |
| <a id="blood_binary-pgo"></a>pgo |  Override PGO mode (`off`, `generate`, `generate=<dir>`, or `use=<path>`).   | String | optional |  `""`  |
| <a id="blood_binary-pgo_profile"></a>pgo_profile |  Optional profile data file passed to `blood build` via `--pgo=use=<path>`.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_binary-sanitizer"></a>sanitizer |  Override sanitizer (`none`, `asan`, `tsan`, `ubsan`).   | String | optional |  `""`  |
| <a id="blood_binary-src_root"></a>src_root |  Optional package-relative subdirectory containing `.blood` sources (the `src:` field in `package.blood`).   | String | optional |  `""`  |
| <a id="blood_binary-symbols"></a>symbols |  Control `--symbols` debug info (`auto`, `on`, `off`).   | String | optional |  `"auto"`  |


<a id="blood_library"></a>

## blood_library

<pre>
load("@rules_blood//blood:defs.bzl", "blood_library")

blood_library(<a href="#blood_library-name">name</a>, <a href="#blood_library-deps">deps</a>, <a href="#blood_library-srcs">srcs</a>, <a href="#blood_library-data">data</a>, <a href="#blood_library-allow_libc">allow_libc</a>, <a href="#blood_library-c_flags">c_flags</a>, <a href="#blood_library-c_hdrs">c_hdrs</a>, <a href="#blood_library-c_srcs">c_srcs</a>, <a href="#blood_library-caps">caps</a>, <a href="#blood_library-check">check</a>, <a href="#blood_library-dep_caps">dep_caps</a>,
              <a href="#blood_library-extra_srcs">extra_srcs</a>, <a href="#blood_library-ffi_symbols">ffi_symbols</a>, <a href="#blood_library-frameworks">frameworks</a>, <a href="#blood_library-include_dirs">include_dirs</a>, <a href="#blood_library-ld_flags">ld_flags</a>, <a href="#blood_library-lib_dirs">lib_dirs</a>, <a href="#blood_library-libs">libs</a>, <a href="#blood_library-manifest">manifest</a>,
              <a href="#blood_library-package_name">package_name</a>, <a href="#blood_library-src_root">src_root</a>)
</pre>

Defines a Blood library package.

Blood compiles packages together at link/use sites (`blood_binary`,
`blood_static_library`, `blood_shared_library`, `blood_test`), and
`blood_library` additionally registers a Bazel validation action (`BloodCheck`)
so `bazel build //pkg:my_lib` verifies types and ownership automatically
without blocking downstream compilation actions.

Request `--output_groups=blood_lint` to run `blood lint` on the library.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_library")

blood_library(
    name = "math",
    srcs = ["math.blood"],
)
```

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_library-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_library-deps"></a>deps |  Blood library (`BloodPackageInfo`) and C/C++ library (`CcInfo`) dependencies.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_library-srcs"></a>srcs |  Blood (`.blood`) source files belonging to this package.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_library-data"></a>data |  Files required at runtime and exposed via Bazel runfiles.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_library-allow_libc"></a>allow_libc |  Emit an `Ffi {}` block permitting `std.os.Libc` without listing additional FFI symbols.   | Boolean | optional |  `False`  |
| <a id="blood_library-c_flags"></a>c_flags |  C compiler flags passed via `Ffi.common.c_flags`.   | List of strings | optional |  `[]`  |
| <a id="blood_library-c_hdrs"></a>c_hdrs |  C/ObjC header files staged alongside `c_srcs`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_library-c_srcs"></a>c_srcs |  C/ObjC source files compiled by Blood via `Ffi.common.c_sources`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_library-caps"></a>caps |  Allowed Blood capabilities (e.g. `['Fs', 'Stdio']`). Omit to derive from `needs`; pass `[]` for pure.   | List of strings | optional |  `["*"]`  |
| <a id="blood_library-check"></a>check |  Register a `BloodCheck` validation action when building this library (also controlled globally by `--@rules_blood//blood/settings:check_libraries`).   | Boolean | optional |  `True`  |
| <a id="blood_library-dep_caps"></a>dep_caps |  Optional comma-separated Blood capability grants per dependency (e.g. `{':http': 'Fs,Net'}`).   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: Label -> String</a> | optional |  `{}`  |
| <a id="blood_library-extra_srcs"></a>extra_srcs |  Additional compile-time files staged inside the Blood package directory.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_library-ffi_symbols"></a>ffi_symbols |  Allowed C FFI symbol names or trailing-`*` globs for `extern service` and `@export`.   | List of strings | optional |  `[]`  |
| <a id="blood_library-frameworks"></a>frameworks |  Apple framework names passed via `Ffi.common.frameworks`.   | List of strings | optional |  `[]`  |
| <a id="blood_library-include_dirs"></a>include_dirs |  Package-relative include directories passed via `Ffi.common.include_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_library-ld_flags"></a>ld_flags |  Linker flags passed via `Ffi.common.ld_flags` (e.g. `-pthread`, `--export-memory`).   | List of strings | optional |  `[]`  |
| <a id="blood_library-lib_dirs"></a>lib_dirs |  Package-relative library directories passed via `Ffi.common.lib_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_library-libs"></a>libs |  Native library names passed via `Ffi.common.libs` (without leading `-l`).   | List of strings | optional |  `[]`  |
| <a id="blood_library-manifest"></a>manifest |  Optional explicit `package.blood` file. When omitted, one is generated from rule attributes.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_library-package_name"></a>package_name |  Blood package name declared in `package.blood` (defaults to the Bazel target `name`).   | String | optional |  `""`  |
| <a id="blood_library-src_root"></a>src_root |  Optional package-relative subdirectory containing `.blood` sources (the `src:` field in `package.blood`).   | String | optional |  `""`  |


<a id="blood_lint_test"></a>

## blood_lint_test

<pre>
load("@rules_blood//blood:defs.bzl", "blood_lint_test")

blood_lint_test(<a href="#blood_lint_test-name">name</a>, <a href="#blood_lint_test-deps">deps</a>, <a href="#blood_lint_test-srcs">srcs</a>, <a href="#blood_lint_test-data">data</a>, <a href="#blood_lint_test-allow_libc">allow_libc</a>, <a href="#blood_lint_test-c_flags">c_flags</a>, <a href="#blood_lint_test-c_hdrs">c_hdrs</a>, <a href="#blood_lint_test-c_srcs">c_srcs</a>, <a href="#blood_lint_test-caps">caps</a>, <a href="#blood_lint_test-dead">dead</a>, <a href="#blood_lint_test-dep_caps">dep_caps</a>,
                <a href="#blood_lint_test-entries">entries</a>, <a href="#blood_lint_test-extra_args">extra_args</a>, <a href="#blood_lint_test-extra_srcs">extra_srcs</a>, <a href="#blood_lint_test-ffi_symbols">ffi_symbols</a>, <a href="#blood_lint_test-frameworks">frameworks</a>, <a href="#blood_lint_test-include_dirs">include_dirs</a>, <a href="#blood_lint_test-ld_flags">ld_flags</a>,
                <a href="#blood_lint_test-lib_dirs">lib_dirs</a>, <a href="#blood_lint_test-libs">libs</a>, <a href="#blood_lint_test-manifest">manifest</a>, <a href="#blood_lint_test-package_name">package_name</a>, <a href="#blood_lint_test-src_root">src_root</a>, <a href="#blood_lint_test-target">target</a>)
</pre>

Runs `blood lint` as a Bazel test target (`bazel test`).

Point `target` at a `blood_library`, `blood_binary`, `blood_static_library`, or
`blood_shared_library`, or provide `srcs` and `deps` directly.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_lint_test")

blood_lint_test(
    name = "math_lint_test",
    target = ":math",
)
```

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_lint_test-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_lint_test-deps"></a>deps |  Blood library (`BloodPackageInfo`) and C/C++ library (`CcInfo`) dependencies.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_lint_test-srcs"></a>srcs |  Blood (`.blood`) source files belonging to this package.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_lint_test-data"></a>data |  Files required at runtime and exposed via Bazel runfiles.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_lint_test-allow_libc"></a>allow_libc |  Emit an `Ffi {}` block permitting `std.os.Libc` without listing additional FFI symbols.   | Boolean | optional |  `False`  |
| <a id="blood_lint_test-c_flags"></a>c_flags |  C compiler flags passed via `Ffi.common.c_flags`.   | List of strings | optional |  `[]`  |
| <a id="blood_lint_test-c_hdrs"></a>c_hdrs |  C/ObjC header files staged alongside `c_srcs`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_lint_test-c_srcs"></a>c_srcs |  C/ObjC source files compiled by Blood via `Ffi.common.c_sources`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_lint_test-caps"></a>caps |  Allowed Blood capabilities (e.g. `['Fs', 'Stdio']`). Omit to derive from `needs`; pass `[]` for pure.   | List of strings | optional |  `["*"]`  |
| <a id="blood_lint_test-dead"></a>dead |  Enable dead-code linting (`--dead`).   | Boolean | optional |  `False`  |
| <a id="blood_lint_test-dep_caps"></a>dep_caps |  Optional comma-separated Blood capability grants per dependency (e.g. `{':http': 'Fs,Net'}`).   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: Label -> String</a> | optional |  `{}`  |
| <a id="blood_lint_test-entries"></a>entries |  Entry symbols for dead-code linting (`--entry`, requires `dead = True`).   | List of strings | optional |  `[]`  |
| <a id="blood_lint_test-extra_args"></a>extra_args |  Additional flags passed to `blood lint`.   | List of strings | optional |  `[]`  |
| <a id="blood_lint_test-extra_srcs"></a>extra_srcs |  Additional compile-time files staged inside the Blood package directory.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_lint_test-ffi_symbols"></a>ffi_symbols |  Allowed C FFI symbol names or trailing-`*` globs for `extern service` and `@export`.   | List of strings | optional |  `[]`  |
| <a id="blood_lint_test-frameworks"></a>frameworks |  Apple framework names passed via `Ffi.common.frameworks`.   | List of strings | optional |  `[]`  |
| <a id="blood_lint_test-include_dirs"></a>include_dirs |  Package-relative include directories passed via `Ffi.common.include_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_lint_test-ld_flags"></a>ld_flags |  Linker flags passed via `Ffi.common.ld_flags` (e.g. `-pthread`, `--export-memory`).   | List of strings | optional |  `[]`  |
| <a id="blood_lint_test-lib_dirs"></a>lib_dirs |  Package-relative library directories passed via `Ffi.common.lib_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_lint_test-libs"></a>libs |  Native library names passed via `Ffi.common.libs` (without leading `-l`).   | List of strings | optional |  `[]`  |
| <a id="blood_lint_test-manifest"></a>manifest |  Optional explicit `package.blood` file. When omitted, one is generated from rule attributes.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_lint_test-package_name"></a>package_name |  Blood package name declared in `package.blood` (defaults to the Bazel target `name`).   | String | optional |  `""`  |
| <a id="blood_lint_test-src_root"></a>src_root |  Optional package-relative subdirectory containing `.blood` sources (the `src:` field in `package.blood`).   | String | optional |  `""`  |
| <a id="blood_lint_test-target"></a>target |  Optional Blood target (`BloodPackageInfo`) to lint.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |


<a id="blood_shared_library"></a>

## blood_shared_library

<pre>
load("@rules_blood//blood:defs.bzl", "blood_shared_library")

blood_shared_library(<a href="#blood_shared_library-name">name</a>, <a href="#blood_shared_library-deps">deps</a>, <a href="#blood_shared_library-srcs">srcs</a>, <a href="#blood_shared_library-data">data</a>, <a href="#blood_shared_library-allow_libc">allow_libc</a>, <a href="#blood_shared_library-bloodopts">bloodopts</a>, <a href="#blood_shared_library-c_flags">c_flags</a>, <a href="#blood_shared_library-c_hdrs">c_hdrs</a>, <a href="#blood_shared_library-c_srcs">c_srcs</a>, <a href="#blood_shared_library-caps">caps</a>,
                     <a href="#blood_shared_library-dep_caps">dep_caps</a>, <a href="#blood_shared_library-emit">emit</a>, <a href="#blood_shared_library-emit_header">emit_header</a>, <a href="#blood_shared_library-extra_srcs">extra_srcs</a>, <a href="#blood_shared_library-ffi_symbols">ffi_symbols</a>, <a href="#blood_shared_library-frameworks">frameworks</a>, <a href="#blood_shared_library-header_name">header_name</a>,
                     <a href="#blood_shared_library-include_dirs">include_dirs</a>, <a href="#blood_shared_library-ld_flags">ld_flags</a>, <a href="#blood_shared_library-lib_dirs">lib_dirs</a>, <a href="#blood_shared_library-libs">libs</a>, <a href="#blood_shared_library-lto">lto</a>, <a href="#blood_shared_library-manifest">manifest</a>, <a href="#blood_shared_library-mode">mode</a>, <a href="#blood_shared_library-opt">opt</a>, <a href="#blood_shared_library-package_name">package_name</a>,
                     <a href="#blood_shared_library-pgo">pgo</a>, <a href="#blood_shared_library-pgo_profile">pgo_profile</a>, <a href="#blood_shared_library-rt_prefix">rt_prefix</a>, <a href="#blood_shared_library-sanitizer">sanitizer</a>, <a href="#blood_shared_library-src_root">src_root</a>, <a href="#blood_shared_library-state_type">state_type</a>, <a href="#blood_shared_library-symbols">symbols</a>,
                     <a href="#blood_shared_library-target_scope">target_scope</a>)
</pre>

Builds a shared library (`cdylib` or Blood hot-reload `dylib`) from Blood sources.

With `emit = "cdylib"` (the default), builds a hidden-runtime C-ABI shared
library (`.so`, `.dylib`, `.dll`, or `.wasm`) plus an optional generated C11
header and exposes them via `CcInfo` for C/C++ consumers.

With `emit = "dylib"`, builds a Blood hot-reload dynamic image for a host
binary compiled with `export_rt = True`.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_shared_library")

blood_shared_library(
    name = "capi_shared",
    srcs = ["lib.blood"],
    ffi_symbols = ["blood_add"],
)
```

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_shared_library-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_shared_library-deps"></a>deps |  Blood library (`BloodPackageInfo`) and C/C++ library (`CcInfo`) dependencies.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_shared_library-srcs"></a>srcs |  Blood (`.blood`) source files belonging to this package.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_shared_library-data"></a>data |  Files required at runtime and exposed via Bazel runfiles.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_shared_library-allow_libc"></a>allow_libc |  Emit an `Ffi {}` block permitting `std.os.Libc` without listing additional FFI symbols.   | Boolean | optional |  `False`  |
| <a id="blood_shared_library-bloodopts"></a>bloodopts |  Additional flags passed to `blood build`.   | List of strings | optional |  `[]`  |
| <a id="blood_shared_library-c_flags"></a>c_flags |  C compiler flags passed via `Ffi.common.c_flags`.   | List of strings | optional |  `[]`  |
| <a id="blood_shared_library-c_hdrs"></a>c_hdrs |  C/ObjC header files staged alongside `c_srcs`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_shared_library-c_srcs"></a>c_srcs |  C/ObjC source files compiled by Blood via `Ffi.common.c_sources`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_shared_library-caps"></a>caps |  Allowed Blood capabilities (e.g. `['Fs', 'Stdio']`). Omit to derive from `needs`; pass `[]` for pure.   | List of strings | optional |  `["*"]`  |
| <a id="blood_shared_library-dep_caps"></a>dep_caps |  Optional comma-separated Blood capability grants per dependency (e.g. `{':http': 'Fs,Net'}`).   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: Label -> String</a> | optional |  `{}`  |
| <a id="blood_shared_library-emit"></a>emit |  Shared library kind: `cdylib` (C-ABI shared library) or `dylib` (Blood hot-reload image).   | String | optional |  `"cdylib"`  |
| <a id="blood_shared_library-emit_header"></a>emit_header |  Emit a generated C11 header (`--emit-header`) for `cdylib` targets.   | Boolean | optional |  `True`  |
| <a id="blood_shared_library-extra_srcs"></a>extra_srcs |  Additional compile-time files staged inside the Blood package directory.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_shared_library-ffi_symbols"></a>ffi_symbols |  Allowed C FFI symbol names or trailing-`*` globs for `extern service` and `@export`.   | List of strings | optional |  `[]`  |
| <a id="blood_shared_library-frameworks"></a>frameworks |  Apple framework names passed via `Ffi.common.frameworks`.   | List of strings | optional |  `[]`  |
| <a id="blood_shared_library-header_name"></a>header_name |  Filename for the generated C header (defaults to `<name>.h`).   | String | optional |  `""`  |
| <a id="blood_shared_library-include_dirs"></a>include_dirs |  Package-relative include directories passed via `Ffi.common.include_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_shared_library-ld_flags"></a>ld_flags |  Linker flags passed via `Ffi.common.ld_flags` (e.g. `-pthread`, `--export-memory`).   | List of strings | optional |  `[]`  |
| <a id="blood_shared_library-lib_dirs"></a>lib_dirs |  Package-relative library directories passed via `Ffi.common.lib_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_shared_library-libs"></a>libs |  Native library names passed via `Ffi.common.libs` (without leading `-l`).   | List of strings | optional |  `[]`  |
| <a id="blood_shared_library-lto"></a>lto |  Override LTO mode (`off`, `thin`, `full`). Requires release mode when enabled.   | String | optional |  `""`  |
| <a id="blood_shared_library-manifest"></a>manifest |  Optional explicit `package.blood` file. When omitted, one is generated from rule attributes.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_shared_library-mode"></a>mode |  Override the Blood build mode (`dev` or `release`). Leave empty to follow `//blood/settings:mode`.   | String | optional |  `""`  |
| <a id="blood_shared_library-opt"></a>opt |  Override the optimization level (`0`, `1`, `2`, `3`, `s`, `z`).   | String | optional |  `""`  |
| <a id="blood_shared_library-package_name"></a>package_name |  Blood package name declared in `package.blood` (defaults to the Bazel target `name`).   | String | optional |  `""`  |
| <a id="blood_shared_library-pgo"></a>pgo |  Override PGO mode (`off`, `generate`, `generate=<dir>`, or `use=<path>`).   | String | optional |  `""`  |
| <a id="blood_shared_library-pgo_profile"></a>pgo_profile |  Optional profile data file passed to `blood build` via `--pgo=use=<path>`.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_shared_library-rt_prefix"></a>rt_prefix |  Optional runtime symbol prefix passed via `--rt-prefix` for `cdylib` targets.   | String | optional |  `""`  |
| <a id="blood_shared_library-sanitizer"></a>sanitizer |  Override sanitizer (`none`, `asan`, `tsan`, `ubsan`).   | String | optional |  `""`  |
| <a id="blood_shared_library-src_root"></a>src_root |  Optional package-relative subdirectory containing `.blood` sources (the `src:` field in `package.blood`).   | String | optional |  `""`  |
| <a id="blood_shared_library-state_type"></a>state_type |  Qualified state type passed via `--state-type` when `emit = 'dylib'`.   | String | optional |  `""`  |
| <a id="blood_shared_library-symbols"></a>symbols |  Control `--symbols` debug info (`auto`, `on`, `off`).   | String | optional |  `"auto"`  |
| <a id="blood_shared_library-target_scope"></a>target_scope |  Package/namespace scope (`cdylib`) or entry function (`dylib`). Defaults to `<package_name>`.   | String | optional |  `""`  |


<a id="blood_static_library"></a>

## blood_static_library

<pre>
load("@rules_blood//blood:defs.bzl", "blood_static_library")

blood_static_library(<a href="#blood_static_library-name">name</a>, <a href="#blood_static_library-deps">deps</a>, <a href="#blood_static_library-srcs">srcs</a>, <a href="#blood_static_library-data">data</a>, <a href="#blood_static_library-allow_libc">allow_libc</a>, <a href="#blood_static_library-bloodopts">bloodopts</a>, <a href="#blood_static_library-c_flags">c_flags</a>, <a href="#blood_static_library-c_hdrs">c_hdrs</a>, <a href="#blood_static_library-c_srcs">c_srcs</a>, <a href="#blood_static_library-caps">caps</a>,
                     <a href="#blood_static_library-dep_caps">dep_caps</a>, <a href="#blood_static_library-emit_header">emit_header</a>, <a href="#blood_static_library-extra_srcs">extra_srcs</a>, <a href="#blood_static_library-ffi_symbols">ffi_symbols</a>, <a href="#blood_static_library-frameworks">frameworks</a>, <a href="#blood_static_library-header_name">header_name</a>,
                     <a href="#blood_static_library-include_dirs">include_dirs</a>, <a href="#blood_static_library-ld_flags">ld_flags</a>, <a href="#blood_static_library-lib_dirs">lib_dirs</a>, <a href="#blood_static_library-libs">libs</a>, <a href="#blood_static_library-lto">lto</a>, <a href="#blood_static_library-manifest">manifest</a>, <a href="#blood_static_library-mode">mode</a>, <a href="#blood_static_library-opt">opt</a>, <a href="#blood_static_library-package_name">package_name</a>,
                     <a href="#blood_static_library-pgo">pgo</a>, <a href="#blood_static_library-pgo_profile">pgo_profile</a>, <a href="#blood_static_library-rt_prefix">rt_prefix</a>, <a href="#blood_static_library-sanitizer">sanitizer</a>, <a href="#blood_static_library-src_root">src_root</a>, <a href="#blood_static_library-symbols">symbols</a>, <a href="#blood_static_library-target_scope">target_scope</a>)
</pre>

Builds a C-ABI static library archive (`.a`) from Blood `@export` functions.

Produces a static archive and (by default) an auto-generated C11 header via
`blood build --emit staticlib --emit-header`, and exposes both through `CcInfo`
so `cc_binary` and `cc_library` targets can depend on it directly.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_static_library")

blood_static_library(
    name = "capi",
    srcs = ["lib.blood"],
    ffi_symbols = ["blood_add"],
)
```

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_static_library-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_static_library-deps"></a>deps |  Blood library (`BloodPackageInfo`) and C/C++ library (`CcInfo`) dependencies.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_static_library-srcs"></a>srcs |  Blood (`.blood`) source files belonging to this package.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_static_library-data"></a>data |  Files required at runtime and exposed via Bazel runfiles.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_static_library-allow_libc"></a>allow_libc |  Emit an `Ffi {}` block permitting `std.os.Libc` without listing additional FFI symbols.   | Boolean | optional |  `False`  |
| <a id="blood_static_library-bloodopts"></a>bloodopts |  Additional flags passed to `blood build`.   | List of strings | optional |  `[]`  |
| <a id="blood_static_library-c_flags"></a>c_flags |  C compiler flags passed via `Ffi.common.c_flags`.   | List of strings | optional |  `[]`  |
| <a id="blood_static_library-c_hdrs"></a>c_hdrs |  C/ObjC header files staged alongside `c_srcs`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_static_library-c_srcs"></a>c_srcs |  C/ObjC source files compiled by Blood via `Ffi.common.c_sources`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_static_library-caps"></a>caps |  Allowed Blood capabilities (e.g. `['Fs', 'Stdio']`). Omit to derive from `needs`; pass `[]` for pure.   | List of strings | optional |  `["*"]`  |
| <a id="blood_static_library-dep_caps"></a>dep_caps |  Optional comma-separated Blood capability grants per dependency (e.g. `{':http': 'Fs,Net'}`).   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: Label -> String</a> | optional |  `{}`  |
| <a id="blood_static_library-emit_header"></a>emit_header |  Emit a generated C11 header (`--emit-header`) and expose it via `CcInfo` and the `header` output group.   | Boolean | optional |  `True`  |
| <a id="blood_static_library-extra_srcs"></a>extra_srcs |  Additional compile-time files staged inside the Blood package directory.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_static_library-ffi_symbols"></a>ffi_symbols |  Allowed C FFI symbol names or trailing-`*` globs for `extern service` and `@export`.   | List of strings | optional |  `[]`  |
| <a id="blood_static_library-frameworks"></a>frameworks |  Apple framework names passed via `Ffi.common.frameworks`.   | List of strings | optional |  `[]`  |
| <a id="blood_static_library-header_name"></a>header_name |  Filename for the generated C header (defaults to `<name>.h`).   | String | optional |  `""`  |
| <a id="blood_static_library-include_dirs"></a>include_dirs |  Package-relative include directories passed via `Ffi.common.include_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_static_library-ld_flags"></a>ld_flags |  Linker flags passed via `Ffi.common.ld_flags` (e.g. `-pthread`, `--export-memory`).   | List of strings | optional |  `[]`  |
| <a id="blood_static_library-lib_dirs"></a>lib_dirs |  Package-relative library directories passed via `Ffi.common.lib_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_static_library-libs"></a>libs |  Native library names passed via `Ffi.common.libs` (without leading `-l`).   | List of strings | optional |  `[]`  |
| <a id="blood_static_library-lto"></a>lto |  Override LTO mode (`off`, `thin`, `full`). Requires release mode when enabled.   | String | optional |  `""`  |
| <a id="blood_static_library-manifest"></a>manifest |  Optional explicit `package.blood` file. When omitted, one is generated from rule attributes.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_static_library-mode"></a>mode |  Override the Blood build mode (`dev` or `release`). Leave empty to follow `//blood/settings:mode`.   | String | optional |  `""`  |
| <a id="blood_static_library-opt"></a>opt |  Override the optimization level (`0`, `1`, `2`, `3`, `s`, `z`).   | String | optional |  `""`  |
| <a id="blood_static_library-package_name"></a>package_name |  Blood package name declared in `package.blood` (defaults to the Bazel target `name`).   | String | optional |  `""`  |
| <a id="blood_static_library-pgo"></a>pgo |  Override PGO mode (`off`, `generate`, `generate=<dir>`, or `use=<path>`).   | String | optional |  `""`  |
| <a id="blood_static_library-pgo_profile"></a>pgo_profile |  Optional profile data file passed to `blood build` via `--pgo=use=<path>`.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_static_library-rt_prefix"></a>rt_prefix |  Optional runtime symbol prefix passed via `--rt-prefix` to avoid symbol collisions across multiple embedded Blood archives.   | String | optional |  `""`  |
| <a id="blood_static_library-sanitizer"></a>sanitizer |  Override sanitizer (`none`, `asan`, `tsan`, `ubsan`).   | String | optional |  `""`  |
| <a id="blood_static_library-src_root"></a>src_root |  Optional package-relative subdirectory containing `.blood` sources (the `src:` field in `package.blood`).   | String | optional |  `""`  |
| <a id="blood_static_library-symbols"></a>symbols |  Control `--symbols` debug info (`auto`, `on`, `off`).   | String | optional |  `"auto"`  |
| <a id="blood_static_library-target_scope"></a>target_scope |  Blood package or namespace scope whose `@export` definitions are compiled (defaults to `<package_name>`).   | String | optional |  `""`  |


<a id="blood_test"></a>

## blood_test

<pre>
load("@rules_blood//blood:defs.bzl", "blood_test")

blood_test(<a href="#blood_test-name">name</a>, <a href="#blood_test-deps">deps</a>, <a href="#blood_test-srcs">srcs</a>, <a href="#blood_test-data">data</a>, <a href="#blood_test-all_reaching">all_reaching</a>, <a href="#blood_test-allow_libc">allow_libc</a>, <a href="#blood_test-blood_tags">blood_tags</a>, <a href="#blood_test-c_flags">c_flags</a>, <a href="#blood_test-c_hdrs">c_hdrs</a>, <a href="#blood_test-c_srcs">c_srcs</a>,
           <a href="#blood_test-caps">caps</a>, <a href="#blood_test-dep_caps">dep_caps</a>, <a href="#blood_test-engine">engine</a>, <a href="#blood_test-env">env</a>, <a href="#blood_test-exact">exact</a>, <a href="#blood_test-extra_args">extra_args</a>, <a href="#blood_test-extra_srcs">extra_srcs</a>, <a href="#blood_test-fail_fast">fail_fast</a>, <a href="#blood_test-ffi_symbols">ffi_symbols</a>, <a href="#blood_test-filter">filter</a>,
           <a href="#blood_test-frameworks">frameworks</a>, <a href="#blood_test-fuzz">fuzz</a>, <a href="#blood_test-guard">guard</a>, <a href="#blood_test-include_dirs">include_dirs</a>, <a href="#blood_test-ld_flags">ld_flags</a>, <a href="#blood_test-lib">lib</a>, <a href="#blood_test-lib_dirs">lib_dirs</a>, <a href="#blood_test-libs">libs</a>, <a href="#blood_test-manifest">manifest</a>, <a href="#blood_test-mode">mode</a>,
           <a href="#blood_test-package_name">package_name</a>, <a href="#blood_test-sanitizer">sanitizer</a>, <a href="#blood_test-seed">seed</a>, <a href="#blood_test-seeds">seeds</a>, <a href="#blood_test-show_output">show_output</a>, <a href="#blood_test-shrink_probes">shrink_probes</a>, <a href="#blood_test-skip_blood_tags">skip_blood_tags</a>,
           <a href="#blood_test-src_root">src_root</a>, <a href="#blood_test-test_caps">test_caps</a>, <a href="#blood_test-trials">trials</a>)
</pre>

Runs Blood unit, property, and model-checking tests under `bazel test`.

Supports two idiomatic styles:
1. **White-box / inline library testing**: set `lib = ":my_lib"` (optionally
   adding sibling `*_tests.blood` files in `srcs` and test-only `deps`).
   Tests run inside `my_lib`'s package namespace and can access `priv` items.
2. **Standalone integration tests**: omit `lib`, provide test `.blood` files
   in `srcs` and dependencies in `deps`.

Bazel's `--test_filter=<substr>`, Bazel test sharding (`shard_count`), and
JUnit XML (`XML_OUTPUT_FILE`) are supported natively via `hermetic_launcher`
and the pure-Blood `blood_runner` (no POSIX shell required). A `BloodCheck`
validation action is also registered so `bazel build //pkg:my_test` catches
type and ownership errors early.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_test")

blood_test(
    name = "math_test",
    lib = ":math",
)
```

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_test-name"></a>name |  A unique name for this target.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_test-deps"></a>deps |  Blood library (`BloodPackageInfo`) and C/C++ library (`CcInfo`) dependencies.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_test-srcs"></a>srcs |  Blood (`.blood`) source files belonging to this package.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_test-data"></a>data |  Files required at runtime and exposed via Bazel runfiles.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_test-all_reaching"></a>all_reaching |  Pass `--all-reaching` to lift Blood's 500-test default cap.   | Boolean | optional |  `True`  |
| <a id="blood_test-allow_libc"></a>allow_libc |  Emit an `Ffi {}` block permitting `std.os.Libc` without listing additional FFI symbols.   | Boolean | optional |  `False`  |
| <a id="blood_test-blood_tags"></a>blood_tags |  Select only Blood tests carrying these tags (`--tag`).   | List of strings | optional |  `[]`  |
| <a id="blood_test-c_flags"></a>c_flags |  C compiler flags passed via `Ffi.common.c_flags`.   | List of strings | optional |  `[]`  |
| <a id="blood_test-c_hdrs"></a>c_hdrs |  C/ObjC header files staged alongside `c_srcs`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_test-c_srcs"></a>c_srcs |  C/ObjC source files compiled by Blood via `Ffi.common.c_sources`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_test-caps"></a>caps |  Allowed Blood capabilities (e.g. `['Fs', 'Stdio']`). Omit to derive from `needs`; pass `[]` for pure.   | List of strings | optional |  `["*"]`  |
| <a id="blood_test-dep_caps"></a>dep_caps |  Optional comma-separated Blood capability grants per dependency (e.g. `{':http': 'Fs,Net'}`).   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: Label -> String</a> | optional |  `{}`  |
| <a id="blood_test-engine"></a>engine |  Blood test execution engine (`auto`, `vm`, or `native`).   | String | optional |  `"auto"`  |
| <a id="blood_test-env"></a>env |  Additional environment variables exposed to the test process.   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: String -> String</a> | optional |  `{}`  |
| <a id="blood_test-exact"></a>exact |  Pass `--exact` so `-k` filters match test names verbatim.   | Boolean | optional |  `False`  |
| <a id="blood_test-extra_args"></a>extra_args |  Additional flags passed verbatim to `blood test`.   | List of strings | optional |  `[]`  |
| <a id="blood_test-extra_srcs"></a>extra_srcs |  Additional compile-time files staged inside the Blood package directory.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_test-fail_fast"></a>fail_fast |  Stop on the first failing test (`--fail-fast`).   | Boolean | optional |  `False`  |
| <a id="blood_test-ffi_symbols"></a>ffi_symbols |  Allowed C FFI symbol names or trailing-`*` globs for `extern service` and `@export`.   | List of strings | optional |  `[]`  |
| <a id="blood_test-filter"></a>filter |  Substring filters passed via `-k` to `blood test`.   | List of strings | optional |  `[]`  |
| <a id="blood_test-frameworks"></a>frameworks |  Apple framework names passed via `Ffi.common.frameworks`.   | List of strings | optional |  `[]`  |
| <a id="blood_test-fuzz"></a>fuzz |  Enable fuzz search budget passed via `--fuzz` (e.g. `'50'` candidates or `'10s'`).   | String | optional |  `""`  |
| <a id="blood_test-guard"></a>guard |  Enable Blood guard allocator (`off`, `on`, or `underflow`).   | String | optional |  `"off"`  |
| <a id="blood_test-include_dirs"></a>include_dirs |  Package-relative include directories passed via `Ffi.common.include_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_test-ld_flags"></a>ld_flags |  Linker flags passed via `Ffi.common.ld_flags` (e.g. `-pthread`, `--export-memory`).   | List of strings | optional |  `[]`  |
| <a id="blood_test-lib"></a>lib |  Optional `blood_library` target under test. Inherits its package name, sources, deps, capabilities, and FFI config for white-box testing.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_test-lib_dirs"></a>lib_dirs |  Package-relative library directories passed via `Ffi.common.lib_dirs`.   | List of strings | optional |  `[]`  |
| <a id="blood_test-libs"></a>libs |  Native library names passed via `Ffi.common.libs` (without leading `-l`).   | List of strings | optional |  `[]`  |
| <a id="blood_test-manifest"></a>manifest |  Optional explicit `package.blood` file. When omitted, one is generated from rule attributes.   | <a href="https://bazel.build/concepts/labels">Label</a> | optional |  `None`  |
| <a id="blood_test-mode"></a>mode |  Override test build mode (`dev` or `release`). Leave empty to follow `//blood/settings:mode`.   | String | optional |  `""`  |
| <a id="blood_test-package_name"></a>package_name |  Blood package name declared in `package.blood` (defaults to the Bazel target `name`).   | String | optional |  `""`  |
| <a id="blood_test-sanitizer"></a>sanitizer |  Override sanitizer (`none`, `asan`, `tsan`, `ubsan`).   | String | optional |  `""`  |
| <a id="blood_test-seed"></a>seed |  Deterministic property-test seed (`--seed`).   | String | optional |  `""`  |
| <a id="blood_test-seeds"></a>seeds |  Property-test seed batch (`--seeds N` or `START:COUNT`).   | String | optional |  `""`  |
| <a id="blood_test-show_output"></a>show_output |  Pass `--show-output` to print captured stdout/stderr for passing tests.   | Boolean | optional |  `False`  |
| <a id="blood_test-shrink_probes"></a>shrink_probes |  Maximum property-test shrink probes (`--shrink-probes`, 0 uses Blood default).   | Integer | optional |  `0`  |
| <a id="blood_test-skip_blood_tags"></a>skip_blood_tags |  Skip Blood tests carrying these tags (`--skip-tag`).   | List of strings | optional |  `[]`  |
| <a id="blood_test-src_root"></a>src_root |  Optional package-relative subdirectory containing `.blood` sources (the `src:` field in `package.blood`).   | String | optional |  `""`  |
| <a id="blood_test-test_caps"></a>test_caps |  Additional Blood capabilities granted only during test execution (`test_caps:` in `package.blood`).   | List of strings | optional |  `["*"]`  |
| <a id="blood_test-trials"></a>trials |  Number of property-test trials (`--trials`, 0 uses Blood default).   | Integer | optional |  `0`  |


<a id="blood_package"></a>

## blood_package

<pre>
load("@rules_blood//blood:defs.bzl", "blood_package")

blood_package(*, <a href="#blood_package-name">name</a>, <a href="#blood_package-deps">deps</a>, <a href="#blood_package-srcs">srcs</a>, <a href="#blood_package-data">data</a>, <a href="#blood_package-allow_libc">allow_libc</a>, <a href="#blood_package-c_flags">c_flags</a>, <a href="#blood_package-c_hdrs">c_hdrs</a>, <a href="#blood_package-c_srcs">c_srcs</a>, <a href="#blood_package-caps">caps</a>, <a href="#blood_package-dep_caps">dep_caps</a>,
              <a href="#blood_package-extra_srcs">extra_srcs</a>, <a href="#blood_package-ffi_symbols">ffi_symbols</a>, <a href="#blood_package-frameworks">frameworks</a>, <a href="#blood_package-include_dirs">include_dirs</a>, <a href="#blood_package-ld_flags">ld_flags</a>, <a href="#blood_package-lib_dirs">lib_dirs</a>, <a href="#blood_package-libs">libs</a>, <a href="#blood_package-manifest">manifest</a>,
              <a href="#blood_package-package_name">package_name</a>, <a href="#blood_package-src_root">src_root</a>, <a href="#blood_package-test_caps">test_caps</a>, <a href="#blood_package-test_data">test_data</a>, <a href="#blood_package-test_deps">test_deps</a>, <a href="#blood_package-test_engine">test_engine</a>, <a href="#blood_package-test_size">test_size</a>,
              <a href="#blood_package-test_srcs">test_srcs</a>, <a href="#blood_package-visibility">visibility</a>, <a href="#blood_package-with_lint">with_lint</a>, <a href="#blood_package-with_test">with_test</a>)
</pre>

Symbolic macro defining a Blood library together with its companion test and lint targets.

Expands to:
- `<name>`: `blood_library` target with `visibility`.
- `<name>_test`: `blood_test(lib = ":<name>", srcs = test_srcs, deps = test_deps, ...)` when `with_test = True`.
- `<name>_lint_test`: `blood_lint_test(target = ":<name>")` when `with_lint = True`.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_package")

blood_package(
    name = "math",
    srcs = ["math.blood"],
    test_srcs = ["math_tests.blood"],
)
```

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_package-name"></a>name |  A unique name for this macro instance. Normally, this is also the name for the macro's main or only target. The names of any other targets that this macro might create will be this name with a string suffix.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_package-deps"></a>deps |  Blood or C/C++ library dependencies.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_package-srcs"></a>srcs |  Blood (`.blood`) library source files.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | required |  |
| <a id="blood_package-data"></a>data |  -   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_package-allow_libc"></a>allow_libc |  -   | Boolean | optional |  `False`  |
| <a id="blood_package-c_flags"></a>c_flags |  -   | List of strings | optional |  `[]`  |
| <a id="blood_package-c_hdrs"></a>c_hdrs |  -   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_package-c_srcs"></a>c_srcs |  -   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_package-caps"></a>caps |  Allowed Blood capabilities for the library.   | List of strings | optional |  `["*"]`  |
| <a id="blood_package-dep_caps"></a>dep_caps |  Optional comma-separated Blood capability grants per dependency.   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: Label -> String</a> | optional |  `{}`  |
| <a id="blood_package-extra_srcs"></a>extra_srcs |  -   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_package-ffi_symbols"></a>ffi_symbols |  -   | List of strings | optional |  `[]`  |
| <a id="blood_package-frameworks"></a>frameworks |  -   | List of strings | optional |  `[]`  |
| <a id="blood_package-include_dirs"></a>include_dirs |  -   | List of strings | optional |  `[]`  |
| <a id="blood_package-ld_flags"></a>ld_flags |  -   | List of strings | optional |  `[]`  |
| <a id="blood_package-lib_dirs"></a>lib_dirs |  -   | List of strings | optional |  `[]`  |
| <a id="blood_package-libs"></a>libs |  -   | List of strings | optional |  `[]`  |
| <a id="blood_package-manifest"></a>manifest |  Optional explicit `package.blood` manifest.   | <a href="https://bazel.build/concepts/labels">Label</a>; <a href="https://bazel.build/reference/be/common-definitions#configurable-attributes">nonconfigurable</a> | optional |  `None`  |
| <a id="blood_package-package_name"></a>package_name |  Blood package name (defaults to `name`).   | String | optional |  `""`  |
| <a id="blood_package-src_root"></a>src_root |  Optional package-relative source subdirectory.   | String | optional |  `""`  |
| <a id="blood_package-test_caps"></a>test_caps |  Additional capabilities granted during tests.   | List of strings | optional |  `["*"]`  |
| <a id="blood_package-test_data"></a>test_data |  Runtime data files for `<name>_test`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_package-test_deps"></a>test_deps |  Additional test-only dependencies for `<name>_test`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_package-test_engine"></a>test_engine |  Blood test execution engine (`auto`, `vm`, or `native`).   | String | optional |  `"auto"`  |
| <a id="blood_package-test_size"></a>test_size |  Bazel test size (`small`, `medium`, `large`, `enormous`) for `<name>_test`.   | String; <a href="https://bazel.build/reference/be/common-definitions#configurable-attributes">nonconfigurable</a> | optional |  `"small"`  |
| <a id="blood_package-test_srcs"></a>test_srcs |  Additional test-only `.blood` files for `<name>_test`.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood_package-visibility"></a>visibility |  The visibility to be passed to this macro's exported targets. It always implicitly includes the location where this macro is instantiated, so this attribute only needs to be explicitly set if you want the macro's targets to be additionally visible somewhere else.   | <a href="https://bazel.build/concepts/labels">List of labels</a>; <a href="https://bazel.build/reference/be/common-definitions#configurable-attributes">nonconfigurable</a> | optional |  |
| <a id="blood_package-with_lint"></a>with_lint |  Emit a companion `<name>_lint_test` `blood_lint_test` target.   | Boolean; <a href="https://bazel.build/reference/be/common-definitions#configurable-attributes">nonconfigurable</a> | optional |  `True`  |
| <a id="blood_package-with_test"></a>with_test |  Emit a companion `<name>_test` `blood_test` target.   | Boolean; <a href="https://bazel.build/reference/be/common-definitions#configurable-attributes">nonconfigurable</a> | optional |  `True`  |


