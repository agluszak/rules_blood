#!/bin/sh
set -eu

VERIFIER="$1"

python3 "$VERIFIER" --self-test

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/pkg/sub" "$TMP/pkg/nested"
printf 'Package { name: "demo" }\n' > "$TMP/pkg/package.blood"
printf 'namespace demo\npub fn hi() -> u64 { 1u64 }\n' > "$TMP/pkg/lib.blood"
printf 'namespace demo.sub\npub fn lo() -> u64 { 2u64 }\n' > "$TMP/pkg/sub/extra.blood"
# Nested package directory containing package.blood must be excluded from outer digest.
printf 'Package { name: "inner" }\n' > "$TMP/pkg/nested/package.blood"
printf 'namespace inner\n' > "$TMP/pkg/nested/a.blood"

H1="$(python3 "$VERIFIER" --compute "$TMP/pkg")"
python3 "$VERIFIER" --verify "$TMP/pkg" "$H1"

# Mutating nested package must NOT change outer hash.
printf 'namespace inner\npub fn changed() {}\n' > "$TMP/pkg/nested/a.blood"
python3 "$VERIFIER" --verify "$TMP/pkg" "$H1"

# Mutating outer file MUST fail verification.
printf 'namespace demo\npub fn hi() -> u64 { 2u64 }\n' > "$TMP/pkg/lib.blood"
if python3 "$VERIFIER" --verify "$TMP/pkg" "$H1" 2>/dev/null; then
    echo "Expected hash verification failure after mutating lib.blood" >&2
    exit 1
fi

# Symlinks inside package must be refused.
ln -s /etc/hosts "$TMP/pkg/evil_link"
if python3 "$VERIFIER" --compute "$TMP/pkg" 2>/dev/null; then
    echo "Expected symlink inside package to be rejected" >&2
    exit 1
fi
