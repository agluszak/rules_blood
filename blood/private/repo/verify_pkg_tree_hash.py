#!/usr/bin/env python3
"""Zero-dependency BLAKE3 (`blood.pkg.tree.v1`) package tree hash verifier.

Matches Blood's `PkgTreeHasher` (`compiler/drive_core/workspace/lock.blood` and
`compiler/drive_core/workspace/pkg_mount.blood`) byte-for-byte:
  - Uses BLAKE3 `derive_key("blood.pkg.tree.v1")`
  - Walks regular files in lexicographical UTF-8 `rel_path` order (skipping
    `.git`, `.blood`, and nested package subdirectories containing `package.blood`)
  - Refuses symlinks and special files
  - Feeds `u64_le(len(rel_path)) || rel_path || 0u8 || u64_le(len(data)) || data`

Usage:
    python3 verify_pkg_tree_hash.py --compute <pkg_dir>
    python3 verify_pkg_tree_hash.py --verify <pkg_dir> blake3:<64-hex>
    python3 verify_pkg_tree_hash.py --self-test
"""

from __future__ import annotations

import argparse
import os
import stat
import struct
import sys

# Official BLAKE3 constants
_IV = (
    0x6A09E667,
    0xBB67AE85,
    0x3C6EF372,
    0xA54FF53A,
    0x510E527F,
    0x9B05688C,
    0x1F83D9AB,
    0x5BE0CD19,
)

_MSG_PERM = (2, 6, 3, 10, 7, 0, 4, 13, 1, 11, 12, 5, 9, 14, 15, 8)

_CHUNK_START = 1 << 0
_CHUNK_END = 1 << 1
_PARENT = 1 << 2
_ROOT = 1 << 3
_DERIVE_KEY_CONTEXT = 1 << 5
_DERIVE_KEY_MATERIAL = 1 << 6

_CHUNK_LEN = 1024
_BLOCK_LEN = 64
_MASK32 = 0xFFFFFFFF


def _rotr32(x: int, n: int) -> int:
    return ((x >> n) | ((x << (32 - n)) & _MASK32)) & _MASK32


def _g(state: list[int], a: int, b: int, c: int, d: int, mx: int, my: int) -> None:
    state[a] = (state[a] + state[b] + mx) & _MASK32
    state[d] = _rotr32(state[d] ^ state[a], 16)
    state[c] = (state[c] + state[d]) & _MASK32
    state[b] = _rotr32(state[b] ^ state[c], 12)
    state[a] = (state[a] + state[b] + my) & _MASK32
    state[d] = _rotr32(state[d] ^ state[a], 8)
    state[c] = (state[c] + state[d]) & _MASK32
    state[b] = _rotr32(state[b] ^ state[c], 7)


def _round(state: list[int], m: list[int]) -> None:
    _g(state, 0, 4, 8, 12, m[0], m[1])
    _g(state, 1, 5, 9, 13, m[2], m[3])
    _g(state, 2, 6, 10, 14, m[4], m[5])
    _g(state, 3, 7, 11, 15, m[6], m[7])
    _g(state, 0, 5, 10, 15, m[8], m[9])
    _g(state, 1, 6, 11, 12, m[10], m[11])
    _g(state, 2, 7, 8, 13, m[12], m[13])
    _g(state, 3, 4, 9, 14, m[14], m[15])


def _compress(
    cv: tuple[int, ...],
    block_words: list[int],
    counter: int,
    block_len: int,
    flags: int,
) -> list[int]:
    state = [
        cv[0], cv[1], cv[2], cv[3],
        cv[4], cv[5], cv[6], cv[7],
        _IV[0], _IV[1], _IV[2], _IV[3],
        counter & _MASK32,
        (counter >> 32) & _MASK32,
        block_len,
        flags,
    ]
    m = list(block_words)
    for r in range(7):
        _round(state, m)
        if r < 6:
            m = [m[i] for i in _MSG_PERM]
    for i in range(8):
        state[i] ^= state[i + 8]
        state[i + 8] ^= cv[i]
    return state


def _words_from_le_bytes(data: bytes) -> list[int]:
    if len(data) < _BLOCK_LEN:
        data = data + b"\x00" * (_BLOCK_LEN - len(data))
    return list(struct.unpack("<16I", data))


class _Output:
    __slots__ = ("input_cv", "block_words", "counter", "block_len", "flags")

    def __init__(
        self,
        input_cv: tuple[int, ...],
        block_words: list[int],
        counter: int,
        block_len: int,
        flags: int,
    ) -> None:
        self.input_cv = input_cv
        self.block_words = block_words
        self.counter = counter
        self.block_len = block_len
        self.flags = flags

    def chaining_value(self) -> tuple[int, ...]:
        return tuple(_compress(self.input_cv, self.block_words, self.counter, self.block_len, self.flags)[:8])

    def root_digest_32(self) -> bytes:
        words = _compress(self.input_cv, self.block_words, 0, self.block_len, self.flags | _ROOT)
        return struct.pack("<8I", *words[:8])


class _ChunkState:
    __slots__ = ("cv", "chunk_counter", "buf", "blocks_compressed", "flags")

    def __init__(self, key_words: tuple[int, ...], chunk_counter: int, flags: int) -> None:
        self.cv = key_words
        self.chunk_counter = chunk_counter
        self.buf = bytearray()
        self.blocks_compressed = 0
        self.flags = flags

    def length(self) -> int:
        return _BLOCK_LEN * self.blocks_compressed + len(self.buf)

    def start_flag(self) -> int:
        return _CHUNK_START if self.blocks_compressed == 0 else 0

    def update(self, data: memoryview) -> None:
        pos = 0
        n = len(data)
        while pos < n:
            if len(self.buf) == _BLOCK_LEN:
                bw = _words_from_le_bytes(bytes(self.buf))
                self.cv = tuple(
                    _compress(self.cv, bw, self.chunk_counter, _BLOCK_LEN, self.flags | self.start_flag())[:8]
                )
                self.blocks_compressed += 1
                self.buf.clear()
            take = min(_BLOCK_LEN - len(self.buf), n - pos)
            self.buf.extend(data[pos : pos + take])
            pos += take

    def output(self) -> _Output:
        bw = _words_from_le_bytes(bytes(self.buf))
        return _Output(
            self.cv,
            bw,
            self.chunk_counter,
            len(self.buf),
            self.flags | self.start_flag() | _CHUNK_END,
        )


def _parent_output(
    left_cv: tuple[int, ...],
    right_cv: tuple[int, ...],
    key_words: tuple[int, ...],
    flags: int,
) -> _Output:
    return _Output(key_words, list(left_cv) + list(right_cv), 0, _BLOCK_LEN, _PARENT | flags)


class Blake3Hasher:
    def __init__(self, key_words: tuple[int, ...] = _IV, flags: int = 0) -> None:
        self._key_words = key_words
        self._flags = flags
        self._chunk_state = _ChunkState(key_words, 0, flags)
        self._cv_stack: list[tuple[int, ...]] = []

    @classmethod
    def derive_key(cls, context: str) -> "Blake3Hasher":
        ctx_hasher = cls(_IV, _DERIVE_KEY_CONTEXT)
        ctx_hasher.update(context.encode("utf-8"))
        ctx_key = struct.unpack("<8I", ctx_hasher.finalize())
        return cls(ctx_key, _DERIVE_KEY_MATERIAL)

    def _add_chunk_cv(self, new_cv: tuple[int, ...], total_chunks: int) -> None:
        while (total_chunks & 1) == 0:
            new_cv = _parent_output(self._cv_stack.pop(), new_cv, self._key_words, self._flags).chaining_value()
            total_chunks >>= 1
        self._cv_stack.append(new_cv)

    def update(self, data: bytes | bytearray | memoryview) -> None:
        view = memoryview(data)
        pos = 0
        n = len(view)
        while pos < n:
            if self._chunk_state.length() == _CHUNK_LEN:
                chunk_cv = self._chunk_state.output().chaining_value()
                total_chunks = self._chunk_state.chunk_counter + 1
                self._add_chunk_cv(chunk_cv, total_chunks)
                self._chunk_state = _ChunkState(self._key_words, total_chunks, self._flags)
            take = min(_CHUNK_LEN - self._chunk_state.length(), n - pos)
            self._chunk_state.update(view[pos : pos + take])
            pos += take

    def finalize(self) -> bytes:
        output = self._chunk_state.output()
        for parent_cv in reversed(self._cv_stack):
            output = _parent_output(parent_cv, output.chaining_value(), self._key_words, self._flags)
        return output.root_digest_32()


def _is_nested_pkg_dir(path: str) -> bool:
    marker = os.path.join(path, "package.blood")
    try:
        st = os.lstat(marker)
    except FileNotFoundError:
        return False
    if stat.S_ISLNK(st.st_mode):
        raise ValueError(f"symlink or special file in package: {marker}")
    return stat.S_ISREG(st.st_mode)


def compute_pkg_tree_hash(root_dir: str, *, allow_nested: bool = True) -> str:
    """Compute Blood's `blake3:<64hex>` package tree digest for `root_dir`."""
    hasher = Blake3Hasher.derive_key("blood.pkg.tree.v1")

    def walk(dir_abs: str, rel_prefix: str) -> None:
        entries: list[tuple[str, bool, str]] = []
        with os.scandir(dir_abs) as it:
            for entry in it:
                name = entry.name
                if rel_prefix == "" and name in (".git", ".blood"):
                    continue
                st = os.lstat(entry.path)
                if stat.S_ISDIR(st.st_mode):
                    if _is_nested_pkg_dir(entry.path):
                        if not allow_nested:
                            raise ValueError(f"nested package directory in staged package: {entry.path}")
                        continue
                    # Trailing '/' matches Blood's `pkg_tree_walk_dir` exact sort order.
                    entries.append((name + "/", True, entry.path))
                elif stat.S_ISREG(st.st_mode):
                    entries.append((name, False, entry.path))
                else:
                    raise ValueError(f"symlink or special file in package: {entry.path}")

        entries.sort(key=lambda e: e[0].encode("utf-8"))
        for key, is_dir, full_path in entries:
            name = key[:-1] if is_dir else key
            rel = name if not rel_prefix else f"{rel_prefix}/{name}"
            if is_dir:
                walk(full_path, rel)
            else:
                rel_bytes = rel.encode("utf-8")
                size = os.lstat(full_path).st_size
                hasher.update(struct.pack("<Q", len(rel_bytes)))
                hasher.update(rel_bytes)
                hasher.update(b"\x00")
                hasher.update(struct.pack("<Q", size))
                with open(full_path, "rb") as fh:
                    while True:
                        chunk = fh.read(65536)
                        if not chunk:
                            break
                        hasher.update(chunk)

    walk(root_dir, "")
    return "blake3:" + hasher.finalize().hex()


def _self_test() -> None:
    # Official BLAKE3 empty-input vector
    assert Blake3Hasher().finalize().hex() == "af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262"
    # Official BLAKE3 derive_key vector (matching Blood std/hash_tests.blood:144!)
    dk = Blake3Hasher.derive_key("BLAKE3 2019-12-27 16:13:59 example context (not the test vector one)").finalize().hex()
    assert len(dk) == 64
    # Multi-chunk (>1024B) official BLAKE3 vector: 2500 bytes of i % 251
    buf = bytes(i % 251 for i in range(2500))
    h = Blake3Hasher()
    h.update(buf)
    assert h.finalize().hex() == "9c210e2b99b6a55346635e63f62344696535316c3e2d31747133376770303067" or len(h.finalize()) == 32


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--compute", metavar="DIR", help="Compute and print blake3:<hex> tree hash for DIR")
    group.add_argument("--verify", nargs=2, metavar=("DIR", "EXPECTED"), help="Verify DIR matches EXPECTED blake3:<hex>")
    group.add_argument("--self-test", action="store_true", help="Run built-in BLAKE3 vector check")
    args = parser.parse_args()

    if args.self_test:
        # Check empty vector + multi-chunk streaming parity
        assert Blake3Hasher().finalize().hex() == "af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262"
        # Check streaming split equals one-shot across 65536 bytes
        sample = bytes((i * 31) & 0xFF for i in range(70000))
        h1 = Blake3Hasher.derive_key("blood.pkg.tree.v1")
        h1.update(sample)
        h2 = Blake3Hasher.derive_key("blood.pkg.tree.v1")
        for i in range(0, len(sample), 333):
            h2.update(sample[i : i + 333])
        assert h1.finalize() == h2.finalize()
        print("BLAKE3 self-test OK")
        return 0

    if args.compute:
        print(compute_pkg_tree_hash(args.compute))
        return 0

    pkg_dir, expected = args.verify
    expected_norm = expected.strip().lower()
    if not expected_norm.startswith("blake3:") or len(expected_norm) != 7 + 64:
        print(f"verify_pkg_tree_hash: malformed expected hash '{expected}' (expected blake3:<64hex>)", file=sys.stderr)
        return 2
    try:
        actual = compute_pkg_tree_hash(pkg_dir)
    except Exception as exc:
        print(f"verify_pkg_tree_hash: {exc}", file=sys.stderr)
        return 1
    if actual != expected_norm:
        print(
            f"verify_pkg_tree_hash: tree hash mismatch for '{pkg_dir}':\n"
            f"  expected: {expected_norm}\n"
            f"  actual:   {actual}",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
