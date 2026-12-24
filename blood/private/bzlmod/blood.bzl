"""Implementation of the `blood` Bzlmod module extension."""

load("@bazel_skylib//lib:sets.bzl", "sets")
load("//blood/private:platforms.bzl", "PLATFORMS")
load("//blood/private/common:semver.bzl", "semver")
load("//blood/private/repo:blood_repository.bzl", "blood_repository")
load("//blood/private/repo:toolchains_repo.bzl", "sanitize_version", "toolchains_repo")

DEFAULT_RELEASE_REPO = "anomalyco/blood"

# Bump when the recorded platforms change, so that lockfiles written earlier are refreshed.
_FACTS_SCHEMA = 2

DOC = """\
Installs and registers Blood compiler toolchains for Bzlmod workspaces.

Known Blood releases (listed in `versions.json` or custom `blood.index` files)
are resolved offline with zero network calls during extension evaluation.
Unlisted release versions `X.Y.Z` are resolved automatically from the upstream
release's `SHA256SUMS.txt` and cached in Bazel's `MODULE.bazel.lock` via the
Facts API.

Select among multiple registered versions at build time with:
`--@blood_toolchains//:version=X.Y.Z`.
"""

_toolchain_tag = tag_class(
    attrs = {
        "name": attr.string(
            doc = "Optional suffix for generated toolchain targets to disambiguate variants.",
            default = "",
        ),
        "version": attr.string(
            doc = "Blood compiler version (e.g. `0.0.22`, without a leading `v`).",
            mandatory = True,
        ),
        "default": attr.bool(
            doc = "Make this version the default Blood toolchain. May only be set once, and only in the root module.",
            default = False,
        ),
        "extra_exec_compatible_with": attr.label_list(
            doc = "Additional execution platform constraints for this toolchain.",
            default = [],
        ),
        "extra_target_compatible_with": attr.label_list(
            doc = "Additional target platform constraints for this toolchain.",
            default = [],
        ),
        "extra_target_settings": attr.label_list(
            doc = "Additional target settings for this toolchain.",
            default = [],
        ),
    },
    doc = "Request a Blood compiler version for toolchain registration.",
)

_index_tag = tag_class(
    attrs = {
        "file": attr.label(
            doc = "JSON version index mapping `version -> platform -> {url, sha256}`.",
            mandatory = True,
        ),
    },
    doc = "Extend or override known Blood release checksums from a JSON index file.",
)

_mirrors_tag = tag_class(
    attrs = {
        "urls": attr.string_list(
            doc = "Mirror base URLs prepended before upstream GitHub release URLs.",
            mandatory = True,
        ),
    },
    doc = "Configure mirror base URLs for Blood release archives.",
)

_repo_tag = tag_class(
    attrs = {
        "slug": attr.string(
            doc = "GitHub `owner/repo` slug for resolving unlisted versions via `SHA256SUMS.txt`.",
            mandatory = True,
        ),
    },
    doc = "Override the GitHub repository used when fetching `SHA256SUMS.txt` for unlisted versions (root module only).",
)

_extra_exec_tag = tag_class(
    attrs = {
        "constraints": attr.label_list(
            doc = "Execution constraints applied to all generated Blood toolchains.",
            default = [],
        ),
    },
    doc = "Add execution platform constraints to all generated Blood toolchains (root module only).",
)

_extra_target_compat_tag = tag_class(
    attrs = {
        "constraints": attr.label_list(
            doc = "Target constraints applied to all generated Blood toolchains.",
            default = [],
        ),
    },
    doc = "Add target platform constraints to all generated Blood toolchains (root module only).",
)

_extra_target_settings_tag = tag_class(
    attrs = {
        "settings": attr.label_list(
            doc = "Target settings applied to all generated Blood toolchains.",
            default = [],
        ),
    },
    doc = "Add target settings to all generated Blood toolchains (root module only).",
)

TAG_CLASSES = {
    "toolchain": _toolchain_tag,
    "index": _index_tag,
    "mirrors": _mirrors_tag,
    "repo": _repo_tag,
    "extra_exec_compatible_with": _extra_exec_tag,
    "extra_target_compatible_with": _extra_target_compat_tag,
    "extra_target_settings": _extra_target_settings_tag,
}

def _is_hex64(s):
    if len(s) != 64:
        return False
    for i in range(64):
        c = s[i]
        if not ((c >= "0" and c <= "9") or (c >= "a" and c <= "f") or (c >= "A" and c <= "F")):
            return False
    return True

def parse_blood_versions_json(json_string):
    """Parse a Blood SDK version index JSON string.

    Exposed for unit testing.

    Args:
        json_string: Raw JSON string mapping Blood versions to platform download specs.

    Returns:
        `(err, dict[version, dict[platform, struct(url, sha256)]])`.
    """
    data = json.decode(json_string, default = None)
    if data == None or type(data) != "dict":
        return "Invalid JSON format in Blood SDK version index.", None

    result = {}
    for version, platforms in data.items():
        if not semver.is_valid(version):
            return "Malformed version '{}' in Blood SDK version index (expected X.Y.Z without leading 'v').".format(version), None
        if type(platforms) != "dict":
            return "Expected platform map for Blood version '{}'.".format(version), None

        for platform, info in platforms.items():
            if platform not in PLATFORMS:
                continue
            if type(info) != "dict":
                return "Expected object for Blood version '{}' platform '{}'.".format(version, platform), None
            if "url" not in info or not info["url"]:
                return "Missing `url` field for Blood '{}' ({}).".format(version, platform), None
            if "sha256" not in info or not _is_hex64(info["sha256"]):
                return "Missing or invalid `sha256` field for Blood '{}' ({}).".format(version, platform), None

            result.setdefault(version, {})[platform] = struct(
                url = info["url"],
                sha256 = info["sha256"].lower(),
            )

    return None, result

def parse_blood_sha256sums(content, *, version, base_url):
    """Parse a Blood release `SHA256SUMS.txt` into platform archive specs.

    Exposed for unit testing.

    Args:
        content: str, contents of `SHA256SUMS.txt`.
        version: str, Blood semantic version `X.Y.Z`.
        base_url: str, release download base URL (e.g. `https://github.com/anomalyco/blood/releases/download/v0.0.22`).

    Returns:
        (err, dict[platform, struct(url, sha256)])
    """
    expected_files = {
        "blood-{}-{}{}".format(version, platform, meta.archive_ext): platform
        for platform, meta in PLATFORMS.items()
    }
    found = {}
    base = base_url.rstrip("/")

    for raw_line in content.split("\n"):
        line = raw_line.strip()
        if not line:
            continue
        if "  " in line:
            digest, _, filename = line.partition("  ")
        elif " *" in line:
            digest, _, filename = line.partition(" *")
        else:
            return "Malformed line in SHA256SUMS.txt for Blood {}: '{}'".format(version, line), None

        digest = digest.strip().lower()
        filename = filename.strip()
        if filename.startswith("./"):
            filename = filename[2:]

        if not _is_hex64(digest):
            return "Malformed SHA-256 digest in SHA256SUMS.txt for Blood {}: '{}'".format(version, digest), None

        platform = expected_files.get(filename)
        if not platform:
            continue

        if platform in found and found[platform].sha256 != digest:
            return "Conflicting SHA-256 entries for {} in SHA256SUMS.txt.".format(filename), None

        found[platform] = struct(
            url = base + "/" + filename,
            sha256 = digest,
        )

    if not found:
        return "No supported Blood platform archives found in SHA256SUMS.txt for version '{}'.".format(version), None

    return None, found

def merge_version_specs(version_specs):
    """Merge a sequence of parsed Blood version indices (later entries win).

    Args:
        version_specs: Sequence of dicts produced by `parse_blood_versions_json`.

    Returns:
        Merged `dict[version, dict[platform, struct(url, sha256)]]`.
    """
    result = {}
    for spec in version_specs:
        for version, platforms in spec.items():
            for platform, info in platforms.items():
                result.setdefault(version, {})[platform] = info
    return result

def handle_toolchain_tags(modules, *, known_versions):
    """Resolve requested Blood versions and toolchain variants across all modules.

    Exposed for unit testing.

    Args:
        modules: Sequence of Bazel module objects (or test mocks) with `.is_root` and `.tags`.
        known_versions: Sequence of known Blood semver strings from offline indices.

    Returns:
        `(err, ordered_versions, variants)`.
    """
    default_version = None
    versions = sets.make()
    variants = []
    variant_keys = {}
    global_exec = []
    global_target_compat = []
    global_target_settings = []

    for mod in modules:
        for extra in mod.tags.extra_exec_compatible_with:
            if not mod.is_root:
                return ("Only the root module may specify blood.extra_exec_compatible_with.", None, None)
            global_exec.extend([str(lbl) for lbl in extra.constraints])
        for extra in mod.tags.extra_target_compatible_with:
            if not mod.is_root:
                return ("Only the root module may specify blood.extra_target_compatible_with.", None, None)
            global_target_compat.extend([str(lbl) for lbl in extra.constraints])
        for extra in mod.tags.extra_target_settings:
            if not mod.is_root:
                return ("Only the root module may specify blood.extra_target_settings.", None, None)
            global_target_settings.extend([str(lbl) for lbl in extra.settings])

    for mod in modules:
        for tc in mod.tags.toolchain:
            ver = tc.version[1:] if tc.version.startswith("v") else tc.version
            if not semver.is_valid(ver):
                return ("Invalid Blood version '{}' (expected X.Y.Z).".format(tc.version), None, None)

            if tc.default:
                if not mod.is_root:
                    return ("Only the root module may set `default = True` on blood.toolchain.", None, None)
                if default_version != None:
                    return ("Only one blood.toolchain tag may set `default = True`.", None, None)
                default_version = ver

            sets.insert(versions, ver)
            key = "{}\n{}".format(ver, tc.name)
            exec_compat = global_exec + [str(lbl) for lbl in tc.extra_exec_compatible_with]
            target_compat = global_target_compat + [str(lbl) for lbl in tc.extra_target_compatible_with]
            target_settings = global_target_settings + [str(lbl) for lbl in tc.extra_target_settings]
            fingerprint = repr((exec_compat, target_compat, target_settings))

            if key in variant_keys:
                if variant_keys[key] == fingerprint:
                    continue
                return ("Conflicting blood.toolchain variant name '{}' for version '{}'.".format(tc.name, ver), None, None)

            variant_keys[key] = fingerprint
            variants.append(struct(
                name = tc.name,
                version = ver,
                extra_exec_compatible_with = exec_compat,
                extra_target_compatible_with = target_compat,
                extra_target_settings = target_settings,
            ))

    if default_version != None:
        sets.remove(versions, default_version)

    ordered = semver.sorted(sets.to_list(versions), reverse = True)
    if default_version != None:
        ordered.insert(0, default_version)

    if not ordered:
        known_sorted = semver.sorted(list(known_versions), reverse = True)
        if not known_sorted:
            return ("No Blood versions available in index and no blood.toolchain tags declared.", None, None)
        fallback = known_sorted[0]
        ordered.append(fallback)
        variants.append(struct(
            name = "",
            version = fallback,
            extra_exec_compatible_with = global_exec,
            extra_target_compatible_with = global_target_compat,
            extra_target_settings = global_target_settings,
        ))

    return None, ordered, variants

def _facts_key(repo_slug, version):
    return "sha256sums_v{}:{}:{}".format(_FACTS_SCHEMA, repo_slug, version)

def _resolve_unlisted_version(module_ctx, *, version, repo_slug, mirrors, existing_facts, new_facts):
    key = _facts_key(repo_slug, version)
    cached = existing_facts.get(key)
    if cached != None:
        new_facts[key] = cached
        return {
            platform: struct(url = entry["url"], sha256 = entry["sha256"])
            for platform, entry in cached.items()
        }

    base_url = "https://github.com/{}/releases/download/v{}".format(repo_slug, version)
    sums_urls = [m.rstrip("/") + "/v{}/SHA256SUMS.txt".format(version) for m in mirrors] + [base_url + "/SHA256SUMS.txt"]
    sums_path = module_ctx.path("SHA256SUMS_{}.txt".format(sanitize_version(version)))
    module_ctx.report_progress("Fetching SHA256SUMS.txt for Blood {}".format(version))
    module_ctx.download(
        url = sums_urls,
        output = sums_path,
    )
    content = module_ctx.read(sums_path)
    err, parsed = parse_blood_sha256sums(content, version = version, base_url = base_url)
    if err != None:
        fail(err)

    new_facts[key] = {
        platform: {"url": info.url, "sha256": info.sha256}
        for platform, info in parsed.items()
    }
    return parsed

def _blood_extension_impl(module_ctx):
    mirrors = []
    version_specs = []
    release_repo = DEFAULT_RELEASE_REPO
    has_repo_override = False

    for mod in module_ctx.modules:
        for repo_tag in mod.tags.repo:
            if not mod.is_root:
                fail("Only the root module may override `blood.repo`.")
            if has_repo_override:
                fail("At most one `blood.repo` tag may be specified.")
            has_repo_override = True
            release_repo = repo_tag.slug
        for mirrors_tag in mod.tags.mirrors:
            mirrors.extend(mirrors_tag.urls)
        for index_tag in mod.tags.index:
            content = module_ctx.read(module_ctx.path(index_tag.file))
            err, parsed = parse_blood_versions_json(content)
            if err != None:
                fail(err)
            version_specs.append(parsed)

    known_versions = merge_version_specs(version_specs)
    err, versions, variants = handle_toolchain_tags(
        module_ctx.modules,
        known_versions = known_versions.keys(),
    )
    if err != None:
        fail(err)

    existing_facts = getattr(module_ctx, "facts", {}) or {}
    new_facts = {}

    for ver in versions:
        if ver not in known_versions:
            known_versions[ver] = _resolve_unlisted_version(
                module_ctx,
                version = ver,
                repo_slug = release_repo,
                mirrors = mirrors,
                existing_facts = existing_facts,
                new_facts = new_facts,
            )

    tc_names = []
    tc_labels = []
    tc_versions = []
    tc_exec_platforms = []
    tc_exec_lengths = []
    tc_exec_constraints = []
    tc_target_compat_lengths = []
    tc_target_compat_constraints = []
    tc_target_settings_lengths = []
    tc_target_settings = []

    for ver in versions:
        ver_slug = sanitize_version(ver)
        ver_platforms = known_versions[ver]
        for platform, meta in PLATFORMS.items():
            if platform not in ver_platforms:
                continue
            info = ver_platforms[platform]
            repo_name = "blood_{}_{}".format(ver_slug, platform.replace("-", "_"))
            blood_repository(
                name = repo_name,
                url = info.url,
                mirrors = mirrors,
                sha256 = info.sha256,
                version = ver,
                platform = platform,
            )

            for variant in variants:
                if variant.version != ver:
                    continue
                name = repo_name + ("_" + variant.name if variant.name else "")
                exec_compat = meta.compatible_with + variant.extra_exec_compatible_with

                tc_names.append(name)
                tc_labels.append("@{}//:blood_toolchain".format(repo_name))
                tc_versions.append(ver)
                tc_exec_platforms.append(platform)
                tc_exec_lengths.append(len(exec_compat))
                tc_exec_constraints.extend(exec_compat)
                tc_target_compat_lengths.append(len(variant.extra_target_compatible_with))
                tc_target_compat_constraints.extend(variant.extra_target_compatible_with)
                tc_target_settings_lengths.append(len(variant.extra_target_settings))
                tc_target_settings.extend(variant.extra_target_settings)

    toolchains_repo(
        name = "blood_toolchains",
        names = tc_names,
        labels = tc_labels,
        versions = tc_versions,
        exec_platforms = tc_exec_platforms,
        exec_lengths = tc_exec_lengths,
        exec_constraints = tc_exec_constraints,
        target_compatible_lengths = tc_target_compat_lengths,
        target_compatible_constraints = tc_target_compat_constraints,
        target_settings_lengths = tc_target_settings_lengths,
        target_settings = tc_target_settings,
    )

    metadata_kwargs = {"reproducible": True}
    if hasattr(module_ctx, "facts") and new_facts:
        metadata_kwargs["facts"] = new_facts
    return module_ctx.extension_metadata(**metadata_kwargs)

blood = module_extension(
    implementation = _blood_extension_impl,
    tag_classes = TAG_CLASSES,
    doc = DOC,
)
