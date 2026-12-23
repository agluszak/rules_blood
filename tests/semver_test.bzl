"""Unit tests for //blood/private/common:semver.bzl."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")

# buildifier: disable=bzl-visibility
load("//blood/private/common:semver.bzl", "semver")

def _semver_valid_test_impl(ctx):
    env = unittest.begin(ctx)

    asserts.true(env, semver.is_valid("0.0.20"))
    asserts.true(env, semver.is_valid("1.2.3"))
    asserts.true(env, semver.is_valid("1.2.3-rc.1"))
    asserts.true(env, semver.is_valid("1.2.3+build.42"))

    asserts.false(env, semver.is_valid(""))
    asserts.false(env, semver.is_valid("v0.0.20"))
    asserts.false(env, semver.is_valid("0.20"))
    asserts.false(env, semver.is_valid("01.2.3"))
    asserts.false(env, semver.is_valid("1.2.3-"))
    asserts.false(env, semver.is_valid("1.2.x"))

    return unittest.end(env)

semver_valid_test = unittest.make(_semver_valid_test_impl)

def _semver_sorted_test_impl(ctx):
    env = unittest.begin(ctx)

    versions = ["0.0.19", "0.1.0", "0.0.20", "0.1.0-alpha.1", "0.0.2"]
    asserts.equals(
        env,
        ["0.0.2", "0.0.19", "0.0.20", "0.1.0-alpha.1", "0.1.0"],
        semver.sorted(versions),
    )
    asserts.equals(
        env,
        ["0.1.0", "0.1.0-alpha.1", "0.0.20", "0.0.19", "0.0.2"],
        semver.sorted(versions, reverse = True),
    )

    return unittest.end(env)

semver_sorted_test = unittest.make(_semver_sorted_test_impl)

def semver_test_suite(name):
    semver_valid_test(name = "semver_valid_test", size = "small")
    semver_sorted_test(name = "semver_sorted_test", size = "small")
    native.test_suite(
        name = name,
        tests = [
            ":semver_valid_test",
            ":semver_sorted_test",
        ],
    )
