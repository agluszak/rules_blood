#!/bin/sh
set -eu

BENCH_BIN="$1"
OUT="$("$BENCH_BIN")"
case "$OUT" in
    *bench_sum*) ;;
    *)
        echo "Expected bench_sum in benchmark output, got: $OUT" >&2
        exit 1
        ;;
esac
