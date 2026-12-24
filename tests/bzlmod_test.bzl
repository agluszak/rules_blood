"""Unit tests for the `blood` Bzlmod module extension helpers."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")

# buildifier: disable=bzl-visibility
load(
    "//blood/private/bzlmod:blood.bzl",
    "handle_toolchain_tags",
    "merge_version_specs",
    "parse_blood_sha256sums",
    "parse_blood_versions_json",
)

# buildifier: disable=bzl-visibility
load(
    "//blood/private/repo:blood_host_toolchain.bzl",
    "host_platform",
    "select_host_blood",
)

_DUMMY_SHA_A = "a" * 64
_DUMMY_SHA_B = "b" * 64
_DUMMY_SHA_C = "c" * 64

def _parse_versions_json_test_impl(ctx):
    env = unittest.begin(ctx)

    raw = json.encode({
        "0.0.20": {
            "linux-x86_64": {
                "url": "https://example.com/blood-0.0.20-linux-x86_64.tar.gz",
                "sha256": _DUMMY_SHA_A,
            },
            "unsupported-os": {
                "url": "https://example.com/ignored.tar.gz",
                "sha256": _DUMMY_SHA_B,
            },
        },
    })
    err, parsed = parse_blood_versions_json(raw)
    asserts.equals(env, None, err)
    asserts.equals(env, ["0.0.20"], list(parsed.keys()))
    asserts.equals(env, ["linux-x86_64"], list(parsed["0.0.20"].keys()))
    asserts.equals(env, _DUMMY_SHA_A, parsed["0.0.20"]["linux-x86_64"].sha256)

    err, _ = parse_blood_versions_json("{invalid json")
    asserts.true(env, err != None)

    err, _ = parse_blood_versions_json(json.encode({"v0.0.20": {}}))
    asserts.true(env, err != None)

    return unittest.end(env)

parse_versions_json_test = unittest.make(_parse_versions_json_test_impl)

def _parse_sha256sums_test_impl(ctx):
    env = unittest.begin(ctx)

    sums = "\n".join([
        "{}  blood-0.0.21-linux-x86_64.tar.gz".format(_DUMMY_SHA_A),
        "{}  ./blood-0.0.21-macos-arm64.tar.gz".format(_DUMMY_SHA_B),
        "{}  blood-0.0.21-windows-x86_64.zip".format(_DUMMY_SHA_B),
        "{}  api-diff.txt".format(_DUMMY_SHA_C),
    ])
    err, parsed = parse_blood_sha256sums(
        sums,
        version = "0.0.21",
        base_url = "https://github.com/anomalyco/blood/releases/download/v0.0.21",
    )
    asserts.equals(env, None, err)
    asserts.equals(env, _DUMMY_SHA_A, parsed["linux-x86_64"].sha256)
    asserts.equals(
        env,
        "https://github.com/anomalyco/blood/releases/download/v0.0.21/blood-0.0.21-macos-arm64.tar.gz",
        parsed["macos-arm64"].url,
    )
    asserts.equals(
        env,
        "https://github.com/anomalyco/blood/releases/download/v0.0.21/blood-0.0.21-windows-x86_64.zip",
        parsed["windows-x86_64"].url,
    )
    asserts.false(env, "linux-arm64" in parsed)

    # Conflicting digests for the same archive must fail closed.
    bad_sums = "\n".join([
        "{}  blood-0.0.21-linux-x86_64.tar.gz".format(_DUMMY_SHA_A),
        "{}  blood-0.0.21-linux-x86_64.tar.gz".format(_DUMMY_SHA_B),
    ])
    err, _ = parse_blood_sha256sums(bad_sums, version = "0.0.21", base_url = "https://example.com")
    asserts.true(env, err != None)

    return unittest.end(env)

parse_sha256sums_test = unittest.make(_parse_sha256sums_test_impl)

def _mock_module(*, is_root = False, toolchains = []):
    return struct(
        is_root = is_root,
        tags = struct(
            toolchain = toolchains,
            extra_exec_compatible_with = [],
            extra_target_compatible_with = [],
            extra_target_settings = [],
        ),
    )

def _mock_tc(version, *, default = False, name = ""):
    return struct(
        version = version,
        default = default,
        name = name,
        extra_exec_compatible_with = [],
        extra_target_compatible_with = [],
        extra_target_settings = [],
    )

def _handle_toolchain_tags_test_impl(ctx):
    env = unittest.begin(ctx)

    # Fallback to latest known version when no toolchain tags are specified.
    err, versions, _ = handle_toolchain_tags(
        [_mock_module(is_root = True)],
        known_versions = ["0.0.19", "0.0.20"],
    )
    asserts.equals(env, None, err)
    asserts.equals(env, ["0.0.20"], versions)

    # Explicit root default pins default version first regardless of semver order.
    err, versions, _ = handle_toolchain_tags(
        [
            _mock_module(is_root = True, toolchains = [_mock_tc("0.0.19", default = True)]),
            _mock_module(is_root = False, toolchains = [_mock_tc("0.0.20")]),
        ],
        known_versions = ["0.0.19", "0.0.20"],
    )
    asserts.equals(env, None, err)
    asserts.equals(env, ["0.0.19", "0.0.20"], versions)

    # Non-root modules cannot set default = True.
    err, _, _ = handle_toolchain_tags(
        [_mock_module(is_root = False, toolchains = [_mock_tc("0.0.20", default = True)])],
        known_versions = ["0.0.20"],
    )
    asserts.true(env, err != None)

    # Merge specs gives later index precedence.
    merged = merge_version_specs([
        {"0.0.20": {"linux-x86_64": struct(url = "old", sha256 = _DUMMY_SHA_A)}},
        {"0.0.20": {"linux-x86_64": struct(url = "new", sha256 = _DUMMY_SHA_B)}},
    ])
    asserts.equals(env, "new", merged["0.0.20"]["linux-x86_64"].url)

    return unittest.end(env)

handle_toolchain_tags_test = unittest.make(_handle_toolchain_tags_test_impl)

def _host_toolchain_selection_test_impl(ctx):
    env = unittest.begin(ctx)

    err, plat = host_platform("linux", "amd64")
    asserts.equals(env, None, err)
    asserts.equals(env, "linux-x86_64", plat)

    err, plat = host_platform("mac os x", "aarch64")
    asserts.equals(env, None, err)
    asserts.equals(env, "macos-arm64", plat)

    err, _ = host_platform("mac os x", "x86_64")
    asserts.true(env, err != None)

    err, plat = host_platform("windows 11", "amd64")
    asserts.equals(env, None, err)
    asserts.equals(env, "windows-x86_64", plat)

    err, _ = host_platform("windows 11", "aarch64")
    asserts.true(env, err != None)

    fake_toolchains = [
        struct(version = "0.0.20", exec_platform = "linux-x86_64", blood = Label("//:blood_20")),
        struct(version = "0.0.19", exec_platform = "linux-x86_64", blood = Label("//:blood_19")),
        struct(version = "0.0.20", exec_platform = "macos-arm64", blood = Label("//:blood_mac")),
    ]

    err, lbl = select_host_blood(fake_toolchains, "linux-x86_64")
    asserts.equals(env, None, err)
    asserts.equals(env, Label("//:blood_20"), lbl)

    err, lbl = select_host_blood(fake_toolchains, "linux-x86_64", requested = "0.0.19")
    asserts.equals(env, None, err)
    asserts.equals(env, Label("//:blood_19"), lbl)

    err, _ = select_host_blood(fake_toolchains, "linux-x86_64", requested = "9.9.9")
    asserts.true(env, err != None)

    err, _ = select_host_blood(fake_toolchains, "linux-arm64")
    asserts.true(env, err != None)

    return unittest.end(env)

host_toolchain_selection_test = unittest.make(_host_toolchain_selection_test_impl)

def bzlmod_test_suite(name):
    """Register the Bzlmod and host-toolchain unit test suite.

    Args:
        name: Suite target name.
    """
    parse_versions_json_test(name = "parse_versions_json_test", size = "small")
    parse_sha256sums_test(name = "parse_sha256sums_test", size = "small")
    handle_toolchain_tags_test(name = "handle_toolchain_tags_test", size = "small")
    host_toolchain_selection_test(name = "host_toolchain_selection_test", size = "small")
    native.test_suite(
        name = name,
        tests = [
            ":parse_versions_json_test",
            ":parse_sha256sums_test",
            ":handle_toolchain_tags_test",
            ":host_toolchain_selection_test",
        ],
    )
