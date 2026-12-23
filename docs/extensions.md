<!-- Generated with Stardoc: http://skydoc.bazel.build -->

Bzlmod module extensions for rules_blood.

<a id="blood"></a>

## blood

<pre>
blood = use_extension("@rules_blood//blood:extensions.bzl", "blood")
blood.toolchain(<a href="#blood.toolchain-name">name</a>, <a href="#blood.toolchain-default">default</a>, <a href="#blood.toolchain-extra_exec_compatible_with">extra_exec_compatible_with</a>, <a href="#blood.toolchain-extra_target_compatible_with">extra_target_compatible_with</a>,
                <a href="#blood.toolchain-extra_target_settings">extra_target_settings</a>, <a href="#blood.toolchain-version">version</a>)
blood.index(<a href="#blood.index-file">file</a>)
blood.mirrors(<a href="#blood.mirrors-urls">urls</a>)
blood.repo(<a href="#blood.repo-slug">slug</a>)
blood.extra_exec_compatible_with(<a href="#blood.extra_exec_compatible_with-constraints">constraints</a>)
blood.extra_target_compatible_with(<a href="#blood.extra_target_compatible_with-constraints">constraints</a>)
blood.extra_target_settings(<a href="#blood.extra_target_settings-settings">settings</a>)
</pre>

Installs and registers Blood compiler toolchains for Bzlmod workspaces.

Known Blood releases (listed in `versions.json` or custom `blood.index` files)
are resolved offline with zero network calls during extension evaluation.
Unlisted release versions `X.Y.Z` are resolved automatically from the upstream
release's `SHA256SUMS.txt` and cached in Bazel's `MODULE.bazel.lock` via the
Facts API.

Select among multiple registered versions at build time with:
`--@blood_toolchains//:version=X.Y.Z`.


**TAG CLASSES**

<a id="blood.toolchain"></a>

### toolchain

Request a Blood compiler version for toolchain registration.

**Attributes**

| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood.toolchain-name"></a>name |  Optional suffix for generated toolchain targets to disambiguate variants.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | optional |  `""`  |
| <a id="blood.toolchain-default"></a>default |  Make this version the default Blood toolchain. May only be set once, and only in the root module.   | Boolean | optional |  `False`  |
| <a id="blood.toolchain-extra_exec_compatible_with"></a>extra_exec_compatible_with |  Additional execution platform constraints for this toolchain.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood.toolchain-extra_target_compatible_with"></a>extra_target_compatible_with |  Additional target platform constraints for this toolchain.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood.toolchain-extra_target_settings"></a>extra_target_settings |  Additional target settings for this toolchain.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |
| <a id="blood.toolchain-version"></a>version |  Blood compiler version (e.g. `0.0.20`, without a leading `v`).   | String | required |  |

<a id="blood.index"></a>

### index

Extend or override known Blood release checksums from a JSON index file.

**Attributes**

| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood.index-file"></a>file |  JSON version index mapping `version -> platform -> {url, sha256}`.   | <a href="https://bazel.build/concepts/labels">Label</a> | required |  |

<a id="blood.mirrors"></a>

### mirrors

Configure mirror base URLs for Blood release archives.

**Attributes**

| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood.mirrors-urls"></a>urls |  Mirror base URLs prepended before upstream GitHub release URLs.   | List of strings | required |  |

<a id="blood.repo"></a>

### repo

Override the GitHub repository used when fetching `SHA256SUMS.txt` for unlisted versions (root module only).

**Attributes**

| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood.repo-slug"></a>slug |  GitHub `owner/repo` slug for resolving unlisted versions via `SHA256SUMS.txt`.   | String | required |  |

<a id="blood.extra_exec_compatible_with"></a>

### extra_exec_compatible_with

Add execution platform constraints to all generated Blood toolchains (root module only).

**Attributes**

| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood.extra_exec_compatible_with-constraints"></a>constraints |  Execution constraints applied to all generated Blood toolchains.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |

<a id="blood.extra_target_compatible_with"></a>

### extra_target_compatible_with

Add target platform constraints to all generated Blood toolchains (root module only).

**Attributes**

| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood.extra_target_compatible_with-constraints"></a>constraints |  Target constraints applied to all generated Blood toolchains.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |

<a id="blood.extra_target_settings"></a>

### extra_target_settings

Add target settings to all generated Blood toolchains (root module only).

**Attributes**

| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood.extra_target_settings-settings"></a>settings |  Target settings applied to all generated Blood toolchains.   | <a href="https://bazel.build/concepts/labels">List of labels</a> | optional |  `[]`  |


