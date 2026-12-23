<!-- Generated with Stardoc: http://skydoc.bazel.build -->

Public repository rule exposing the host Blood SDK to repository rules and module extensions.

<a id="blood_host_toolchain"></a>

## blood_host_toolchain

<pre>
load("@rules_blood//blood:host_toolchain.bzl", "blood_host_toolchain")

blood_host_toolchain(<a href="#blood_host_toolchain-name">name</a>)
</pre>

Exposes a registered Blood SDK matching the Bazel host platform for use inside
repository rules and module extensions.

Selects the default registered Blood version unless `RULES_BLOOD_HOST_SDK` overrides it.
Generates `@blood_host_toolchain//:toolchain.bzl` exporting `blood_path(ctx)`
and `std_store_path(ctx)`.

**ATTRIBUTES**


| Name  | Description | Type | Mandatory | Default |
| :------------- | :------------- | :------------- | :------------- | :------------- |
| <a id="blood_host_toolchain-name"></a>name |  A unique name for this repository.   | <a href="https://bazel.build/concepts/labels#target-names">Name</a> | required |  |

**ENVIRONMENT VARIABLES**

This repository rule depends on the following environment variables:

* `RULES_BLOOD_HOST_SDK`


