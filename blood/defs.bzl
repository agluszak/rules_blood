"""Public rules and symbolic macros for building and testing Blood code with Bazel 9+."""

load("//blood/private:blood_bench.bzl", _blood_bench = "blood_bench")
load("//blood/private:blood_binary.bzl", _blood_binary = "blood_binary")
load("//blood/private:blood_library.bzl", _blood_library = "blood_library")
load("//blood/private:blood_lint_test.bzl", _blood_lint_test = "blood_lint_test")
load("//blood/private:blood_package.bzl", _blood_package = "blood_package")
load("//blood/private:blood_shared_library.bzl", _blood_shared_library = "blood_shared_library")
load("//blood/private:blood_static_library.bzl", _blood_static_library = "blood_static_library")
load("//blood/private:blood_test.bzl", _blood_test = "blood_test")

blood_bench = _blood_bench
blood_binary = _blood_binary
blood_library = _blood_library
blood_lint_test = _blood_lint_test
blood_package = _blood_package
blood_shared_library = _blood_shared_library
blood_static_library = _blood_static_library
blood_test = _blood_test
