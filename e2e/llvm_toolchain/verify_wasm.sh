#!/bin/sh
set -eu

WASM="$1"
MAGIC="$(od -An -tx1 -N8 "$WASM" | tr -d ' \n')"
if [ "$MAGIC" != "0061736d01000000" ]; then
    echo "Invalid WASM header: $MAGIC" >&2
    exit 1
fi
