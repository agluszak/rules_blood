"""Bazel analysis tests verifying Blood rule providers, actions, CcInfo, toolchains, and error checks."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("@rules_cc//cc/common:cc_info.bzl", "CcInfo")
load(
    "//blood:defs.bzl",
    "blood_bench",
    "blood_binary",
    "blood_library",
    "blood_shared_library",
    "blood_static_library",
    "blood_test",
)
load("//blood:providers.bzl", "BloodPackageInfo", "BloodToolchainInfo")
load("//blood:toolchain.bzl", "blood_path_toolchain")

def _library_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.true(env, BloodPackageInfo in target)
    pkg = target[BloodPackageInfo]
    asserts.equals(env, "sample_lib", pkg.name)
    asserts.equals(env, (), pkg.caps)

    mnemonics = [a.mnemonic for a in analysistest.target_actions(env)]
    asserts.true(env, "BloodCheck" in mnemonics, "expected BloodCheck action")
    asserts.true(env, "BloodLint" in mnemonics, "expected BloodLint action")

    og = target[OutputGroupInfo]
    asserts.true(env, hasattr(og, "_validation"))
    asserts.true(env, hasattr(og, "blood_check"))
    asserts.true(env, hasattr(og, "blood_lint"))

    return analysistest.end(env)

library_analysis_test = analysistest.make(_library_analysis_test_impl)

def _binary_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.true(env, RunEnvironmentInfo in target)
    asserts.equals(env, {"MY_VAR": "hello"}, target[RunEnvironmentInfo].environment)

    actions = analysistest.target_actions(env)
    bin_actions = [a for a in actions if a.mnemonic == "BloodBinary"]
    asserts.equals(env, 1, len(bin_actions))
    argv = bin_actions[0].argv
    asserts.true(env, "--emit" in argv and "exe" in argv)
    asserts.true(env, "--release" in argv)
    asserts.true(env, "--opt" in argv and "s" in argv)
    asserts.true(env, "--symbols" in argv)
    asserts.true(env, "--target" in argv)

    og = target[OutputGroupInfo]
    asserts.true(env, hasattr(og, "blood_ir"))

    return analysistest.end(env)

binary_analysis_test = analysistest.make(_binary_analysis_test_impl)

def _export_rt_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    bin_actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "BloodBinary"]
    asserts.equals(env, 1, len(bin_actions))
    argv = bin_actions[0].argv
    asserts.true(env, "--export-rt" in argv, "expected --export-rt flag")
    asserts.false(env, "--emit" in argv, "--export-rt must not combine with --emit")
    return analysistest.end(env)

export_rt_analysis_test = analysistest.make(_export_rt_analysis_test_impl)

def _pgo_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    bin_actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "BloodBinary"]
    asserts.equals(env, 1, len(bin_actions))
    argv = bin_actions[0].argv
    asserts.true(env, "--pgo=generate" in argv, "expected --pgo=generate flag")
    return analysistest.end(env)

pgo_analysis_test = analysistest.make(_pgo_analysis_test_impl)

def _static_library_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.true(env, CcInfo in target, "blood_static_library must provide CcInfo")
    cc = target[CcInfo]
    hdr_basenames = [h.basename for h in cc.compilation_context.headers.to_list()]
    asserts.true(env, "sample_static.h" in hdr_basenames)

    lib_actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "BloodStaticLibrary"]
    asserts.equals(env, 1, len(lib_actions))
    argv = lib_actions[0].argv
    asserts.true(env, "staticlib" in argv)
    asserts.true(env, "--header-out" in argv)
    asserts.true(env, "--rt-prefix" in argv and "custom_rt_" in argv)

    return analysistest.end(env)

static_library_analysis_test = analysistest.make(_static_library_analysis_test_impl)

def _shared_library_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.true(env, CcInfo in target, "blood_shared_library(cdylib) must provide CcInfo")
    cc = target[CcInfo]
    hdr_basenames = [h.basename for h in cc.compilation_context.headers.to_list()]
    asserts.true(env, "sample_shared.h" in hdr_basenames)

    lib_actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "BloodSharedLibrary"]
    asserts.equals(env, 1, len(lib_actions))
    asserts.true(env, "cdylib" in lib_actions[0].argv)

    return analysistest.end(env)

shared_library_analysis_test = analysistest.make(_shared_library_analysis_test_impl)

def _dylib_state_abi_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.false(env, CcInfo in target, "blood_shared_library(dylib) must not provide CcInfo")
    og = target[OutputGroupInfo]
    asserts.true(env, hasattr(og, "state_abi"), "expected state_abi output group")
    state_files = og.state_abi.to_list()
    asserts.equals(env, 1, len(state_files))
    asserts.true(env, state_files[0].basename.endswith(".state-abi.json"))

    lib_actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "BloodSharedLibrary"]
    asserts.equals(env, 1, len(lib_actions))
    argv = lib_actions[0].argv
    asserts.true(env, "dylib" in argv)
    asserts.true(env, "--state-type" in argv and "sample_dylib.State" in argv)

    return analysistest.end(env)

dylib_state_abi_analysis_test = analysistest.make(_dylib_state_abi_analysis_test_impl)

def _test_rule_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    mnemonics = [a.mnemonic for a in analysistest.target_actions(env)]
    asserts.true(env, "BloodCheck" in mnemonics)
    asserts.true(env, hasattr(target[OutputGroupInfo], "_validation"))
    asserts.true(env, target[DefaultInfo].files_to_run.executable != None)

    return analysistest.end(env)

test_rule_analysis_test = analysistest.make(_test_rule_analysis_test_impl)

def _bench_rule_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    mnemonics = [a.mnemonic for a in analysistest.target_actions(env)]
    asserts.true(env, "BloodCheck" in mnemonics)
    asserts.true(env, "LauncherFinalize" in mnemonics, "expected hermetic_launcher stub action")
    asserts.true(env, hasattr(target[OutputGroupInfo], "_validation"))
    asserts.true(env, target[DefaultInfo].files_to_run.executable != None)

    return analysistest.end(env)

bench_rule_analysis_test = analysistest.make(_bench_rule_analysis_test_impl)

def _path_toolchain_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.true(env, BloodToolchainInfo in target)
    info = target[BloodToolchainInfo]
    asserts.true(env, info.is_path_toolchain)
    asserts.equals(env, "/opt/blood/bin/blood", info.blood_exe_path)
    asserts.equals(env, "/opt/blood/std-store", info.std_store_dir)
    asserts.equals(env, "0.0.20", info.version)
    asserts.equals(env, "/usr/bin/clang", info.cc)

    tv = target[platform_common.TemplateVariableInfo].variables
    asserts.equals(env, "/opt/blood/bin/blood", tv["BLOOD_BIN"])
    asserts.equals(env, "/opt/blood/std-store", tv["BLOOD_STD_STORE"])
    asserts.equals(env, "0.0.20", tv["BLOOD_VERSION"])

    mnemonics = [a.mnemonic for a in analysistest.target_actions(env)]
    asserts.true(env, "BloodVersionValidation" in mnemonics)
    return analysistest.end(env)

path_toolchain_analysis_test = analysistest.make(_path_toolchain_analysis_test_impl)

def _worker_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    bin_actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "BloodBinary"]
    asserts.equals(env, 1, len(bin_actions))
    argv = bin_actions[0].argv
    asserts.true(env, argv[0].endswith("blood_worker"), "expected blood_worker executable")
    asserts.true(env, "--worker-key" in argv, "expected --worker-key flag in worker mode")
    return analysistest.end(env)

worker_analysis_test = analysistest.make(
    _worker_analysis_test_impl,
    config_settings = {
        str(Label("//blood/settings:use_worker")): True,
    },
)

blood_runner_action_analysis_test = analysistest.make(
    _worker_analysis_test_impl,
    config_settings = {
        str(Label("//blood/settings:runner")): "blood",
    },
)

def _wasm_target_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.false(env, CcInfo in target, "WASM cdylib must not emit CcInfo")
    files = target[DefaultInfo].files.to_list()
    asserts.equals(env, 1, len(files))
    asserts.true(env, files[0].basename.endswith(".wasm"), "expected .wasm output")

    lib_actions = [a for a in analysistest.target_actions(env) if a.mnemonic == "BloodSharedLibrary"]
    asserts.equals(env, 1, len(lib_actions))
    argv = lib_actions[0].argv
    asserts.true(env, "--target" in argv and "wasm32-unknown-unknown" in argv)
    return analysistest.end(env)

wasm_target_analysis_test = analysistest.make(
    _wasm_target_analysis_test_impl,
    config_settings = {
        "//command_line_option:platforms": str(Label("//blood/platforms:wasm32_unknown")),
    },
)

def _multi_version_analysis_test_impl(ctx):
    env = analysistest.begin(ctx)
    target = analysistest.target_under_test(env)

    asserts.true(env, BloodToolchainInfo in target)
    asserts.equals(env, "0.0.19", target[BloodToolchainInfo].version)
    return analysistest.end(env)

multi_version_analysis_test = analysistest.make(
    _multi_version_analysis_test_impl,
    config_settings = {
        str(Label("@blood_toolchains//:version")): "0.0.19",
    },
)

def _expect_failure_test_impl(ctx):
    env = analysistest.begin(ctx)
    asserts.expect_failure(env, ctx.attr.expected_error)
    return analysistest.end(env)

expect_failure_test = analysistest.make(
    _expect_failure_test_impl,
    expect_failure = True,
    attrs = {
        "expected_error": attr.string(mandatory = True),
    },
)

wasm_expect_failure_test = analysistest.make(
    _expect_failure_test_impl,
    expect_failure = True,
    attrs = {
        "expected_error": attr.string(mandatory = True),
    },
    config_settings = {
        "//command_line_option:platforms": str(Label("//blood/platforms:wasm32_unknown")),
    },
)

def analysis_test_suite(name):
    """Register the Bazel analysis test suite for Blood rules and toolchains.

    Args:
        name: Suite target name.
    """
    blood_library(
        name = "sample_lib",
        srcs = ["//tests/simple_binary:main.blood"],
        caps = [],
        tags = ["manual"],
    )

    blood_binary(
        name = "sample_bin",
        srcs = ["//tests/simple_binary:main.blood"],
        env = {"MY_VAR": "hello"},
        mode = "release",
        opt = "s",
        symbols = "on",
        tags = ["manual"],
    )

    blood_binary(
        name = "sample_export_rt_bin",
        srcs = ["//tests/simple_binary:main.blood"],
        export_rt = True,
        tags = ["manual"],
    )

    blood_binary(
        name = "sample_pgo_bin",
        srcs = ["//tests/simple_binary:main.blood"],
        mode = "release",
        pgo = "generate",
        tags = ["manual"],
    )

    blood_binary(
        name = "bad_pgo_bin",
        srcs = ["//tests/simple_binary:main.blood"],
        pgo = "invalid_mode",
        tags = ["manual"],
    )

    blood_static_library(
        name = "sample_static",
        srcs = ["//tests/c_ffi:capi.blood"],
        ffi_symbols = ["blood_add"],
        rt_prefix = "custom_rt_",
        tags = ["manual"],
    )

    blood_shared_library(
        name = "sample_shared",
        srcs = ["//tests/c_ffi:capi.blood"],
        ffi_symbols = ["blood_add"],
        tags = ["manual"],
    )

    blood_shared_library(
        name = "sample_dylib",
        srcs = ["//tests/c_ffi:capi.blood"],
        emit = "dylib",
        ffi_symbols = ["blood_add"],
        state_type = "sample_dylib.State",
        tags = ["manual"],
    )

    blood_test(
        name = "sample_test",
        lib = ":sample_lib",
        tags = ["manual"],
    )

    blood_bench(
        name = "sample_bench",
        lib = ":sample_lib",
        samples = 2,
        tags = ["manual"],
    )

    blood_library(
        name = "bad_pkg_name",
        srcs = ["//tests/simple_binary:main.blood"],
        package_name = "123invalid",
        tags = ["manual"],
    )

    blood_library(
        name = "bad_cap_name",
        srcs = ["//tests/simple_binary:main.blood"],
        caps = ["InvalidCap"],
        tags = ["manual"],
    )

    blood_binary(
        name = "bad_lto_in_dev",
        srcs = ["//tests/simple_binary:main.blood"],
        lto = "thin",
        mode = "dev",
        tags = ["manual"],
    )

    blood_library(
        name = "dup_pkg_a",
        srcs = ["//tests/simple_binary:main.blood"],
        package_name = "dup_pkg",
        tags = ["manual"],
    )

    blood_library(
        name = "dup_pkg_b",
        srcs = ["//tests/simple_binary:main.blood"],
        package_name = "dup_pkg",
        tags = ["manual"],
    )

    blood_binary(
        name = "dup_pkg_consumer",
        srcs = ["//tests/simple_binary:main.blood"],
        tags = ["manual"],
        deps = [
            ":dup_pkg_a",
            ":dup_pkg_b",
        ],
    )

    blood_path_toolchain(
        name = "sample_path_toolchain",
        blood_exe_path = "/opt/blood/bin/blood",
        cc = "/usr/bin/clang",
        std_store_path = "/opt/blood/std-store",
        tags = ["manual"],
        version = "0.0.20",
    )

    blood_path_toolchain(
        name = "bad_path_toolchain",
        blood_exe_path = "relative/blood",
        std_store_path = "/opt/blood/std-store",
        tags = ["manual"],
        version = "0.0.20",
    )

    library_analysis_test(
        name = "library_analysis_test",
        size = "small",
        target_under_test = ":sample_lib",
    )
    binary_analysis_test(
        name = "binary_analysis_test",
        size = "small",
        target_under_test = ":sample_bin",
    )
    export_rt_analysis_test(
        name = "export_rt_analysis_test",
        size = "small",
        target_under_test = ":sample_export_rt_bin",
    )
    pgo_analysis_test(
        name = "pgo_analysis_test",
        size = "small",
        target_under_test = ":sample_pgo_bin",
    )
    static_library_analysis_test(
        name = "static_library_analysis_test",
        size = "small",
        target_under_test = ":sample_static",
    )
    shared_library_analysis_test(
        name = "shared_library_analysis_test",
        size = "small",
        target_under_test = ":sample_shared",
    )
    dylib_state_abi_analysis_test(
        name = "dylib_state_abi_analysis_test",
        size = "small",
        target_under_test = ":sample_dylib",
    )
    test_rule_analysis_test(
        name = "test_rule_analysis_test",
        size = "small",
        target_under_test = ":sample_test",
    )
    bench_rule_analysis_test(
        name = "bench_rule_analysis_test",
        size = "small",
        target_under_test = ":sample_bench",
    )
    path_toolchain_analysis_test(
        name = "path_toolchain_analysis_test",
        size = "small",
        target_under_test = ":sample_path_toolchain",
    )
    worker_analysis_test(
        name = "worker_analysis_test",
        size = "small",
        target_under_test = ":sample_bin",
    )
    blood_runner_action_analysis_test(
        name = "blood_runner_action_analysis_test",
        size = "small",
        target_under_test = ":sample_bin",
    )
    wasm_target_analysis_test(
        name = "wasm_target_analysis_test",
        size = "small",
        target_under_test = ":sample_shared",
    )
    multi_version_analysis_test(
        name = "multi_version_analysis_test",
        size = "small",
        target_under_test = "//blood:resolved_toolchain",
    )
    expect_failure_test(
        name = "bad_pkg_name_test",
        size = "small",
        expected_error = "must start with an ASCII letter or '_'",
        target_under_test = ":bad_pkg_name",
    )
    expect_failure_test(
        name = "bad_cap_name_test",
        size = "small",
        expected_error = "unknown Blood capability 'InvalidCap'",
        target_under_test = ":bad_cap_name",
    )
    expect_failure_test(
        name = "bad_lto_in_dev_test",
        size = "small",
        expected_error = "requires release mode",
        target_under_test = ":bad_lto_in_dev",
    )
    expect_failure_test(
        name = "bad_pgo_test",
        size = "small",
        expected_error = "Invalid Blood PGO setting",
        target_under_test = ":bad_pgo_bin",
    )
    expect_failure_test(
        name = "duplicate_pkg_name_test",
        size = "small",
        expected_error = "Duplicate Blood package name 'dup_pkg'",
        target_under_test = ":dup_pkg_consumer",
    )
    expect_failure_test(
        name = "bad_path_toolchain_test",
        size = "small",
        expected_error = "blood_exe_path must be an absolute path",
        target_under_test = ":bad_path_toolchain",
    )
    wasm_expect_failure_test(
        name = "wasm_staticlib_failure_test",
        size = "small",
        expected_error = "does not support `--emit staticlib`",
        target_under_test = ":sample_static",
    )
    wasm_expect_failure_test(
        name = "wasm_dylib_failure_test",
        size = "small",
        expected_error = "does not support `--emit dylib`",
        target_under_test = ":sample_dylib",
    )

    native.test_suite(
        name = name,
        tests = [
            ":library_analysis_test",
            ":binary_analysis_test",
            ":export_rt_analysis_test",
            ":pgo_analysis_test",
            ":static_library_analysis_test",
            ":shared_library_analysis_test",
            ":dylib_state_abi_analysis_test",
            ":test_rule_analysis_test",
            ":bench_rule_analysis_test",
            ":path_toolchain_analysis_test",
            ":worker_analysis_test",
            ":blood_runner_action_analysis_test",
            ":wasm_target_analysis_test",
            ":multi_version_analysis_test",
            ":bad_pkg_name_test",
            ":bad_cap_name_test",
            ":bad_lto_in_dev_test",
            ":bad_pgo_test",
            ":duplicate_pkg_name_test",
            ":bad_path_toolchain_test",
            ":wasm_staticlib_failure_test",
            ":wasm_dylib_failure_test",
        ],
    )
