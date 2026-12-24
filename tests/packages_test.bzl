"""Unit tests for Blood data parser (`package.blood`, `package.lock`) and `blood_packages` helpers."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")

# buildifier: disable=bzl-visibility
load("//blood/private/bzlmod:blood_packages.bzl", "github_archive_spec")

# buildifier: disable=bzl-visibility
load(
    "//blood/private/common:blood_data_parser.bzl",
    "parse_blood_data",
    "parse_package_lock",
    "parse_package_manifest",
)

# buildifier: disable=bzl-visibility
load("//blood/private/common:escape_label.bzl", "package_relative_path")

# buildifier: disable=bzl-visibility
load("//blood/private/repo:blood_packages_repo.bzl", "render_blood_library_build")

def _parse_manifest_test_impl(ctx):
    env = unittest.begin(ctx)

    sample = """\
/// Doc comment on package
Package {
    name: "http"
    src: "src"
    caps: [.Clock, .Fs, .Net]
    deps: [
        Dep { name: "schedule", caps: [.Clock] }
        Dep { name: "tls", source: .Blood, caps: [.Fs], allow_ffi: true }
    ]
    ffi: Ffi {
        symbols: ["ssl_*"]
        common: Link { c_sources: ["shim.c"], libs: ["z"] }
    }
}
"""
    err, info = parse_package_manifest(sample)
    asserts.equals(env, None, err)
    asserts.equals(env, "http", info.name)
    asserts.equals(env, "src", info.src)
    asserts.equals(env, ["Clock", "Fs", "Net"], info.caps)
    asserts.equals(env, 2, len(info.deps))
    asserts.equals(env, "schedule", info.deps[0].name)
    asserts.equals(env, ["Clock"], info.deps[0].caps)
    asserts.equals(env, True, info.deps[1].allow_ffi)
    asserts.equals(env, ["ssl_*"], info.ffi_symbols)
    asserts.equals(env, ["shim.c"], info.c_sources)
    asserts.equals(env, ["z"], info.libs)

    # OS-specific Link blocks parse into info.os_links.{linux,macos,windows}.
    os_manifest = """\
Package {
    name: "pty"
    src: "."
    caps: []
    ffi: Ffi {
        symbols: ["blood_pty_*"]
        linux: Link { c_sources: ["pty.c"], c_flags: ["-std=c11"] }
        macos: Link { c_sources: ["pty.c"], frameworks: ["Foundation"] }
        windows: Link { libs: ["kernel32"] }
    }
}
"""
    err, os_info = parse_package_manifest(os_manifest)
    asserts.equals(env, None, err)
    asserts.equals(env, [], os_info.c_sources)
    asserts.equals(env, ["pty.c"], os_info.os_links.linux.c_sources)
    asserts.equals(env, ["-std=c11"], os_info.os_links.linux.c_flags)
    asserts.equals(env, ["Foundation"], os_info.os_links.macos.frameworks)
    asserts.equals(env, ["kernel32"], os_info.os_links.windows.libs)

    # Pure package with `src: "."` normalizes src to "".
    err, pure = parse_package_manifest('Package { name: "csv"\n src: "."\n caps: []\n }')
    asserts.equals(env, None, err)
    asserts.equals(env, "", pure.src)
    asserts.equals(env, [], pure.caps)

    # Dot-struct enum variants like `.Path { path: "../lib" }` parse cleanly.
    err, with_path = parse_blood_data('Package { name: "a", deps: [Dep { name: "b", source: .Path { path: "../b" } }] }')
    asserts.equals(env, None, err)
    asserts.equals(env, "../b", with_path["deps"][0]["source"]["path"])

    return unittest.end(env)

parse_manifest_test = unittest.make(_parse_manifest_test_impl)

def _parse_lock_test_impl(ctx):
    env = unittest.begin(ctx)

    sample = """\
Lock {
    schema_version: 1
    deps: [
        LockedDep {
            name: "csv"
            url: "https://github.com/anomalyco/blood.git"
            version: "0.0.20"
            ref: "refs/tags/v0.0.20"
            commit: "aca318dd3399d2e5fd63f1c4ac201eb34419c615"
            hash: "blake3:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
            path: "pkg/csv"
            deps: []
            caps: []
            allow_ffi: false
        }
    ]
}
"""
    err, lock = parse_package_lock(sample)
    asserts.equals(env, None, err)
    asserts.equals(env, 1, lock.schema_version)
    asserts.equals(env, 1, len(lock.deps))
    asserts.equals(env, "csv", lock.deps[0].name)
    asserts.equals(env, "pkg/csv", lock.deps[0].path)
    asserts.equals(env, "aca318dd3399d2e5fd63f1c4ac201eb34419c615", lock.deps[0].rev)

    err, _ = parse_package_lock("Lock { schema_version: 99, deps: [] }")
    asserts.true(env, err != None)

    return unittest.end(env)

parse_lock_test = unittest.make(_parse_lock_test_impl)

def _github_archive_spec_test_impl(ctx):
    env = unittest.begin(ctx)

    url, strip = github_archive_spec("https://github.com/anomalyco/blood.git", "refs/tags/v0.0.20")
    asserts.equals(env, "https://github.com/anomalyco/blood/archive/refs/tags/v0.0.20.tar.gz", url)
    asserts.equals(env, "blood-0.0.20", strip)

    url2, strip2 = github_archive_spec("https://github.com/owner/mylib", "deadbeef" * 5)
    asserts.equals(env, "https://github.com/owner/mylib/archive/" + ("deadbeef" * 5) + ".tar.gz", url2)
    asserts.equals(env, "mylib-" + ("deadbeef" * 5), strip2)

    url3, _ = github_archive_spec("https://gitlab.com/owner/mylib", "v1.0.0")
    asserts.equals(env, None, url3)

    return unittest.end(env)

github_archive_spec_test = unittest.make(_github_archive_spec_test_impl)

def _package_relative_path_test_impl(ctx):
    env = unittest.begin(ctx)
    for short_path, bazel_package, expected in [
        ("pkg/a/src/a.blood", "pkg/a", "src/a.blood"),
        ("a.blood", "", "a.blood"),
        ("../repo+/pkg/a/src/a.blood", "pkg/a", "src/a.blood"),
        ("../repo+/src/a.blood", "", "src/a.blood"),
    ]:
        file = struct(short_path = short_path, basename = "a.blood")
        asserts.equals(env, expected, package_relative_path(file, bazel_package))
    return unittest.end(env)

package_relative_path_test = unittest.make(_package_relative_path_test_impl)

def _render_build_test_impl(ctx):
    env = unittest.begin(ctx)

    def render(text):
        err, info = parse_package_manifest(text)
        asserts.equals(env, None, err)
        return render_blood_library_build(info, target_name = "a", dep_labels = [])

    build = render('Package { name: "a" src: "src" ffi: Ffi { common: Link { c_sources: ["native/a.c"] } } }')
    asserts.true(env, 'src_root = "src"' in build)
    asserts.true(env, 'c_srcs = ["native/a.c"]' in build)
    asserts.true(env, 'extra_srcs = glob(["**"]' in build, "C sources can include other files")
    asserts.false(env, "extra_srcs" in render('Package { name: "a" }'))
    return unittest.end(env)

render_build_test = unittest.make(_render_build_test_impl)

def packages_test_suite(name):
    """Declare the tests of package manifests, lock files and generated BUILD files.

    Args:
        name: Name of the test suite.
    """
    parse_manifest_test(name = "parse_manifest_test", size = "small")
    parse_lock_test(name = "parse_lock_test", size = "small")
    github_archive_spec_test(name = "github_archive_spec_test", size = "small")
    package_relative_path_test(name = "package_relative_path_test", size = "small")
    render_build_test(name = "render_build_test", size = "small")
    native.test_suite(
        name = name,
        tests = [
            ":parse_manifest_test",
            ":parse_lock_test",
            ":github_archive_spec_test",
            ":package_relative_path_test",
            ":render_build_test",
        ],
    )
