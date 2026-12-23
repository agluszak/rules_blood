"""Bzlmod module extension for importing Blood first-party packages and `package.lock` dependencies."""

load("//blood/private/bzlmod:blood_packages.bzl", _blood_packages = "blood_packages")

blood_packages = _blood_packages
