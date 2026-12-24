#!/usr/bin/env python3
"""Refresh blood/private/versions.json (and optional source archive SHA-256s) from GitHub releases.

Usage:
    python3 tools/update_versions.py --version 0.0.21
    python3 tools/update_versions.py --latest
    python3 tools/update_versions.py --version 0.0.20 --dry-run
"""

from __future__ import annotations

import argparse
import hashlib
import json
import pathlib
import re
import sys
import urllib.error
import urllib.request

DEFAULT_REPO = "anomalyco/blood"
# Platform key -> release archive extension (keep in sync with blood/private/platforms.bzl).
PLATFORMS = {
    "linux-x86_64": ".tar.gz",
    "linux-arm64": ".tar.gz",
    "macos-arm64": ".tar.gz",
    "windows-x86_64": ".zip",
}
SEMVER_RE = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-([0-9A-Za-z.-]+))?(?:\+([0-9A-Za-z.-]+))?$")
HEX64_RE = re.compile(r"^[0-9a-f]{64}$")


def fetch_bytes(url: str) -> bytes:
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "rules_blood-update-versions"},
    )
    with urllib.request.urlopen(req, timeout=60) as resp:
        return resp.read()


def semver_sort_key(version: str) -> tuple[int, int, int, int, str]:
    m = SEMVER_RE.match(version)
    if not m:
        return (0, 0, 0, 0, version)
    major, minor, patch = int(m.group(1)), int(m.group(2)), int(m.group(3))
    prerelease = m.group(4) or ""
    # Releases sort above pre-releases with the same core version.
    is_stable = 1 if not prerelease else 0
    return (major, minor, patch, is_stable, prerelease)


def resolve_latest_version(repo: str) -> str:
    data = json.loads(fetch_bytes(f"https://api.github.com/repos/{repo}/releases/latest"))
    tag = str(data.get("tag_name", "")).lstrip("v")
    if not SEMVER_RE.match(tag):
        raise SystemExit(f"Unexpected latest release tag '{data.get('tag_name')}' from {repo}.")
    return tag


def parse_sha256sums(raw_text: str, version: str, base_url: str) -> dict[str, dict[str, str]]:
    expected = {f"blood-{version}-{p}{ext}": p for p, ext in PLATFORMS.items()}
    out: dict[str, dict[str, str]] = {}
    for raw_line in raw_text.splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split()
        if len(parts) < 2:
            continue
        digest = parts[0].lower()
        filename = parts[1].lstrip("*").removeprefix("./")
        platform = expected.get(filename)
        if not platform:
            continue
        if not HEX64_RE.match(digest):
            raise SystemExit(f"Invalid SHA-256 digest '{digest}' for {filename}")
        if platform in out and out[platform]["sha256"] != digest:
            raise SystemExit(f"Conflicting digests for {filename}")
        out[platform] = {
            "url": f"{base_url}/{filename}",
            "sha256": digest,
        }
    return {p: out[p] for p in PLATFORMS if p in out}


def compute_source_tarball_sha256(repo: str, version: str) -> str:
    url = f"https://github.com/{repo}/archive/refs/tags/v{version}.tar.gz"
    payload = fetch_bytes(url)
    return hashlib.sha256(payload).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--version", help="Explicit Blood release version without leading 'v' (e.g. 0.0.21)")
    group.add_argument("--latest", action="store_true", help="Query GitHub for the latest Blood release")
    parser.add_argument("--repo", default=DEFAULT_REPO, help=f"GitHub owner/repo (default: {DEFAULT_REPO})")
    parser.add_argument("--dry-run", action="store_true", help="Print updated JSON without modifying files")
    parser.add_argument(
        "--with-source-sha256",
        action="store_true",
        help="Also download refs/tags/v<version>.tar.gz and print its SHA-256 for blood_packages.bzl",
    )
    args = parser.parse_args()

    repo_root = pathlib.Path(__file__).resolve().parent.parent
    versions_path = repo_root / "blood" / "private" / "versions.json"

    version = resolve_latest_version(args.repo) if args.latest else args.version.lstrip("v")
    if not SEMVER_RE.match(version):
        raise SystemExit(f"Invalid semver version: '{version}'")

    base_url = f"https://github.com/{args.repo}/releases/download/v{version}"
    sums_url = f"{base_url}/SHA256SUMS.txt"
    try:
        raw_sums = fetch_bytes(sums_url).decode("utf-8")
    except urllib.error.HTTPError as exc:
        raise SystemExit(f"Failed to download {sums_url}: HTTP {exc.code}") from exc

    platform_entries = parse_sha256sums(raw_sums, version, base_url)
    if not platform_entries:
        raise SystemExit(f"No known Blood release tarballs found in {sums_url}")

    existing: dict[str, dict[str, dict[str, str]]] = {}
    if versions_path.exists():
        existing = json.loads(versions_path.read_text(encoding="utf-8"))

    existing[version] = platform_entries
    ordered = {
        ver: existing[ver]
        for ver in sorted(existing.keys(), key=semver_sort_key, reverse=True)
    }
    rendered = json.dumps(ordered, indent=2) + "\n"

    if args.dry_run:
        sys.stdout.write(rendered)
    else:
        versions_path.write_text(rendered, encoding="utf-8")
        print(f"Updated {versions_path} with Blood {version} ({', '.join(platform_entries.keys())}).")

    if args.with_source_sha256:
        src_sha = compute_source_tarball_sha256(args.repo, version)
        print(f'KNOWN_SOURCE_SHA256 entry:\n    "{version}": "{src_sha}",')

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
