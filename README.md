# rules_blood

[![CI](https://github.com/agluszak/rules_blood/actions/workflows/ci.yml/badge.svg)](https://github.com/agluszak/rules_blood/actions/workflows/ci.yml)

Community-maintained Bazel 9+ (Bzlmod-only) rules for the [Blood](https://github.com/anomalyco/blood) programming language.

> Note: This is an independent community project and is not affiliated with or endorsed by Anomaly.

## Highlights

- **Bazel 9+ / Bzlmod-only**: zero legacy `WORKSPACE` glue, reproducible module extensions (`reproducible = True`), Bazel 9 Facts API caching for upstream `SHA256SUMS.txt` resolution, and native symbolic macros (`blood_package`).
- **Lazy hermetic toolchains**: `@blood_toolchains` declares `toolchain()` targets separately from platform SDK repositories, so Bazel downloads only the execution platform's Blood archive (`linux-x86_64`, `linux-arm64`, `macos-arm64`, `windows-x86_64`).
- **Decoupled toolchains & ready-made platforms**:
  - Execution compiler selection (`//blood:toolchain_type`) is decoupled from cross-compilation target triples (`//blood/target:toolchain_type`), with ready-to-use `platform()` targets under `//blood/platforms:*` (Linux glibc/musl, macOS arm64, Windows, `wasm32_unknown`, `wasm32_wasi`).
  - `blood_library` and `blood_lint_test` do not require a C++ toolchain (`fragments = ["cpp"]` is only required for link/test/bench rules).
  - Pairs seamlessly with hermetic `@llvm` toolchains (`clang` + version-matched `ld.lld` + `wasm-ld` for ThinLTO and WebAssembly without host linker leaks).
- **Hermetic actions, pure-Blood runners & multiplex persistent workers**:
  - Dereferences Bazel sandbox symlinks into regular files (satisfying Blood's `O_NOFOLLOW` package checks), isolates `HOME`/XDG cache/`--db`, and enforces offline compiler execution.
  - `blood_test`, `blood_lint_test`, and `blood_bench` run via [`hermetic_launcher`](https://github.com/hermeticbuild/hermetic-launcher) `1.0.0` + a pure-Blood `blood_runner` binary (zero POSIX shell runner scripts).
  - Supports a 4-lane concurrent **multiplex** Bazel JSON persistent worker (`--@rules_blood//blood/settings:use_worker=true`, `supports-multiplex-workers: 1`) and a zero-`/bin/sh` pure-Blood action runner (`--@rules_blood//blood/settings:runner=blood`).
- **Bidirectional C/C++ (`CcInfo`) interop, PGO & hot-reload**:
  - Blood targets can depend directly on `cc_library` targets via `deps`, forwarding both static archives/link flags AND `CcInfo.compilation_context` headers/include directories/preprocessor defines to inline `c_srcs`.
  - `blood_static_library` and `blood_shared_library(emit = "cdylib")` emit `.a`/`.so`/`.dylib`/`.wasm` + auto-generated C11 headers (`--emit-header`) and export `CcInfo` for `cc_binary`, `cc_library`, and `cc_test`.
  - Supports `--@rules_blood//blood/settings:pgo` (`gen` / `use`) and `pgo_profile` for profile-guided optimization.
  - `blood_binary(export_rt = True)` pairs with `blood_shared_library(emit = "dylib", state_type = ...)` and exposes the `.state-abi.json` sidecar via `--output_groups=state_abi`.
- **First-party Blood packages & verified `package.lock` imports**:
  - `@rules_blood//blood:packages.bzl` imports official Blood packages (`csv`, `pty`, `toml`, `http`, etc.) or pinned `package.lock` graphs as native `blood_library` targets, including OS-specific `ffi.{linux,macos,windows}` `select(...)` blocks.
  - Supports both GitHub archive downloads and non-GitHub `git` repository fallback (`file://`, GitLab, self-hosted Git) with Blood's exact `blake3:` (`blood.pkg.tree.v1`) tree-hash verification enabled by default.
- **First-class testing, sharding, benchmarking & runfiles**:
  - `blood_library` and `blood_test` register `BloodCheck` validation actions (`_validation` output group).
  - `blood_test` supports white-box library testing (`lib = ":my_lib"`), standalone tests, native Bazel test sharding (`shard_count`), `--test_filter` forwarding, in-process JUnit XML (`XML_OUTPUT_FILE`), and Blood's `--guard`, `--tag`, `--skip-tag`, `--seed`, `--seeds`, `--fuzz`, and `--trials` flags.
  - `blood_bench` builds and runs `blood bench` microbenchmarks via `bazelisk run`.
  - `@rules_blood//blood/runfiles` provides Bazel runfiles resolution (manifest, directory, and Bzlmod `_repo_mapping`) in pure Blood.
  - `@rules_blood//blood/worker` turns a Blood program into a multiplex persistent worker for your own rules.
- **Gazelle v2 plugin (`gazelle/`)**: optional standalone Bzlmod module (`rules_blood_gazelle_plugin`) built on Gazelle v2 (`2.0.0-beta.3`) that generates `blood_library`, `blood_binary`, `blood_test`, `blood_lint_test`, and `blood_bench` rules with cross-package resolution and lazy indexing (`# gazelle:blood_search`).

## Requirements

- **Bazel 9.0+** (this repository pins `9.4.0` in `.bazelversion` for Bazelisk)
- **Clang 16+** (automatically paired with sibling `ld.lld` and `wasm-ld` from Bazel's `cc_toolchain` when it is Clang — such as a hermetic `@llvm` toolchain — or via host `clang` / `--@rules_blood//blood/settings:cc=...`)

## API Documentation

Generated Stardoc reference documentation lives in `docs/`:

- [Rules and Macros (`//blood:defs.bzl`)](docs/rules.md)
- [Providers (`//blood:providers.bzl`)](docs/providers.md)
- [Toolchain Rules (`//blood:toolchain.bzl`)](docs/toolchains.md)
- [Host Toolchain Repository Rule (`//blood:host_toolchain.bzl`)](docs/host_toolchain.md)
- [Toolchain Module Extension (`//blood:extensions.bzl`)](docs/extensions.md)
- [Package & Lockfile Extension (`//blood:packages.bzl`)](docs/packages.md)

## Quickstart

### `MODULE.bazel`

```starlark
module(
    name = "my_project",
    bazel_compatibility = [">=9.0.0"],
)

bazel_dep(name = "rules_blood", version = "0.0.0")
# Until published to BCR, pin a commit or release tag via git_override / archive_override:
git_override(
    module_name = "rules_blood",
    commit = "<commit-sha>",
    remote = "https://github.com/agluszak/rules_blood.git",
)

blood = use_extension("@rules_blood//blood:extensions.bzl", "blood")
blood.toolchain(
    version = "0.0.22",
    default = True,
)
use_repo(blood, "blood_toolchains")  # optional: needed to reference @blood_toolchains//:version
register_toolchains("@blood_toolchains//:all")
```

Known releases in `//blood/private:versions.json` resolve completely offline. Any newer upstream release `X.Y.Z` is resolved automatically from GitHub's `SHA256SUMS.txt` and pinned in `MODULE.bazel.lock` via Bazel's Facts API. You can also supply custom indices (`blood.index`), mirrors (`blood.mirrors`), a custom GitHub repo (`blood.repo`), local host installations (`blood_path_toolchain`), or expose the host Blood SDK to repository rules via `blood_host_toolchain`.

### `BUILD.bazel`

```starlark
load(
    "@rules_blood//blood:defs.bzl",
    "blood_bench",
    "blood_binary",
    "blood_library",
    "blood_lint_test",
    "blood_package",
    "blood_shared_library",
    "blood_static_library",
    "blood_test",
)

# Bazel 9 symbolic macro creating :math, :math_test, and :math_lint_test
blood_package(
    name = "math",
    srcs = ["math.blood"],
    caps = [],  # pure: zero capabilities
    test_srcs = ["math_tests.blood"],
)

blood_binary(
    name = "app",
    srcs = ["main.blood"],
    deps = [":math"],
)

blood_bench(
    name = "math_bench",
    srcs = ["math_bench.blood"],
    lib = ":math",
)
```

## Official Packages and `package.lock` (`@rules_blood//blood:packages.bzl`)

Import first-party packages from the Blood repository or an existing `package.lock` (including OS-specific `ffi.{linux,macos,windows}` links and `blake3:` tree-hash verification):

```starlark
blood_packages = use_extension("@rules_blood//blood:packages.bzl", "blood_packages")
blood_packages.official(
    name = "blood_packages",
    version = "0.0.22",
    packages = ["csv", "pty", "toml"],
)
# Or import a Blood package.lock file directly (supports GitHub archives + non-GitHub git repos):
# blood_packages.from_lock(
#     name = "blood_deps",
#     lock = "//:package.lock",
#     verify_hashes = True,  # verifies blake3: tree digests by default
# )
use_repo(blood_packages, "blood_packages")
```

Then depend on `@blood_packages//:csv`, `@blood_packages//:pty`, or `@blood_packages//:toml` from any Blood target.

## Gazelle Plugin (`gazelle/`)

`rules_blood_gazelle_plugin` lives in the standalone `gazelle/` Bzlmod sub-module (so core `rules_blood` has zero Go dependencies) and implements the native **Gazelle v2** (`2.0.0-beta.3`) extension API:

```starlark
# MODULE.bazel
bazel_dep(name = "gazelle", version = "2.0.0-beta.3")
bazel_dep(name = "rules_blood", version = "0.0.0")
bazel_dep(name = "rules_blood_gazelle_plugin", version = "0.0.0")
```

```starlark
# Root BUILD.bazel
load("@gazelle//:def.bzl", "gazelle")

# gazelle:resolve blood csv @blood_packages//:csv
# gazelle:blood_search pkg

gazelle(
    name = "gazelle",
    gazelle = "@rules_blood_gazelle_plugin//:gazelle_bin",
)
```

Supported directives: `# gazelle:blood_enabled`, `# gazelle:blood_lint`, `# gazelle:blood_search`, `# gazelle:blood_test_size`, `# gazelle:blood_visibility`, and `# gazelle:resolve blood <pkg> <label>`. See `e2e/gazelle/` for a full working example.

## Runfiles (`@rules_blood//blood/runfiles`)

Use the pure-Blood `bazel.runfiles` library together with `$(rlocationpath ...)` in `env`:

```starlark
blood_test(
    name = "my_test",
    size = "small",
    srcs = ["my_tests.blood"],
    data = ["fixture.txt"],
    env = {"FIXTURE_RLOC": "$(rlocationpath fixture.txt)"},
    deps = ["@rules_blood//blood/runfiles"],
)
```

```blood
let rf = bazel.runfiles.Runfiles.create()?
let path = rf.rlocation(std.sys.Env.var("FIXTURE_RLOC") ?? "")?
let content = std.sys.Fs.read_text(path)?
```

## Persistent workers (`@rules_blood//blood/worker`)

Write your own action tools as Bazel persistent workers with the `bazel.worker` library, which `rules_blood` uses for its own actions. The same program also runs as an ordinary one-shot tool:

```blood
priv fn run(request: bazel.worker.Request) -> bazel.worker.Response {
    // `request.arguments` includes the lines of the action's parameter file.
    bazel.worker.Response { exit_code: 0, output: "" }
}

pub fn main() -> u8 {
    provide { std.sys.Host, std.tasks.Tasks = std.tasks.PoolTasks } {
        bazel.worker.serve(std.os.args(), 4, |request: bazel.worker.Request| -> bazel.worker.Response { run(request) })
    }
}
```

The action needs a parameter file (`args.use_param_file("@%s", use_always = True)`, format `multiline`) and these `execution_requirements`: `"supports-workers": "1"`, `"supports-multiplex-workers": "1"` and `"requires-worker-protocol": "json"`.

## C/C++ Interop (`CcInfo`)

Blood calling a Bazel `cc_library` (headers, includes, defines, and archives are forwarded automatically):

```starlark
load("@rules_cc//cc:cc_library.bzl", "cc_library")
load("@rules_blood//blood:defs.bzl", "blood_library")

cc_library(
    name = "native_mul",
    srcs = ["native_mul.c"],
    hdrs = ["native_mul.h"],
    defines = ["MUL_BIAS=1"],
)

blood_library(
    name = "ffi_math",
    srcs = ["ffi_math.blood"],
    c_srcs = ["bridge.c"],  # can #include "native_mul.h" and see MUL_BIAS
    ffi_symbols = ["native_mul"],
    deps = [":native_mul"],
)
```

C/C++ calling a Blood `@export` library:

```starlark
load("@rules_cc//cc:cc_test.bzl", "cc_test")
load("@rules_blood//blood:defs.bzl", "blood_static_library")

blood_static_library(
    name = "capi",
    srcs = ["capi.blood"],
    ffi_symbols = ["blood_*"],
)

cc_test(
    name = "consumer_test",
    srcs = ["consumer_test.c"],  # #include "capi.h"
    deps = [":capi"],
)
```

## Cross-Compilation & Hermetic LLVM (`@llvm`)

Use the built-in platform definitions under `@rules_blood//blood/platforms:*`:

```sh
bazelisk build --platforms=@rules_blood//blood/platforms:wasm32_unknown //my_pkg:wasm_mod
bazelisk build --platforms=@rules_blood//blood/platforms:wasm32_wasi //my_pkg:wasi_app
bazelisk build --platforms=@rules_blood//blood/platforms:linux_arm64_musl //my_pkg:app
```

When paired with a hermetic Clang/LLVM `cc_toolchain` (such as `@llvm` from BCR — see `e2e/llvm_toolchain/`), `rules_blood` automatically picks up `clang` together with its sibling `ld.lld` and `wasm-ld` binaries and isolates linker discovery so ThinLTO and WebAssembly links stay version-matched without host linker interference.

macOS targets are the exception for LTO: Blood always links them with Apple's `ld`, which cannot read bitcode from a Clang newer than Xcode's. Use `lto = "off"` there when pairing with a newer Clang.

## Windows (experimental)

Windows x86_64 hosts are supported from Blood 0.0.21, whose own Windows port is experimental. Actions need no Bash or other POSIX shell. You need:

- Clang 16+ with `lld-link`, from [LLVM](https://github.com/llvm/llvm-project/releases) or Visual Studio. Blood finds standard installations itself; otherwise set `--@rules_blood//blood/settings:cc=C:/path/to/clang.exe`.
- Visual Studio Build Tools with the C++ workload and a Windows SDK.
- A short output base, because paths inside the Blood SDK are long. For example, put `startup --output_base=C:/b` in your `.bazelrc`.

`blood_static_library` is not available for Windows targets; use `blood_shared_library`. Blood can target Windows on Arm (`//blood/platforms:windows_arm64`), but has no compiler release that runs there.

## Multiplex Persistent Worker & Pure-Blood Action Runner

Enable the 4-lane concurrent pure-Blood Bazel multiplex persistent worker (`supports-multiplex-workers: 1`) to reuse warm Blood `--db` and `$HOME` object caches across actions, or switch one-shot actions off `/bin/sh` to the pure-Blood runner:

```sh
# Multiplex persistent worker
bazelisk build --@rules_blood//blood/settings:use_worker=true //...
bazelisk test --blood_worker=true //...

# One-shot pure-Blood action runner (zero /bin/sh)
bazelisk build --@rules_blood//blood/settings:runner=blood //...
bazelisk build --blood_runner=blood //...
```

The caches are in `rules_blood_worker` in Bazel's output base, so they survive a worker that Bazel kills, such as after an error in another file. Those of a target that nobody has built for three days are removed. `bazel clean --expunge` removes them all.

## Build Settings and Output Groups

| Flag | Default | Description |
| --- | --- | --- |
| `--@rules_blood//blood/settings:mode` | `auto` | `auto` (`-c opt` -> `release`, else `dev`), `dev`, or `release` |
| `--@rules_blood//blood/settings:opt` | `""` | Optimization level: `0`, `1`, `2`, `3`, `s`, `z` |
| `--@rules_blood//blood/settings:lto` | `""` | LTO mode: `off`, `thin`, `full` (requires `release`) |
| `--@rules_blood//blood/settings:pgo` | `""` | PGO mode: `gen` or `use` (pair `use` with `pgo_profile` attr) |
| `--@rules_blood//blood/settings:sanitizer` | `none` | `none`, `asan`, `tsan`, `ubsan` |
| `--@rules_blood//blood/settings:symbols` | `auto` | Emit DWARF symbols (`auto` enables under `-c dbg`, `on`, `off`) |
| `--@rules_blood//blood/settings:cpu` | `""` | Sets `BLOOD_CPU` (e.g. `generic`) |
| `--@rules_blood//blood/settings:cc` | `""` | Sets `BLOOD_CC` (explicit Clang driver path) |
| `--@rules_blood//blood/settings:wasm_ld` | `""` | Sets `BLOOD_WASM_LD` |
| `--@rules_blood//blood/settings:ld` | `""` | Sets `BLOOD_LD` |
| `--@rules_blood//blood/settings:musl_sysroot` | `""` | Sets `BLOOD_MUSL_SYSROOT` |
| `--@rules_blood//blood/settings:check_libraries` | `True` | Toggle `BloodCheck` validation actions on `blood_library` |
| `--@rules_blood//blood/settings:use_worker` | `False` | Run `Blood*` compilation/check/lint actions through the multiplex persistent worker |
| `--@rules_blood//blood/settings:runner` | `sh` | Action runner executable: `sh` or `blood` (pure-Blood non-shell runner). Windows hosts always use `blood` |
| `--@rules_blood//blood/settings:bloodopt` | `[]` | Extra flags appended to `blood build` |
| `--@blood_toolchains//:version` | default | Select among multiple registered Blood SDK versions |

Output groups:

- `--output_groups=blood_ir` on `blood_binary`: emits LLVM IR shards into `<name>.ir/`.
- `--output_groups=blood_check`: runs `blood check`.
- `--output_groups=blood_lint`: runs `blood lint`.
- `--output_groups=library` on `blood_shared_library`: emits only the shared library artifact.
- `--output_groups=header` on `blood_static_library` / `blood_shared_library`: emits only the generated `.h` header.
- `--output_groups=state_abi` on `blood_shared_library`: emits the `.state-abi.json` hot-reload ABI sidecar when `state_type` is set.

## Development

```sh
# Build and run all root unit, analysis, rule, docs, and buildifier tests
bazelisk test //...

# Test under pure-Blood non-shell action runner
bazelisk test --blood_runner=blood //tests/simple_binary/... //tests/multi_package/...

# Test under multiplex persistent worker mode
bazelisk test --blood_worker=true //blood/runfiles/... //blood/worker/... //tests/...

# Run all rules_bazel_integration_test E2E workspaces
# (e2e/smoke, e2e/llvm_toolchain, e2e/gazelle, e2e/cli_matrix, gazelle/)
bazelisk test //tests/integration:integration_tests

# Regenerate Stardoc docs
bazelisk run //docs:update

# Auto-format Starlark and BUILD files with Buildifier
bazelisk run //tools:buildifier.fix

# Refresh blood/private/versions.json for a new Blood release
python3 tools/update_versions.py --version 0.0.23 --with-source-sha256
```
