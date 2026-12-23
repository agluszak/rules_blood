#!/bin/sh
set -eu

GREETER_BIN="$1"
BANNER_RLOC="$2"

OUT="$(BANNER_RLOC="$BANNER_RLOC" "$GREETER_BIN")"
case "$OUT" in
    *"sum=42 banner=Hello from external rules_blood consumer!"*) ;;
    *)
        echo "Unexpected greeter output: $OUT" >&2
        exit 1
        ;;
esac
