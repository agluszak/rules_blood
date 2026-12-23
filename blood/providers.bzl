"""Public providers exported by rules_blood."""

load("//blood/private/providers:blood_package_info.bzl", _BloodPackageInfo = "BloodPackageInfo")
load("//blood/private/providers:blood_settings_info.bzl", _BloodSettingsInfo = "BloodSettingsInfo")
load("//blood/private/providers:blood_target_info.bzl", _BloodTargetInfo = "BloodTargetInfo")
load("//blood/private/providers:blood_toolchain_info.bzl", _BloodToolchainInfo = "BloodToolchainInfo")

BloodPackageInfo = _BloodPackageInfo
BloodSettingsInfo = _BloodSettingsInfo
BloodTargetInfo = _BloodTargetInfo
BloodToolchainInfo = _BloodToolchainInfo
