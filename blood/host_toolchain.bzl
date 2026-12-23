"""Public repository rule exposing the host Blood SDK to repository rules and module extensions."""

load("//blood/private/repo:blood_host_toolchain.bzl", _blood_host_toolchain = "blood_host_toolchain")

blood_host_toolchain = _blood_host_toolchain
