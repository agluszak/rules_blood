#!/bin/sh
set -eu
BIN="$1"
OUT=$("$BIN")
if [ "$OUT" != "hello from blood: 42" ]; then
  echo "unexpected output: $OUT" >&2
  exit 1
fi
