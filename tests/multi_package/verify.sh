#!/bin/sh
set -eu
OUT=$("$1")
if [ "$OUT" != "result=42" ]; then
  echo "unexpected output: $OUT" >&2
  exit 1
fi
