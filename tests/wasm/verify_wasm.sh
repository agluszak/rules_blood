#!/bin/sh
set -eu

WASM_FILE="$1"

case "$WASM_FILE" in
    *.wasm) ;;
    *)
        echo "Expected .wasm output, got: $WASM_FILE" >&2
        exit 1
        ;;
esac

if [ ! -s "$WASM_FILE" ]; then
    echo "WASM file is missing or empty: $WASM_FILE" >&2
    exit 1
fi

# Verify the 8-byte WebAssembly binary preamble: \0asm (00 61 73 6d) + version 1 (01 00 00 00).
MAGIC="$(od -An -tx1 -N8 "$WASM_FILE" | tr -d ' \n')"
if [ "$MAGIC" != "0061736d01000000" ]; then
    echo "Invalid WASM magic/version header: got '$MAGIC', expected '0061736d01000000'" >&2
    exit 1
fi
