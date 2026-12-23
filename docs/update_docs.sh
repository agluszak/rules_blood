#!/bin/sh
set -eu

if [ -z "${BUILD_WORKSPACE_DIRECTORY:-}" ]; then
    echo "Run this script via: bazelisk run //docs:update" >&2
    exit 1
fi

OUT_DIR="$BUILD_WORKSPACE_DIRECTORY/docs"
mkdir -p "$OUT_DIR"

for pair in "$@"; do
    name="${pair%%=*}"
    src="${pair#*=}"
    cp -f "$src" "$OUT_DIR/$name.md"
    chmod 644 "$OUT_DIR/$name.md"
    echo "Updated docs/$name.md"
done
