"""Unit tests for the parts of rules_blood that differ on Windows hosts."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")

# buildifier: disable=bzl-visibility
load("//blood/private/common:cc_helper.bzl", "cc_helper")

# buildifier: disable=bzl-visibility
load("//blood/private/common:escape_label.bzl", "execroot_to_runfiles_path")

# buildifier: disable=bzl-visibility
load("//blood/private/common:windows_action.bzl", "batch_quote", "compile_script", "version_script")

def _paths_test_impl(ctx):
    env = unittest.begin(ctx)

    for path in ("", "/usr/bin/clang", "C:/LLVM/bin/clang.exe", "C:\\LLVM\\bin\\clang.exe", "\\\\srv\\clang.exe"):
        asserts.equals(env, path, execroot_to_runfiles_path("_main", path))
    asserts.equals(env, "llvm+/bin/clang", execroot_to_runfiles_path("_main", "external/llvm+/bin/clang"))
    asserts.equals(env, "_main/tools/clang", execroot_to_runfiles_path("_main", "tools/clang"))

    return unittest.end(env)

paths_test = unittest.make(_paths_test_impl)

def _clang_path_test_impl(ctx):
    env = unittest.begin(ctx)

    asserts.equals(env, "C:/LLVM/bin/clang.exe", cc_helper.gnu_clang_path("C:\\LLVM\\bin\\clang-cl.exe"))
    asserts.equals(env, "external/llvm+/bin/clang", cc_helper.gnu_clang_path("external/llvm+/bin/clang-cl"))
    asserts.equals(env, "/usr/bin/clang-22", cc_helper.gnu_clang_path("/usr/bin/clang-22"))

    return unittest.end(env)

clang_path_test = unittest.make(_clang_path_test_impl)

def _batch_script_test_impl(ctx):
    env = unittest.begin(ctx)

    asserts.equals(env, '"--pgo=use"', batch_quote("--pgo=use"))
    asserts.equals(env, '"100%%"', batch_quote("100%"))
    asserts.equals(env, '"C:\\dir\\\\"', batch_quote("C:\\dir\\"))

    lines = compile_script(
        blood = "external/sdk/bin/blood.exe",
        std_store = "external/sdk/std-store",
        copies = [("a/b.blood", "pkgs/p/b.blood"), ("w.blood", "workspace.blood")],
        blood_args = ["build", "p.main"],
        out = "bazel-out/bin/tool.exe",
        cc = "C:/LLVM/bin/clang.exe",
    )
    asserts.true(env, 'mkdir "%WORK%\\ws\\pkgs\\p" 2>nul' in lines)
    asserts.true(env, 'copy /Y "%EXECROOT%\\a\\b.blood" "%WORK%\\ws\\pkgs\\p\\b.blood" >nul || goto failed' in lines)
    asserts.true(env, 'set "BLOOD_CC=C:\\LLVM\\bin\\clang.exe"' in lines)
    asserts.true(env, 'set "PATH=C:\\LLVM\\bin;%PATH%"' in lines)
    asserts.true(
        env,
        '"%EXECROOT%\\external\\sdk\\bin\\blood.exe" --db "%WORK%\\db" "build" "p.main" ' +
        '-o "%EXECROOT%\\bazel-out\\bin\\tool.exe" >"%WORK%\\blood.log" 2>&1' in lines,
    )

    lines = version_script(blood = "sdk/blood.exe", version = "0.0.22", out = "out/v")
    asserts.true(env, '"sdk\\blood.exe" --version >"out\\v"' in lines)
    asserts.true(env, 'if "%LINE:~0,13%"=="blood 0.0.22 " exit /b 0' in lines)

    return unittest.end(env)

batch_script_test = unittest.make(_batch_script_test_impl)

def windows_test_suite(name):
    """Register the Windows unit tests.

    Args:
        name: Name of the test suite.
    """
    unittest.suite(name, paths_test, clang_path_test, batch_script_test)
