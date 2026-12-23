#!/bin/sh
set -eu

HOST_BIN="$1"
PLUGIN_LIB="$2"
STATE_ABI="$3"

OUT="$("$HOST_BIN" "$PLUGIN_LIB")"
if [ "$OUT" != "LIVE_DYLIB_OK" ]; then
    echo "Unexpected host output: $OUT" >&2
    exit 1
fi

if [ ! -f "$STATE_ABI" ]; then
    echo "Missing state ABI sidecar: $STATE_ABI" >&2
    exit 1
fi

if ! grep -q '"schema":"blood.hot_state_abi.v3"' "$STATE_ABI"; then
    echo "Unexpected state ABI contents: $(cat "$STATE_ABI")" >&2
    exit 1
fi
