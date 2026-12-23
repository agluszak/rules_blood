"""Public toolchain rules for rules_blood."""

load("//blood/private:blood_target_toolchain.bzl", _blood_target_toolchain = "blood_target_toolchain")
load(
    "//blood/private:blood_toolchain.bzl",
    _blood_path_toolchain = "blood_path_toolchain",
    _blood_toolchain = "blood_toolchain",
)

blood_toolchain = _blood_toolchain
blood_path_toolchain = _blood_path_toolchain
blood_target_toolchain = _blood_target_toolchain
