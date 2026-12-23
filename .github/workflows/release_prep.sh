#!/usr/bin/env bash
# Prepare a deterministic release archive and GitHub Release notes for rules_blood.
set -euo pipefail

TAG="${1:?usage: release_prep.sh <tag>}"
VERSION="${TAG#v}"
PREFIX="rules_blood-${VERSION}"
ARCHIVE="${PREFIX}.tar.gz"

# Create a reproducible archive matching .bcr/source.template.json (`strip_prefix: "{REPO}-{VERSION}"`).
git archive --format=tar --prefix="${PREFIX}/" "${TAG}" | gzip -n > "${ARCHIVE}"

SHA256="$(sha256sum "${ARCHIVE}" | awk '{print $1}')"
SRI="sha256-$(openssl dgst -sha256 -binary "${ARCHIVE}" | openssl base64 -A)"
printf '%s  %s\n' "${SHA256}" "${ARCHIVE}" > "${ARCHIVE}.sha256"

BLOOD_VERSION="$(python3 -c 'import json; d = json.load(open("blood/private/versions.json")); print(next(iter(d.keys())))')"

cat > release_notes.md <<EOF
## Setup Instructions

Add the following to your \`MODULE.bazel\` file (Bazel 9+ / Bzlmod):

\`\`\`starlark
bazel_dep(name = "rules_blood", version = "${VERSION}")

blood = use_extension("@rules_blood//blood:extensions.bzl", "blood")
blood.toolchain(
    version = "${BLOOD_VERSION}",
    default = True,
)
use_repo(blood, "blood_toolchains")
register_toolchains("@blood_toolchains//:all")
\`\`\`

If installing directly from this GitHub release archive prior to BCR indexing:

\`\`\`starlark
bazel_dep(name = "rules_blood", version = "${VERSION}")
archive_override(
    module_name = "rules_blood",
    integrity = "${SRI}",
    strip_prefix = "${PREFIX}",
    urls = ["https://github.com/agluszak/rules_blood/releases/download/${TAG}/${ARCHIVE}"],
)
\`\`\`

### Checksums

- \`${ARCHIVE}\`
  - SHA-256: \`${SHA256}\`
  - SRI: \`${SRI}\`
EOF
