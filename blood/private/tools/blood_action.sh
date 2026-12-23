#!/bin/sh
# Hermetic Bazel action wrapper for invoking the Blood compiler.
#
# Stages Blood workspace files as regular files (dereferencing Bazel sandbox
# symlinks so Blood's O_NOFOLLOW checkout checks succeed), isolates HOME /
# XDG cache / Blood DB into an action-local temporary directory, and invokes
# `blood` offline with the configured toolchain and target settings.
set -eu

EXECROOT=$(pwd -P)
WORK=""

cleanup() {
  rc=$?
  if [ -n "$WORK" ] && [ -d "$WORK" ]; then
    chmod -R u+w "$WORK" 2>/dev/null || true
    rm -rf -- "$WORK" 2>/dev/null || true
  fi
  exit "$rc"
}
trap cleanup EXIT

abs_path() {
  case "$1" in
    "") printf '%s' "" ;;
    /*) printf '%s' "$1" ;;
    *) printf '%s/%s' "$EXECROOT" "$1" ;;
  esac
}

BLOOD=""
STD_STORE=""
MANIFEST=""
OUT=""
HEADER_OUT=""
MARKER_OUT=""
PGO_PROFILE=""
IS_IR=0
BLOOD_CC_ARG=""
BLOOD_WASM_LD_ARG=""
BLOOD_LD_ARG=""
BLOOD_CPU_ARG=""
BLOOD_MUSL_SYSROOT_ARG=""

while [ $# -gt 0 ]; do
  case "$1" in
    --blood) BLOOD=$2; shift 2 ;;
    --std-store) STD_STORE=$2; shift 2 ;;
    --manifest) MANIFEST=$2; shift 2 ;;
    --out) OUT=$2; shift 2 ;;
    --header-out) HEADER_OUT=$2; shift 2 ;;
    --marker-out) MARKER_OUT=$2; shift 2 ;;
    --pgo-profile) PGO_PROFILE=$2; shift 2 ;;
    --is-ir) IS_IR=1; shift ;;
    --cc) BLOOD_CC_ARG=$2; shift 2 ;;
    --wasm-ld) BLOOD_WASM_LD_ARG=$2; shift 2 ;;
    --ld) BLOOD_LD_ARG=$2; shift 2 ;;
    --cpu) BLOOD_CPU_ARG=$2; shift 2 ;;
    --musl-sysroot) BLOOD_MUSL_SYSROOT_ARG=$2; shift 2 ;;
    --) shift; break ;;
    *) echo "rules_blood: unknown runner option: $1" >&2; exit 2 ;;
  esac
done

[ -n "$BLOOD" ] || { echo "rules_blood: --blood is required" >&2; exit 2; }
[ -n "$STD_STORE" ] || { echo "rules_blood: --std-store is required" >&2; exit 2; }
[ -n "$MANIFEST" ] || { echo "rules_blood: --manifest is required" >&2; exit 2; }

BLOOD_ABS=$(abs_path "$BLOOD")
STD_STORE_ABS=$(abs_path "$STD_STORE")
MANIFEST_ABS=$(abs_path "$MANIFEST")
OUT_ABS=$(abs_path "$OUT")
HEADER_OUT_ABS=$(abs_path "$HEADER_OUT")
MARKER_OUT_ABS=$(abs_path "$MARKER_OUT")
PGO_PROFILE_ABS=$(abs_path "$PGO_PROFILE")

WORK=$(mktemp -d "${TMPDIR:-/tmp}/rules_blood.XXXXXX")
mkdir -p -- "$WORK/ws" "$WORK/db" "$WORK/home" "$WORK/xdg_cache" "$WORK/xdg_state" "$WORK/tmp"

TAB=$(printf '\t')
while IFS="$TAB" read -r src dst; do
  [ -n "$src" ] || continue
  src_abs=$(abs_path "$src")
  dst_full="$WORK/ws/$dst"
  dst_dir=$(dirname -- "$dst_full")
  mkdir -p -- "$dst_dir"
  cp -L -- "$src_abs" "$dst_full"
done < "$MANIFEST_ABS"

if [ -n "$OUT_ABS" ]; then
  out_parent=$(dirname -- "$OUT_ABS")
  mkdir -p -- "$out_parent"
  if [ "$IS_IR" -eq 1 ]; then
    rm -rf -- "$OUT_ABS"
  fi
fi

if [ -n "$HEADER_OUT_ABS" ]; then
  mkdir -p -- "$(dirname -- "$HEADER_OUT_ABS")"
fi

if [ -n "$MARKER_OUT_ABS" ]; then
  mkdir -p -- "$(dirname -- "$MARKER_OUT_ABS")"
fi

export PATH="${PATH:-/usr/bin:/bin}"
export HOME="$WORK/home"
export XDG_CACHE_HOME="$WORK/xdg_cache"
export XDG_STATE_HOME="$WORK/xdg_state"
export TMPDIR="$WORK/tmp"
export BLOOD_TOOLCHAIN=local
export BLOOD_TOOLCHAIN_AUTO=0
export BLOOD_OFFLINE=1
export BLOOD_CALLS=off
export BLOOD_STD_STORE="$STD_STORE_ABS"

if [ -n "$BLOOD_CC_ARG" ]; then
  export BLOOD_CC=$(abs_path "$BLOOD_CC_ARG")
  export PATH="$(dirname -- "$BLOOD_CC"):$PATH"
fi
if [ -n "$BLOOD_WASM_LD_ARG" ]; then
  export BLOOD_WASM_LD=$(abs_path "$BLOOD_WASM_LD_ARG")
  export PATH="$(dirname -- "$BLOOD_WASM_LD"):$PATH"
fi
if [ -n "$BLOOD_LD_ARG" ]; then
  export BLOOD_LD=$(abs_path "$BLOOD_LD_ARG")
  export PATH="$(dirname -- "$BLOOD_LD"):$PATH"
  LD_BASE=$(basename -- "$BLOOD_LD")
  case "$LD_BASE" in
    ld.lld|ld.lld-*|lld|lld-*)
      mkdir -p -- "$WORK/bin"
      ln -sf -- "$BLOOD_LD" "$WORK/bin/ld.lld-23"
      ln -sf -- "$BLOOD_LD" "$WORK/bin/ld.lld"
      export PATH="$WORK/bin:$PATH"
      export COMPILER_PATH="$WORK/bin${COMPILER_PATH:+:$COMPILER_PATH}"
      ;;
  esac
fi
if [ -n "$BLOOD_CPU_ARG" ]; then
  export BLOOD_CPU="$BLOOD_CPU_ARG"
fi
if [ -n "$BLOOD_MUSL_SYSROOT_ARG" ]; then
  export BLOOD_MUSL_SYSROOT=$(abs_path "$BLOOD_MUSL_SYSROOT_ARG")
fi

# Append output flags after the blood subcommand arguments.
if [ -n "$HEADER_OUT_ABS" ]; then
  set -- "$@" --emit-header "$HEADER_OUT_ABS"
fi
if [ -n "$OUT_ABS" ]; then
  set -- "$@" -o "$OUT_ABS"
fi

cd -- "$WORK/ws"
rc=0
"$BLOOD_ABS" --db "$WORK/db" "$@" >"$WORK/blood.log" 2>&1 || rc=$?
if [ "$rc" -ne 0 ]; then
  cat "$WORK/blood.log" >&2
  exit "$rc"
fi

if [ -n "$MARKER_OUT_ABS" ]; then
  printf 'ok\n' > "$MARKER_OUT_ABS"
fi
