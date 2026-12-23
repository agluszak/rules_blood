#!/bin/sh
set -eu

OUT="$("$1")"
if [ "$OUT" != "HERMETIC_LLVM_THINLTO_OK=42" ]; then
    echo "Unexpected output: $OUT" >&2
    exit 1
fi
