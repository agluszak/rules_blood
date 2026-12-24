#!/usr/bin/env bash
# Parameterized runner for `rules_bazel_integration_test` suites.
#
# Expects `BIT_BAZEL_BINARY`, `BIT_WORKSPACE_DIR`, and `E2E_SUITE` to be set.
# Stages a writable, symlink-dereferenced copy of the parent `rules_blood` tree
# and target workspace inside `$TEST_TMPDIR`, invokes the pinned Bazel binary
# with an isolated `--output_user_root`, and shuts down nested Bazel servers
# cleanly on exit.
set -euo pipefail

SUITE="${E2E_SUITE:?E2E_SUITE must be set}"
BAZEL_BIN="${BIT_BAZEL_BINARY:?BIT_BAZEL_BINARY must be set}"
WORKSPACE_SRC="${BIT_WORKSPACE_DIR:?BIT_WORKSPACE_DIR must be set}"

WORK="$(mktemp -d "${TEST_TMPDIR:-/tmp}/rules_blood_bit.XXXXXX")"
OU_MAIN="$WORK/ou_main"
OU_EXTRA=""
WORKSPACE_MAIN=""
WORKSPACE_EXTRA=""

BAZELISK_CANDIDATE="${BAZELISK_HOME:-${HOME:-}/.cache/bazelisk}"
BAZELISK_CACHE="$WORK/bazelisk_home"
if [ -n "$BAZELISK_CANDIDATE" ] \
  && mkdir -p "$BAZELISK_CANDIDATE" 2>/dev/null \
  && touch "$BAZELISK_CANDIDATE/.writable_$$" 2>/dev/null; then
  rm -f "$BAZELISK_CANDIDATE/.writable_$$" 2>/dev/null || true
  BAZELISK_CACHE="$BAZELISK_CANDIDATE"
else
  mkdir -p "$BAZELISK_CACHE"
fi

run_bazel_in() {
  local ws="$1"
  local ou="$2"
  shift 2
  (
    cd "$ws"
    env \
      -u TEST_SRCDIR \
      -u TEST_TMPDIR \
      -u TEST_UNDECLARED_OUTPUTS_DIR \
      -u TEST_WORKSPACE \
      -u XML_OUTPUT_FILE \
      -u BAZEL_TEST \
      -u BAZEL_TEST_FILTER \
      BAZELISK_HOME="$BAZELISK_CACHE" \
      "$BAZEL_BIN" --output_user_root="$ou" "$@"
  )
}

cleanup() {
  local rc=$?
  if [ -n "$WORKSPACE_MAIN" ] && [ -d "$WORKSPACE_MAIN" ]; then
    run_bazel_in "$WORKSPACE_MAIN" "$OU_MAIN" shutdown >/dev/null 2>&1 || true
  fi
  if [ -n "$WORKSPACE_EXTRA" ] && [ -d "$WORKSPACE_EXTRA" ] && [ -n "$OU_EXTRA" ]; then
    run_bazel_in "$WORKSPACE_EXTRA" "$OU_EXTRA" shutdown >/dev/null 2>&1 || true
  fi
  chmod -R u+w "$WORK" 2>/dev/null || true
  rm -rf "$WORK" 2>/dev/null || true
  exit "$rc"
}
trap cleanup EXIT

# Reuse an explicit CI repository cache (RULES_BLOOD_REPO_CACHE) or the host's
# default Bazel repository cache when writable so Blood toolchains, LLVM, Go
# SDK, and BCR modules are not re-downloaded on every test invocation.
HOST_REPO_CACHE="${RULES_BLOOD_REPO_CACHE:-${HOME:-}/.cache/bazel/_bazel_$(id -un 2>/dev/null || printf '%s' "${USER:-user}")/cache/repos/v1}"
REPO_CACHE="$WORK/repo_cache"
if [ -n "$HOST_REPO_CACHE" ] \
  && mkdir -p "$HOST_REPO_CACHE" 2>/dev/null \
  && touch "$HOST_REPO_CACHE/.writable_$$" 2>/dev/null; then
  rm -f "$HOST_REPO_CACHE/.writable_$$" 2>/dev/null || true
  REPO_CACHE="$HOST_REPO_CACHE"
else
  mkdir -p "$REPO_CACHE"
fi

COMMON_FLAGS=(
  "--repository_cache=$REPO_CACHE"
  "--test_output=errors"
  "--verbose_failures"
)

# Determine parent repository root inside the runfiles tree without dereferencing
# `pwd -P` (runfiles symlinks are siblings relative to the runfiles root).
case "$SUITE" in
  gazelle_plugin)
    SRC_ROOT="$(dirname "$WORKSPACE_SRC")"
    WS_REL="gazelle"
    ;;
  smoke|llvm_toolchain|gazelle|cli_matrix)
    SRC_ROOT="$(dirname "$(dirname "$WORKSPACE_SRC")")"
    WS_REL="e2e/$SUITE"
    ;;
  *)
    echo "Unknown E2E_SUITE: $SUITE" >&2
    exit 2
    ;;
esac

REPO_COPY="$WORK/repo"
mkdir -p "$REPO_COPY"

copy_if_exists() {
  local rel="$1"
  if [ -e "$SRC_ROOT/$rel" ]; then
    mkdir -p "$REPO_COPY/$(dirname "$rel")"
    cp -RL "$SRC_ROOT/$rel" "$REPO_COPY/$rel"
  fi
}

# Stage rules_blood root files (when present) and the target workspace.
for top in .bazelversion BUILD.bazel LICENSE MODULE.bazel README.md blood; do
  copy_if_exists "$top"
done
if [ "$SUITE" = "gazelle" ] || [ "$SUITE" = "gazelle_plugin" ]; then
  copy_if_exists "gazelle"
fi
if [ "$WS_REL" != "gazelle" ]; then
  copy_if_exists "$WS_REL"
fi
chmod -R u+w "$REPO_COPY"

WORKSPACE_MAIN="$REPO_COPY/$WS_REL"

run_main() {
  run_bazel_in "$WORKSPACE_MAIN" "$OU_MAIN" "$@"
}

case "$SUITE" in
  smoke)
    run_main test "${COMMON_FLAGS[@]}" //...
    run_main test "${COMMON_FLAGS[@]}" --@rules_blood//blood/settings:use_worker=true //...
    run_main build "${COMMON_FLAGS[@]}" @blood_host_toolchain//:toolchain
    ;;

  llvm_toolchain)
    run_main test "${COMMON_FLAGS[@]}" //...
    run_main test "${COMMON_FLAGS[@]}" --@rules_blood//blood/settings:runner=blood //...
    ;;

  gazelle)
    if [ -e "$WORKSPACE_MAIN/pkg/calc/BUILD.bazel" ] || [ -e "$WORKSPACE_MAIN/pkg/app/BUILD.bazel" ]; then
      echo "Expected pkg/*/BUILD.bazel to not exist prior to running Gazelle" >&2
      exit 1
    fi
    run_main run "${COMMON_FLAGS[@]}" //:gazelle
    test -f "$WORKSPACE_MAIN/pkg/calc/BUILD.bazel"
    test -f "$WORKSPACE_MAIN/pkg/app/BUILD.bazel"
    # Verify Gazelle v2 default lazy indexing (`# gazelle:blood_search pkg`) resolves //pkg/calc
    # even when targeting only the pkg/app subdirectory.
    rm -f "$WORKSPACE_MAIN/pkg/app/BUILD.bazel"
    run_main run "${COMMON_FLAGS[@]}" //:gazelle -- pkg/app
    test -f "$WORKSPACE_MAIN/pkg/app/BUILD.bazel"
    grep -q 'blood_library(' "$WORKSPACE_MAIN/pkg/calc/BUILD.bazel"
    grep -q 'blood_bench(' "$WORKSPACE_MAIN/pkg/calc/BUILD.bazel"
    grep -q '"//pkg/calc"' "$WORKSPACE_MAIN/pkg/app/BUILD.bazel"
    grep -q '"@blood_packages//:csv"' "$WORKSPACE_MAIN/pkg/app/BUILD.bazel"
    run_main test "${COMMON_FLAGS[@]}" //...
    app_out="$(run_main run "${COMMON_FLAGS[@]}" //pkg/app:app)"
    echo "$app_out"
    printf '%s\n' "$app_out" | grep -q 'GAZELLE_APP_OK=42'
    ;;

  cli_matrix)
    run_main test "${COMMON_FLAGS[@]}" //...

    bench_out="$(run_main run "${COMMON_FLAGS[@]}" //:demo_bench -- --json)"
    echo "$bench_out"
    printf '%s\n' "$bench_out" | grep -q '"ok":true'
    printf '%s\n' "$bench_out" | grep -q 'cli_demo.bench_square'

    pinned_out="$(run_main run "${COMMON_FLAGS[@]}" --@blood_toolchains//:version=0.0.22 //:demo)"
    echo "$pinned_out"
    printf '%s\n' "$pinned_out" | grep -q 'SQUARE=36'

    run_main build "${COMMON_FLAGS[@]}" --@rules_blood//blood/settings:runner=blood //:demo

    # Negative check: pure caps = [] binary calling Stdio must fail compilation.
    bad_log="$WORK/bad_caps.log"
    if run_main build "${COMMON_FLAGS[@]}" //:bad_caps_bin >"$bad_log" 2>&1; then
      cat "$bad_log" >&2
      echo "Expected //:bad_caps_bin to fail capability checking, but it succeeded!" >&2
      exit 1
    fi
    grep -q 'Stdio' "$bad_log"

    # Non-GitHub `file://` Git fallback + blake3: tree-hash verification + tamper rejection.
    GIT_ORIGIN="$WORK/git_origin"
    mkdir -p "$GIT_ORIGIN/greet_git"
    cat >"$GIT_ORIGIN/greet_git/package.blood" <<'EOF'
Package {
    name: "greet_git"
    version: "0.1.0"
    caps: []
}
EOF
    cat >"$GIT_ORIGIN/greet_git/greet.blood" <<'EOF'
namespace greet_git

pub fn answer() -> i64 { 1337 }
EOF
    (
      cd "$GIT_ORIGIN"
      git init -q
      git config user.email "test@example.com"
      git config user.name "Rules Blood Test"
      git add .
      git commit -q -m "initial greet_git package"
    )
    GIT_REV="$(git -C "$GIT_ORIGIN" rev-parse HEAD)"
    TREE_HASH="$(python3 "$REPO_COPY/blood/private/repo/verify_pkg_tree_hash.py" --compute "$GIT_ORIGIN/greet_git")"
    echo "Computed non-GitHub git package tree hash: $TREE_HASH"

    WORKSPACE_EXTRA="$WORK/git_lock_ws"
    OU_EXTRA="$WORK/ou_extra"
    mkdir -p "$WORKSPACE_EXTRA"
    cat >"$WORKSPACE_EXTRA/MODULE.bazel" <<EOF
module(
    name = "git_lock_verify_e2e",
    version = "0.0.0",
)

bazel_dep(name = "rules_blood", version = "0.0.0")
local_path_override(
    module_name = "rules_blood",
    path = "$REPO_COPY",
)

blood = use_extension("@rules_blood//blood:extensions.bzl", "blood")
blood.toolchain(default = True, version = "0.0.22")
use_repo(blood, "blood_toolchains")
register_toolchains("@blood_toolchains//:all")

blood_packages = use_extension("@rules_blood//blood:packages.bzl", "blood_packages")
blood_packages.from_lock(
    name = "git_deps",
    lock = "//:package.lock",
)
use_repo(blood_packages, "git_deps")
EOF
    cat >"$WORKSPACE_EXTRA/package.lock" <<EOF
Lock {
    schema_version: 1
    deps: [
        LockedDep {
            name: "greet_git"
            url: "file://$GIT_ORIGIN"
            version: "0.1.0"
            rev: "$GIT_REV"
            commit: "$GIT_REV"
            hash: "$TREE_HASH"
            path: "greet_git"
            deps: []
            caps: []
            allow_ffi: false
        }
    ]
}
EOF
    cat >"$WORKSPACE_EXTRA/BUILD.bazel" <<'EOF'
load("@rules_blood//blood:defs.bzl", "blood_test")

exports_files(["package.lock"])

blood_test(
    name = "git_pkg_test",
    package_name = "git_consumer",
    size = "small",
    srcs = ["main_tests.blood"],
    deps = ["@git_deps//:greet_git"],
)
EOF
    cat >"$WORKSPACE_EXTRA/main_tests.blood" <<'EOF'
namespace git_consumer

test "git fetched package works and verified blake3 hash" {
    assert(greet_git.answer() == 1337)
}
EOF
    run_bazel_in "$WORKSPACE_EXTRA" "$OU_EXTRA" test "${COMMON_FLAGS[@]}" //...

    # Tamper the blake3: tree hash and verify Bazel rejects the repository fetch!
    cat >"$WORKSPACE_EXTRA/package.lock" <<EOF
Lock {
    schema_version: 1
    deps: [
        LockedDep {
            name: "greet_git"
            url: "file://$GIT_ORIGIN"
            version: "0.1.0"
            rev: "$GIT_REV"
            commit: "$GIT_REV"
            hash: "blake3:0000000000000000000000000000000000000000000000000000000000000000"
            path: "greet_git"
            deps: []
            caps: []
            allow_ffi: false
        }
    ]
}
EOF
    tamper_log="$WORK/tamper.log"
    if run_bazel_in "$WORKSPACE_EXTRA" "$OU_EXTRA" build "${COMMON_FLAGS[@]}" @git_deps//:greet_git >"$tamper_log" 2>&1; then
      cat "$tamper_log" >&2
      echo "Expected tampered blake3 hash to fail repository fetch, but it succeeded!" >&2
      exit 1
    fi
    grep -qi 'tree hash mismatch' "$tamper_log"
    ;;

  gazelle_plugin)
    run_main test "${COMMON_FLAGS[@]}" //...
    run_main build "${COMMON_FLAGS[@]}" //:gazelle_bin
    ;;
esac
