"""Unit tests for Blood package name validation and manifest rendering."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")

# buildifier: disable=bzl-visibility
load("//blood/private/common:escape_label.bzl", "package_dir_name", "validate_package_name")

# buildifier: disable=bzl-visibility
load(
    "//blood/private/common:manifest.bzl",
    "UNCONSTRAINED_CAPS",
    "parse_dep_caps",
    "render_package_manifest",
    "render_workspace_manifest",
    "validate_caps",
)

def _package_name_validation_test_impl(ctx):
    env = unittest.begin(ctx)

    asserts.equals(env, None, validate_package_name("app"))
    asserts.equals(env, None, validate_package_name("ui.app"))
    asserts.equals(env, None, validate_package_name("my_lib-2.sub_pkg"))
    asserts.true(env, validate_package_name("") != None)
    asserts.true(env, validate_package_name("123bad") != None)
    asserts.true(env, validate_package_name("a..b") != None)
    asserts.true(env, validate_package_name("bad/name") != None)
    asserts.equals(env, "ui__my_app", package_dir_name("ui.my-app"))

    return unittest.end(env)

package_name_validation_test = unittest.make(_package_name_validation_test_impl)

def _caps_validation_test_impl(ctx):
    env = unittest.begin(ctx)

    err, caps = validate_caps(UNCONSTRAINED_CAPS)
    asserts.equals(env, None, err)
    asserts.equals(env, None, caps)

    err, caps = validate_caps([])
    asserts.equals(env, None, err)
    asserts.equals(env, [], caps)

    err, caps = validate_caps(["Fs", ".Stdio", "Fs"])
    asserts.equals(env, None, err)
    asserts.equals(env, ["Fs", "Stdio"], caps)

    err, _ = validate_caps(["NotACap"])
    asserts.true(env, err != None)

    err, parsed = parse_dep_caps("Fs, Net, Clock")
    asserts.equals(env, None, err)
    asserts.equals(env, ["Fs", "Net", "Clock"], parsed)

    return unittest.end(env)

caps_validation_test = unittest.make(_caps_validation_test_impl)

def _manifest_rendering_test_impl(ctx):
    env = unittest.begin(ctx)

    ws = render_workspace_manifest(["pkgs/math", "pkgs/app"])
    asserts.true(env, 'members: ["pkgs/math", "pkgs/app"]' in ws)

    pure_pkg = render_package_manifest(name = "pure", caps = [])
    asserts.true(env, 'name: "pure"' in pure_pkg)
    asserts.true(env, "caps: []" in pure_pkg)

    full_pkg = render_package_manifest(
        name = "app",
        entry = "app.main",
        src_root = "src",
        caps = ["Fs", "Stdio"],
        deps = [
            struct(name = "clib", caps = ["Fs"], allow_ffi = True, allow_callbacks = []),
        ],
        ffi_symbols = ["stats_*"],
        c_sources = ["stats.c"],
        libs = ["m"],
    )
    asserts.true(env, 'entry: "app.main"' in full_pkg)
    asserts.true(env, 'src: "src"' in full_pkg)
    asserts.true(env, "caps: [.Fs, .Stdio]" in full_pkg)
    asserts.true(env, 'symbols: ["stats_*"]' in full_pkg)
    asserts.true(env, 'c_sources: ["stats.c"]' in full_pkg)
    asserts.true(env, 'libs: ["m"]' in full_pkg)
    asserts.true(env, 'Dep { name: "clib", caps: [.Fs], allow_ffi: true }' in full_pkg)

    libc_pkg = render_package_manifest(name = "raw", allow_libc = True)
    asserts.true(env, "ffi: Ffi {}" in libc_pkg)

    return unittest.end(env)

manifest_rendering_test = unittest.make(_manifest_rendering_test_impl)

def manifest_test_suite(name):
    package_name_validation_test(name = "package_name_validation_test", size = "small")
    caps_validation_test(name = "caps_validation_test", size = "small")
    manifest_rendering_test(name = "manifest_rendering_test", size = "small")
    native.test_suite(
        name = name,
        tests = [
            ":package_name_validation_test",
            ":caps_validation_test",
            ":manifest_rendering_test",
        ],
    )
