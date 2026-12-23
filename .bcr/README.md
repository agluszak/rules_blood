# Bazel Central Registry

This directory contains templates used by
[publish-to-bcr](https://github.com/bazel-contrib/publish-to-bcr) to submit new
releases of `rules_blood` to the
[Bazel Central Registry](https://registry.bazel.build).

The `bcr_test_module` in `presubmit.yml` exercises `e2e/smoke/` as an external
Bzlmod consumer module on Bazel 9+.
