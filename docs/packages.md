<!-- Generated with Stardoc: http://skydoc.bazel.build -->

Bzlmod module extension for importing Blood first-party packages and `package.lock` dependencies.

<a id="blood_packages"></a>

## blood_packages

<pre>
blood_packages = use_extension("@rules_blood//blood:packages.bzl", "blood_packages")
blood_packages.official(<a href="#blood_packages.official-name">name</a>, <a href="#blood_packages.official-packages">packages</a>, <a href="#blood_packages.official-repo">repo</a>, <a href="#blood_packages.official-sha256">sha256</a>, <a href="#blood_packages.official-version">version</a>)
blood_packages.from_lock(<a href="#blood_packages.from_lock-name">name</a>, <a href="#blood_packages.from_lock-lock">lock</a>, <a href="#blood_packages.from_lock-sha256s">sha256s</a>, <a href="#blood_packages.from_lock-verify_hashes">verify_hashes</a>)
</pre>

Imports official first-party Blood packages (`pkg/*`) and external packages
from `package.lock` as Bazel `blood_library` targets.

Example:

```starlark
blood_packages = use_extension("@rules_blood//blood:packages.bzl", "blood_packages")
blood_packages.official(
    name = "blood_packages",
    version = "0.0.22",
    packages = ["csv", "toml"],
)
use_repo(blood_packages, "blood_packages")
```


**TAG CLASSES**

<a id="blood_packages.official"></a>

### official

Expose official first-party Blood packages (`pkg/*`) from a Blood release archive.

**Attributes**

| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_packages.official-name"></a>name |  Name of the generated repository exposing `@<name>//:<pkg>` targets.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | optional |  `"blood_packages"`  |
| <a id="blood_packages.official-packages"></a>packages |  Optional subset of official package names to expose (with transitive deps). Empty exposes all packages under `pkg/`.   | List of strings | optional |  `[]`  |
| <a id="blood_packages.official-repo"></a>repo |  GitHub `owner/repo` slug hosting the Blood release tags.   | String | optional |  `"anomalyco/blood"`  |
| <a id="blood_packages.official-sha256"></a>sha256 |  Optional SHA-256 checksum for the Blood source archive (defaults to built-in digest when known).   | String | optional |  `""`  |
| <a id="blood_packages.official-version"></a>version |  Blood release version (e.g. `0.0.22`, without leading `v`).   | String | required |  |

<a id="blood_packages.from_lock"></a>

### from_lock

Parse a Blood `package.lock` file and expose its locked packages as `blood_library` targets.

**Attributes**

| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_packages.from_lock-name"></a>name |  Name of the hub repository exposing `@<name>//:<pkg>` aliases.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |
| <a id="blood_packages.from_lock-lock"></a>lock |  Label of the `package.lock` file.   | <a href="https://bazel.build/concepts/labels">Label</a> | required |  |
| <a id="blood_packages.from_lock-sha256s"></a>sha256s |  Optional map of `<url>@<rev>` (or `<rev>`) to expected archive SHA-256 digest.   | <a href="https://bazel.build/rules/lib/core/dict">Dictionary: String -> String</a> | optional |  `{}`  |
| <a id="blood_packages.from_lock-verify_hashes"></a>verify_hashes |  Verify `blake3:` package tree hashes recorded in `package.lock` after fetching.   | Boolean | optional |  `True`  |


