"""Implementation of the `blood_packages` Bzlmod module extension (`official` and `from_lock`)."""

load("//blood/private/common:blood_data_parser.bzl", "parse_package_lock")
load("//blood/private/common:semver.bzl", "semver")
load(
    "//blood/private/repo:blood_packages_repo.bzl",
    "blood_locked_hub_repo",
    "blood_locked_source_repo",
    "blood_official_packages_repo",
)

DEFAULT_OFFICIAL_REPO = "anomalyco/blood"

# Known official Blood source tarball SHA-256 digests (`refs/tags/v<ver>.tar.gz`).
KNOWN_SOURCE_SHA256 = {
    "0.0.22": "ea5e116076cce0174282de8d9c7b2ba24ef6f4e2511085ef8c5291ae9c4f0fcb",
    "0.0.21": "2cacf1e623235352eae8961b144e359e2839106c75a905e5bcf6b4227dfcd4ee",
    "0.0.20": "ee48197252905f41114dc404829003abcb0844068f9421e1e322a24b44e2b949",
}

DOC = """\
Imports official first-party Blood packages (`pkg/*`) and external packages
from `package.lock` as Bazel `blood_library` targets.

Example:

```starlark
blood_packages = use_extension("@rules_blood//blood:packages.bzl", "blood_packages")
blood_packages.official(
    name = "blood_packages",
    version = "0.0.22",
    packages = ["csv", "toml"],
)
use_repo(blood_packages, "blood_packages")
```
"""

_official_tag = tag_class(
    attrs = {
        "name": attr.string(
            doc = "Name of the generated repository exposing `@<name>//:<pkg>` targets.",
            default = "blood_packages",
        ),
        "version": attr.string(
            doc = "Blood release version (e.g. `0.0.22`, without leading `v`).",
            mandatory = True,
        ),
        "packages": attr.string_list(
            doc = "Optional subset of official package names to expose (with transitive deps). Empty exposes all packages under `pkg/`.",
            default = [],
        ),
        "sha256": attr.string(
            doc = "Optional SHA-256 checksum for the Blood source archive (defaults to built-in digest when known).",
            default = "",
        ),
        "repo": attr.string(
            doc = "GitHub `owner/repo` slug hosting the Blood release tags.",
            default = DEFAULT_OFFICIAL_REPO,
        ),
    },
    doc = "Expose official first-party Blood packages (`pkg/*`) from a Blood release archive.",
)

_from_lock_tag = tag_class(
    attrs = {
        "name": attr.string(
            doc = "Name of the hub repository exposing `@<name>//:<pkg>` aliases.",
            mandatory = True,
        ),
        "lock": attr.label(
            doc = "Label of the `package.lock` file.",
            mandatory = True,
            allow_single_file = True,
        ),
        "sha256s": attr.string_dict(
            doc = "Optional map of `<url>@<rev>` (or `<rev>`) to expected archive SHA-256 digest.",
            default = {},
        ),
        "verify_hashes": attr.bool(
            doc = "Verify `blake3:` package tree hashes recorded in `package.lock` after fetching.",
            default = True,
        ),
    },
    doc = "Parse a Blood `package.lock` file and expose its locked packages as `blood_library` targets.",
)

def github_archive_spec(url, rev):
    """Convert a GitHub repo URL + tag/commit rev into `(archive_url, strip_prefix)`.

    Exposed for unit testing.

    Args:
        url: Git repository URL (e.g. `https://github.com/anomalyco/blood.git`).
        rev: Git ref, tag, or commit hash.

    Returns:
        `(archive_url, strip_prefix)` or `(None, None)` for non-GitHub URLs.
    """
    clean = url.rstrip("/")
    if clean.endswith(".git"):
        clean = clean[:-4]
    prefix = "https://github.com/"
    if not clean.startswith(prefix):
        return None, None
    slug = clean[len(prefix):]
    parts = slug.split("/")
    if len(parts) != 2 or not parts[0] or not parts[1]:
        return None, None
    owner, repo = parts[0], parts[1]

    if rev.startswith("refs/tags/"):
        tag = rev[len("refs/tags/"):]
        strip_ver = tag[1:] if tag.startswith("v") else tag
        return (
            "https://github.com/{}/{}/archive/refs/tags/{}.tar.gz".format(owner, repo, tag),
            "{}-{}".format(repo, strip_ver),
        )
    if rev.startswith("v") and semver.is_valid(rev[1:]):
        return (
            "https://github.com/{}/{}/archive/refs/tags/{}.tar.gz".format(owner, repo, rev),
            "{}-{}".format(repo, rev[1:]),
        )
    return (
        "https://github.com/{}/{}/archive/{}.tar.gz".format(owner, repo, rev),
        "{}-{}".format(repo, rev),
    )

def _sanitize_repo_fragment(s):
    out = []
    for i in range(len(s)):
        c = s[i]
        out.append(c if c.isalnum() or c == "_" else "_")
    return "".join(out)

def _blood_packages_impl(module_ctx):
    official_by_name = {}
    lock_by_name = {}
    all_reproducible = True

    for mod in module_ctx.modules:
        for tag in mod.tags.official:
            if tag.name in official_by_name:
                if not mod.is_root:
                    continue
            ver = tag.version[1:] if tag.version.startswith("v") else tag.version
            if not semver.is_valid(ver):
                fail("blood_packages.official: invalid version '{}' (expected X.Y.Z).".format(tag.version))
            sha256 = tag.sha256 or (KNOWN_SOURCE_SHA256.get(ver, "") if tag.repo == DEFAULT_OFFICIAL_REPO else "")
            if not sha256:
                all_reproducible = False
            official_by_name[tag.name] = struct(
                name = tag.name,
                version = ver,
                packages = list(tag.packages),
                sha256 = sha256,
                repo = tag.repo,
            )

        for tag in mod.tags.from_lock:
            if tag.name in lock_by_name and not mod.is_root:
                continue
            lock_by_name[tag.name] = tag

    for spec in official_by_name.values():
        repo_name_tail = spec.repo.rpartition("/")[-1]
        blood_official_packages_repo(
            name = spec.name,
            urls = ["https://github.com/{}/archive/refs/tags/v{}.tar.gz".format(spec.repo, spec.version)],
            strip_prefix = "{}-{}".format(repo_name_tail, spec.version),
            sha256 = spec.sha256,
            version = spec.version,
            packages = spec.packages,
        )

    for hub_name, tag in lock_by_name.items():
        lock_content = module_ctx.read(module_ctx.path(tag.lock))
        err, lock = parse_package_lock(lock_content)
        if err != None:
            fail("blood_packages.from_lock ({}): {}".format(tag.lock, err))

        # Group locked packages sharing (url, rev) so each source archive is fetched once.
        groups = {}
        dep_to_group_repo = {}
        dep_to_rel_path = {}
        for dep in lock.deps:
            if not dep.url:
                fail("blood_packages.from_lock: LockedDep '{}' has no `url` field.".format(dep.name))
            rev = dep.commit or dep.rev
            gkey = "{}@{}".format(dep.url, rev)
            if gkey not in groups:
                src_repo_name = "{}_src_{}".format(hub_name, _sanitize_repo_fragment(gkey)[:48])
                groups[gkey] = struct(
                    repo_name = src_repo_name,
                    url = dep.url,
                    rev = rev,
                    pkgs = {},
                    hashes = {},
                )
            groups[gkey].pkgs[dep.name] = dep.path
            if dep.hash:
                groups[gkey].hashes[dep.name] = dep.hash
            dep_to_group_repo[dep.name] = groups[gkey].repo_name
            dep_to_rel_path[dep.name] = dep.path

        # Build cross-package Bazel label map.
        aliases = {}
        dep_labels_all = {}
        for dep in lock.deps:
            repo = dep_to_group_repo[dep.name]
            rel = dep_to_rel_path[dep.name].rstrip("/")
            target = dep.name.replace(".", "_")
            aliases[dep.name] = "@{}//{}:{}".format(repo, rel, target)

        for dep in lock.deps:
            dep_labels_all[dep.name] = [
                aliases[d]
                for d in dep.deps
                if d in aliases
            ]

        for gkey, group in groups.items():
            archive_url, strip_prefix = github_archive_spec(group.url, group.rev)
            sha = tag.sha256s.get(gkey, tag.sha256s.get(group.rev, ""))
            all_group_hashed = tag.verify_hashes and len(group.hashes) == len(group.pkgs) and bool(group.pkgs)
            if archive_url != None:
                if not sha and not all_group_hashed:
                    all_reproducible = False
                blood_locked_source_repo(
                    name = group.repo_name,
                    fetch_mode = "archive",
                    urls = [archive_url],
                    strip_prefix = strip_prefix,
                    sha256 = sha,
                    packages_json = json.encode(group.pkgs),
                    dep_labels_json = json.encode({
                        name: dep_labels_all.get(name, [])
                        for name in group.pkgs
                    }),
                    hashes_json = json.encode(group.hashes),
                    verify_hashes = tag.verify_hashes,
                )
            else:
                if not all_group_hashed:
                    all_reproducible = False
                blood_locked_source_repo(
                    name = group.repo_name,
                    fetch_mode = "git",
                    git_url = group.url,
                    git_rev = group.rev,
                    packages_json = json.encode(group.pkgs),
                    dep_labels_json = json.encode({
                        name: dep_labels_all.get(name, [])
                        for name in group.pkgs
                    }),
                    hashes_json = json.encode(group.hashes),
                    verify_hashes = tag.verify_hashes,
                )

        blood_locked_hub_repo(
            name = hub_name,
            aliases_json = json.encode(aliases),
        )

    return module_ctx.extension_metadata(reproducible = all_reproducible)

blood_packages = module_extension(
    implementation = _blood_packages_impl,
    tag_classes = {
        "official": _official_tag,
        "from_lock": _from_lock_tag,
    },
    doc = DOC,
)
