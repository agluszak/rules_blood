"""Repository rules for official Blood first-party packages and `package.lock` dependencies."""

load("//blood/private/common:blood_data_parser.bzl", "parse_package_manifest")

# Upper bound on directories visited, since Starlark has no `while`.
_MAX_DIRS = 1000000

def _find_package_manifests(repository_ctx, root_rel):
    """Find all `package.blood` files under `root_rel`."""
    target = repository_ctx.path(root_rel) if root_rel else repository_ctx.path(".")
    if not target.exists:
        return []

    # Resolve the root first, so that below it only links differ from their real path.
    root_str = str(repository_ctx.path(".").realpath).rstrip("/") + "/"
    rels = []
    pending = [target.realpath]
    for _ in range(_MAX_DIRS):
        if not pending:
            break
        for child in pending.pop().readdir():
            if child.is_dir:
                # Skip directory links, which could lead out of the archive or loop.
                if child.realpath == child:
                    pending.append(child)
            elif child.basename == "package.blood":
                rels.append(str(child).removeprefix(root_str))
    return sorted(rels)

def _render_os_select_expr(common_vals, linux_vals, macos_vals, windows_vals):
    has_os = bool(linux_vals or macos_vals or windows_vals)
    if not has_os:
        return repr(common_vals) if common_vals else None

    branches = []
    if linux_vals:
        branches.append('        "@platforms//os:linux": {},'.format(repr(linux_vals)))
    if macos_vals:
        branches.append('        "@platforms//os:macos": {},'.format(repr(macos_vals)))
    if windows_vals:
        branches.append('        "@platforms//os:windows": {},'.format(repr(windows_vals)))
    branches.append('        "//conditions:default": [],')

    select_expr = "select({\n" + "\n".join(branches) + "\n    })"
    if common_vals:
        return "{} + {}".format(repr(common_vals), select_expr)
    return select_expr

def render_blood_library_build(pkg_info, *, target_name, dep_labels, exclude_extra = []):
    """Render the BUILD file of an imported package.

    Args:
        pkg_info: Struct returned by `parse_package_manifest`.
        target_name: Name of the `blood_library`.
        dep_labels: Labels of the package's Blood dependencies.
        exclude_extra: Additional glob patterns that are not sources of the package.

    Returns:
        Text of the BUILD file.
    """
    excludes = [
        "package.blood",
        "**/*_tests.blood",
        "**/*_spec.blood",
        "**/tests.blood",
        "**/refusals/**",
        "**/examples/**",
    ] + list(exclude_extra)

    src_pattern = (pkg_info.src.rstrip("/") + "/**/*.blood") if pkg_info.src else "**/*.blood"
    os_links = pkg_info.os_links
    lines = [
        'load("@rules_blood//blood:defs.bzl", "blood_library")',
        "",
        "blood_library(",
        "    name = {},".format(repr(target_name)),
        "    srcs = glob([{}], exclude = {}, allow_empty = True),".format(repr(src_pattern), repr(excludes)),
        "    package_name = {},".format(repr(pkg_info.name)),
    ]
    if pkg_info.src:
        lines.append("    src_root = {},".format(repr(pkg_info.src)))
    if pkg_info.caps != None:
        lines.append("    caps = {},".format(repr(pkg_info.caps)))
    if pkg_info.ffi_symbols:
        lines.append("    ffi_symbols = {},".format(repr(pkg_info.ffi_symbols)))
    if pkg_info.allow_libc:
        lines.append("    allow_libc = True,")

    c_srcs_expr = _render_os_select_expr(
        pkg_info.c_sources,
        os_links.linux.c_sources,
        os_links.macos.c_sources,
        os_links.windows.c_sources,
    )
    if c_srcs_expr != None:
        lines.append("    c_srcs = {},".format(c_srcs_expr))

        # C sources can include any other file of the package.
        lines.append('    extra_srcs = glob(["**"], exclude = ["**/*.blood", "**/BUILD.bazel"], allow_empty = True),')

    for attr_name, field_name in (
        ("include_dirs", "include_dirs"),
        ("c_flags", "c_flags"),
        ("libs", "libs"),
        ("lib_dirs", "lib_dirs"),
        ("frameworks", "frameworks"),
        ("ld_flags", "ld_flags"),
    ):
        expr = _render_os_select_expr(
            getattr(pkg_info, field_name),
            getattr(os_links.linux, field_name),
            getattr(os_links.macos, field_name),
            getattr(os_links.windows, field_name),
        )
        if expr != None:
            lines.append("    {} = {},".format(attr_name, expr))

    if dep_labels:
        lines.append("    deps = {},".format(repr(dep_labels)))
    lines.append('    visibility = ["//visibility:public"],')
    lines.append(")")
    lines.append("")
    return "\n".join(lines)

def _official_packages_repo_impl(repository_ctx):
    download_args = {
        "url": repository_ctx.attr.urls,
        "stripPrefix": repository_ctx.attr.strip_prefix,
    }
    if repository_ctx.attr.sha256:
        download_args["sha256"] = repository_ctx.attr.sha256

    repository_ctx.download_and_extract(**download_args)

    manifests = _find_package_manifests(repository_ctx, "pkg")
    parsed_by_name = {}
    dir_by_name = {}

    for mpath in manifests:
        content = repository_ctx.read(mpath)
        err, info = parse_package_manifest(content)
        if err != None:
            # Skip non-package helper manifests cleanly if any exist.
            continue
        pkg_dir = mpath.rpartition("/")[0]
        parsed_by_name[info.name] = info
        dir_by_name[info.name] = pkg_dir

    requested = list(repository_ctx.attr.packages)
    if requested:
        # Compute transitive closure over requested official packages.
        selected = {}
        frontier = list(requested)
        for _ in range(len(parsed_by_name) + 1):
            if not frontier:
                break
            next_frontier = []
            for name in frontier:
                if name in selected:
                    continue
                if name not in parsed_by_name:
                    fail("Official Blood package '{}' not found in Blood {} (`pkg/`).".format(name, repository_ctx.attr.version))
                selected[name] = True
                for dep in parsed_by_name[name].deps:
                    if dep.name in parsed_by_name and dep.name not in selected:
                        next_frontier.append(dep.name)
            frontier = next_frontier
        active_names = sorted(selected.keys())
    else:
        active_names = sorted(parsed_by_name.keys())

    alias_lines = [
        "# Generated by @rules_blood//blood/private/repo:blood_packages_repo.bzl",
        "",
    ]

    for name in active_names:
        info = parsed_by_name[name]
        pkg_dir = dir_by_name[name]
        target_name = pkg_dir.rpartition("/")[-1]
        dep_labels = []
        for dep in info.deps:
            if dep.name in dir_by_name:
                dep_dir = dir_by_name[dep.name]
                dep_target = dep_dir.rpartition("/")[-1]
                dep_labels.append("//{}:{}".format(dep_dir, dep_target))

        repository_ctx.file(
            pkg_dir + "/BUILD.bazel",
            render_blood_library_build(info, target_name = target_name, dep_labels = dep_labels),
        )
        alias_lines.extend([
            "alias(",
            "    name = {},".format(repr(name)),
            '    actual = "//{}:{}",'.format(pkg_dir, target_name),
            '    visibility = ["//visibility:public"],',
            ")",
            "",
        ])

    repository_ctx.file("BUILD.bazel", "\n".join(alias_lines))

    if hasattr(repository_ctx, "repo_metadata"):
        return repository_ctx.repo_metadata(reproducible = bool(repository_ctx.attr.sha256))
    return None

blood_official_packages_repo = repository_rule(
    implementation = _official_packages_repo_impl,
    attrs = {
        "urls": attr.string_list(mandatory = True),
        "strip_prefix": attr.string(mandatory = True),
        "sha256": attr.string(default = ""),
        "version": attr.string(mandatory = True),
        "packages": attr.string_list(default = []),
    },
    doc = "Fetches official first-party Blood packages (`pkg/`) from a Blood release source archive.",
)

def _is_full_commit_sha(rev):
    if len(rev) != 40:
        return False
    for i in range(40):
        c = rev[i]
        if not ((c >= "0" and c <= "9") or (c >= "a" and c <= "f") or (c >= "A" and c <= "F")):
            return False
    return True

def _git_fetch_checkout(repository_ctx, url, rev):
    git = repository_ctx.which("git")
    if git == None:
        fail("blood_packages.from_lock: `git` executable is required on PATH to fetch non-GitHub repository '{}'.".format(url))

    res = repository_ctx.execute([git, "init", "--quiet"])
    if res.return_code != 0:
        fail("git init failed for '{}': {}".format(url, res.stderr))

    res = repository_ctx.execute([git, "remote", "add", "origin", url])
    if res.return_code != 0:
        fail("git remote add failed for '{}': {}".format(url, res.stderr))

    res = repository_ctx.execute([git, "fetch", "--quiet", "--depth", "1", "origin", rev])
    if res.return_code == 0:
        co = repository_ctx.execute([git, "checkout", "--quiet", "--detach", "FETCH_HEAD"])
        if co.return_code != 0:
            fail("git checkout FETCH_HEAD failed for '{}' @ '{}': {}".format(url, rev, co.stderr))
    else:
        res2 = repository_ctx.execute([git, "fetch", "--quiet", "origin"])
        if res2.return_code != 0:
            fail("git fetch failed for '{}' @ '{}': {}".format(url, rev, res2.stderr))
        co = repository_ctx.execute([git, "checkout", "--quiet", "--detach", rev])
        if co.return_code != 0:
            fail("git checkout '{}' failed for '{}': {}".format(rev, url, co.stderr))

    repository_ctx.delete(".git")

def _verify_pkg_tree_hash(repository_ctx, pkg_name, rel_path, expected_hash):
    python3 = repository_ctx.which("python3") or repository_ctx.which("python")
    if python3 == None:
        fail("blood_packages.from_lock: `python3` is required to verify blake3 hash for locked package '{}' (pass `verify_hashes = False` to disable).".format(pkg_name))

    verifier = repository_ctx.path(repository_ctx.attr._hash_verifier)
    pkg_dir = repository_ctx.path(rel_path) if rel_path else repository_ctx.path(".")
    res = repository_ctx.execute([python3, str(verifier), "--verify", str(pkg_dir), expected_hash])
    if res.return_code != 0:
        fail("Locked Blood package '{}' failed blake3 tree hash verification:\n{}{}".format(
            pkg_name,
            res.stdout,
            res.stderr,
        ))

def _locked_source_repo_impl(repository_ctx):
    fetch_mode = repository_ctx.attr.fetch_mode
    if fetch_mode == "git":
        _git_fetch_checkout(repository_ctx, repository_ctx.attr.git_url, repository_ctx.attr.git_rev)
    else:
        download_args = {
            "url": repository_ctx.attr.urls,
        }
        if repository_ctx.attr.strip_prefix:
            download_args["stripPrefix"] = repository_ctx.attr.strip_prefix
        if repository_ctx.attr.sha256:
            download_args["sha256"] = repository_ctx.attr.sha256
        repository_ctx.download_and_extract(**download_args)

    pkg_paths = json.decode(repository_ctx.attr.packages_json)
    dep_map = json.decode(repository_ctx.attr.dep_labels_json)
    hash_map = json.decode(repository_ctx.attr.hashes_json)

    all_hashed = bool(pkg_paths)
    if repository_ctx.attr.verify_hashes:
        for name, rel_path in pkg_paths.items():
            expected_hash = hash_map.get(name, "")
            if expected_hash:
                _verify_pkg_tree_hash(repository_ctx, name, rel_path, expected_hash)
            else:
                all_hashed = False
    else:
        all_hashed = False

    for name, rel_path in pkg_paths.items():
        manifest_path = (rel_path.rstrip("/") + "/package.blood") if rel_path else "package.blood"
        if not repository_ctx.path(manifest_path).exists:
            fail("Locked Blood package '{}' missing expected manifest '{}'.".format(name, manifest_path))
        err, info = parse_package_manifest(repository_ctx.read(manifest_path))
        if err != None:
            fail("Failed to parse manifest for locked Blood package '{}': {}".format(name, err))

        build_path = (rel_path.rstrip("/") + "/BUILD.bazel") if rel_path else "BUILD.bazel"
        target_name = name.replace(".", "_")
        repository_ctx.file(
            build_path,
            render_blood_library_build(
                info,
                target_name = target_name,
                dep_labels = dep_map.get(name, []),
            ),
        )

    if "" not in pkg_paths.values():
        repository_ctx.file("BUILD.bazel", "# Generated by blood_locked_source_repo\n")

    if hasattr(repository_ctx, "repo_metadata"):
        reproducible = bool(repository_ctx.attr.sha256) or (
            all_hashed and (fetch_mode != "git" or _is_full_commit_sha(repository_ctx.attr.git_rev))
        )
        return repository_ctx.repo_metadata(reproducible = reproducible)
    return None

blood_locked_source_repo = repository_rule(
    implementation = _locked_source_repo_impl,
    attrs = {
        "fetch_mode": attr.string(default = "archive", values = ["archive", "git"]),
        "urls": attr.string_list(default = []),
        "strip_prefix": attr.string(default = ""),
        "sha256": attr.string(default = ""),
        "git_url": attr.string(default = ""),
        "git_rev": attr.string(default = ""),
        "packages_json": attr.string(mandatory = True),
        "dep_labels_json": attr.string(mandatory = True),
        "hashes_json": attr.string(default = "{}"),
        "verify_hashes": attr.bool(default = True),
        "_hash_verifier": attr.label(
            default = Label("//blood/private/repo:verify_pkg_tree_hash.py"),
            allow_single_file = True,
        ),
    },
    doc = "Fetches a locked archive or Git source tree for one or more packages from `package.lock`, optionally verifying `blake3:` tree hashes.",
)

def _locked_hub_repo_impl(repository_ctx):
    aliases = json.decode(repository_ctx.attr.aliases_json)
    lines = [
        "# Generated hub repository for Blood package.lock dependencies.",
        "",
    ]
    for name in sorted(aliases.keys()):
        lines.extend([
            "alias(",
            "    name = {},".format(repr(name)),
            "    actual = {},".format(repr(aliases[name])),
            '    visibility = ["//visibility:public"],',
            ")",
            "",
        ])
    repository_ctx.file("BUILD.bazel", "\n".join(lines))
    if hasattr(repository_ctx, "repo_metadata"):
        return repository_ctx.repo_metadata(reproducible = True)
    return None

blood_locked_hub_repo = repository_rule(
    implementation = _locked_hub_repo_impl,
    attrs = {
        "aliases_json": attr.string(mandatory = True),
    },
    doc = "Hub repository exposing `@<hub>//:<pkg_name>` aliases for locked Blood packages.",
)
