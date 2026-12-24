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
from array import array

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

# State indices that each of the 8 mixing steps of a round works on.
_MIX = (
    (0, 4, 8, 12),
    (1, 5, 9, 13),
    (2, 6, 10, 14),
    (3, 7, 11, 15),
    (0, 5, 10, 15),
    (1, 6, 11, 12),
    (2, 7, 8, 13),
    (3, 4, 9, 14),
)

_CHUNK_START = 1 << 0
_CHUNK_END = 1 << 1
_PARENT = 1 << 2
_ROOT = 1 << 3
_DERIVE_KEY_CONTEXT = 1 << 5
_DERIVE_KEY_MATERIAL = 1 << 6

_CHUNK_LEN = 1024
_BLOCK_LEN = 64
_LANES = 1024

# Python is too slow to hash block by block, so equal steps of many blocks run at once. A "wide" word
# is one integer that holds a 32-bit word of each block, 64 bits apart, so that sums and shifts never
# reach the next one. `ones` has the value 1 in each place: `ones * x` is `x` for every block.


def _ones(lanes: int) -> int:
    return int.from_bytes(b"\x01\0\0\0\0\0\0\0" * lanes, "little")


def _pack(words: array[int]) -> int:
    wide = array("Q", words)
    if sys.byteorder == "big":
        wide.byteswap()
    return int.from_bytes(wide.tobytes(), "little")


def _unpack(wide: int, lanes: int) -> array[int]:
    words = array("Q", wide.to_bytes(8 * lanes, "little"))
    if sys.byteorder == "big":
        words.byteswap()
    return words


def _compress(cv: list[int], m: list[int], counter: int, block_len: int, flags: int, ones: int) -> list[int]:
    """Compress one block in every lane. `cv`, `m` and `counter` are wide words."""
    mask = ones * 0xFFFFFFFF
    v = [*cv, *(ones * iv for iv in _IV[:4]), counter & mask, counter >> 32 & mask, ones * block_len, ones * flags]
    for _ in range(7):
        for i, (ia, ib, ic, id_) in enumerate(_MIX):
            a, b, c, d = v[ia], v[ib], v[ic], v[id_]
            a = a + b + m[2 * i] & mask
            d ^= a
            d = (d >> 16 | d << 16) & mask
            c = c + d & mask
            b ^= c
            b = (b >> 12 | b << 20) & mask
            a = a + b + m[2 * i + 1] & mask
            d ^= a
            d = (d >> 8 | d << 24) & mask
            c = c + d & mask
            b ^= c
            b = (b >> 7 | b << 25) & mask
            v[ia], v[ib], v[ic], v[id_] = a, b, c, d
        m = [m[i] for i in _MSG_PERM]
    return [v[i] ^ v[i + 8] for i in range(8)]


def _hash_chunks(data: memoryview, first: int, key: tuple[int, ...], flags: int, last_flags: int) -> list[array[int]]:
    """Chaining values of chunks of equal length, numbered from `first`: 8 arrays with a word of each chunk.

    `last_flags` are additional flags for the last block of a chunk. Only a single chunk may be
    shorter than `_CHUNK_LEN`.
    """
    lanes = max(1, len(data) // _CHUNK_LEN)
    size = len(data) // lanes
    blocks = max(1, -(-size // _BLOCK_LEN))
    words = array("I", bytes(data) + bytes(lanes * blocks * _BLOCK_LEN - len(data)))
    if sys.byteorder == "big":
        words.byteswap()
    ones = _ones(lanes)
    counter = _pack(array("Q", range(first, first + lanes)))
    cv = [ones * word for word in key]
    for block in range(blocks):
        block_flags = flags
        block_len = _BLOCK_LEN
        if block == 0:
            block_flags |= _CHUNK_START
        if block == blocks - 1:
            block_flags |= _CHUNK_END | last_flags
            block_len = size - block * _BLOCK_LEN
        m = [_pack(words[16 * block + i :: 16 * blocks]) for i in range(16)]
        cv = _compress(cv, m, counter, block_len, block_flags, ones)
    return [_unpack(word, lanes) for word in cv]


def _blake3(data: bytes | bytearray, key: tuple[int, ...] = _IV, flags: int = 0) -> bytes:
    view = memoryview(data)
    # The last chunk can be shorter, so it goes separately.
    full = max(0, len(view) - 1) // _CHUNK_LEN
    level = [array("Q") for _ in range(8)]
    for first in range(0, full, _LANES):
        end = min(first + _LANES, full)
        for words, new in zip(level, _hash_chunks(view[first * _CHUNK_LEN : end * _CHUNK_LEN], first, key, flags, 0)):
            words.extend(new)
    last = _hash_chunks(view[full * _CHUNK_LEN :], full, key, flags, 0 if full else _ROOT)
    for words, new in zip(level, last):
        words.extend(new)
    # Join neighbours until one is left. An odd one at the end moves up unchanged.
    while (count := len(level[0])) > 1:
        lanes = count // 2
        ones = _ones(lanes)
        m = [_pack(words[side : 2 * lanes : 2]) for side in (0, 1) for words in level]
        parent_flags = flags | _PARENT | (_ROOT if count == 2 else 0)
        parents = _compress([ones * word for word in key], m, 0, _BLOCK_LEN, parent_flags, ones)
        level = [_unpack(wide, lanes) + words[2 * lanes :] for wide, words in zip(parents, level)]
    return struct.pack("<8I", *(words[0] for words in level))


def _derive_key(context: str, material: bytes | bytearray) -> bytes:
    key = struct.unpack("<8I", _blake3(context.encode("utf-8"), flags=_DERIVE_KEY_CONTEXT))
    return _blake3(material, key, _DERIVE_KEY_MATERIAL)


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
    stream = bytearray()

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
                with open(full_path, "rb") as fh:
                    content = fh.read()
                stream.extend(struct.pack("<Q", len(rel_bytes)))
                stream.extend(rel_bytes)
                stream.extend(b"\x00")
                stream.extend(struct.pack("<Q", len(content)))
                stream.extend(content)

    walk(root_dir, "")
    return "blake3:" + _derive_key("blood.pkg.tree.v1", stream).hex()


# Official BLAKE3 test vectors: digests of the bytes `i % 251`, by length.
_VECTORS = {
    0: "af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262",
    1: "2d3adedff11b61f14c886e35afa036736dcd87a74d27b5c1510225d0f592e213",
    1024: "42214739f095a406f3fc83deb889744ac00df831c10daa55189b5d121c855af7",
    1025: "d00278ae47eb27b34faecf67b4fe263f82d5412916c1ffd97c8cb7fb814b8444",
    2048: "e776b6028c7cd22a4d0ba182a8bf62205d2ef576467e838ed6f2529b85fba24a",
    102400: "bc3e3d41a1146b069abffad3c0d44860cf664390afce4d9661f7902e7943e085",
}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--compute", metavar="DIR", help="Compute and print blake3:<hex> tree hash for DIR")
    group.add_argument("--verify", nargs=2, metavar=("DIR", "EXPECTED"), help="Verify DIR matches EXPECTED blake3:<hex>")
    group.add_argument("--self-test", action="store_true", help="Run built-in BLAKE3 vector check")
    args = parser.parse_args()

    if args.self_test:
        for size, digest in _VECTORS.items():
            if _blake3(bytes(i % 251 for i in range(size))).hex() != digest:
                print(f"verify_pkg_tree_hash: wrong BLAKE3 digest for {size} bytes", file=sys.stderr)
                return 1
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
