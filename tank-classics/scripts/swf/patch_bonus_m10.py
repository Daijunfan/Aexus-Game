"""Build infinite-lives (god.swf) variants for M10 bonus backup classics.

Covers:
  1. bonus-m10-bubble-tanks-td (Bubble Tanks TD 1.5, Flash 10 AVM2):
     Replaces the single `decrement` opcode (0x93 -> 0x02 nop) in Main.EnemyFinished
     (method#931, offset 23) so leaking enemies never reduce Main.LIVES while all
     UI/wave/tower mechanics remain 100% authentic.
"""

import argparse
import hashlib
import os
from pathlib import Path
import struct
import tempfile
import zlib

EDITIONS_DIR = Path(__file__).resolve().parents[2] / "OriginalPlayer" / "editions"

PINNED_ORIGINALS = {
    "bonus-m10-bubble-tanks-td": "0951a32408f09eba92c576bb58f6880f60b5568f9fcd2d3f573aec405edd7a69",
}


def decode_swf(raw: bytes) -> tuple[bytes, bytes]:
    if raw[:3] != b"CWS":
        raise ValueError(f"Expected CWS compressed SWF, got {raw[:3]!r}")
    expected_len = struct.unpack_from("<I", raw, 4)[0]
    body = zlib.decompress(raw[8:])
    if len(body) + 8 != expected_len:
        raise ValueError(f"SWF uncompressed length mismatch: {len(body) + 8} != {expected_len}")
    return raw[:4], body


def encode_swf(prefix: bytes, body: bytes) -> bytes:
    return prefix + struct.pack("<I", len(body) + 8) + zlib.compress(body, 9)


def swf_first_tag_offset(body: bytes) -> int:
    return (5 + 4 * (body[0] >> 3) + 7) // 8 + 4


def patch_bttd15(body: bytes) -> bytes:
    """Single-byte AVM2 patch in Main.EnemyFinished: decrement (0x93) -> nop (0x02)."""
    needle = bytes.fromhex("d02ad566920693d6d1d2619206")
    replacement = bytes.fromhex("d02ad566920602d6d1d2619206")
    first = swf_first_tag_offset(body)
    out = bytearray(body[:first])
    pos = first
    patched = 0
    while pos + 2 <= len(body):
        header, = struct.unpack_from("<H", body, pos)
        tag, size = header >> 6, header & 63
        pstart = pos + 2
        if size == 63:
            size, = struct.unpack_from("<I", body, pstart)
            pstart += 4
        end = pstart + size
        payload = body[pstart:end]
        if tag == 82 and needle in payload:
            count = payload.count(needle)
            if count != 1:
                raise ValueError(f"Expected 1 LIVES decrement pattern in DoABC, found {count}")
            new_payload = payload.replace(needle, replacement, 1)
            out += body[pos:pstart] + new_payload
            patched += 1
        else:
            out += body[pos:end]
        pos = end
        if tag == 0:
            break
    if patched != 1:
        raise ValueError(f"Expected 1 patched DoABC tag, got {patched}")
    return bytes(out)


def atomic_write(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=str(path.parent), prefix=".tmp_", suffix=".swf")
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(data)
        os.replace(tmp, path)
    except Exception:
        if os.path.exists(tmp):
            os.unlink(tmp)
        raise


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate or verify M10 bonus god.swf patches.")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()

    for game_id, expected_sha in PINNED_ORIGINALS.items():
        orig_path = EDITIONS_DIR / game_id / "original.swf"
        god_path = EDITIONS_DIR / game_id / "god.swf"
        raw = orig_path.read_bytes()
        orig_sha = hashlib.sha256(raw).hexdigest()
        if orig_sha != expected_sha:
            raise ValueError(f"{game_id}: original SHA-256 mismatch ({orig_sha} != {expected_sha})")
        prefix, body = decode_swf(raw)
        patched_body = patch_bttd15(body)
        god_bytes = encode_swf(prefix, patched_body)
        _, verify_body = decode_swf(god_bytes)
        if verify_body != patched_body or patched_body == body:
            raise ValueError(f"{game_id}: verification failed")
        god_sha = hashlib.sha256(god_bytes).hexdigest()
        if args.check:
            if not god_path.exists() or god_path.read_bytes() != god_bytes:
                raise ValueError(f"{game_id}: disk god.swf mismatch")
            status = "VERIFIED"
        else:
            atomic_write(god_path, god_bytes)
            status = "WRITTEN"
        diff_bytes = sum(1 for a, b in zip(body, patched_body) if a != b)
        print(f"[{status}] {game_id}: orig={orig_sha[:12]}.. god={god_sha} (diff_bytes={diff_bytes})")


if __name__ == "__main__":
    main()
