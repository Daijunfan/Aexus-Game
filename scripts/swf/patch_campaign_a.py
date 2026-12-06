#!/usr/bin/env python3
"""Build verified god-mode SWF variants for Track-C (Campaign A) tank classics.

Games covered:
  1. tank-2010       (Flash 8 AVM1, 670x450 @ 30fps) — 4 bytes patched in Sprite(339) tag 253
  2. awesome-tanks-1 (Flash 10 AVM2, 600x600 @ 59fps) — 4 bytes patched in frame2 DoABC2
  3. awesome-tanks-2 (Flash 12 AVM2, 600x600 @ 59fps) — 8 bytes patched in frame2 DoABC2

Every patch preserves exact uncompressed SWF byte length, tag structure, branch offsets,
and operand stack depth while zeroing only player tank damage / life loss.
"""

from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import struct
import tempfile
import zlib

ROOT = Path(__file__).resolve().parents[2]
EDITIONS_DIR = ROOT / "OriginalPlayer" / "editions"

ORIGINAL_SHA256 = {
    "tank-2010": "228c0034f7fa8d0c213f07026113a9dca1e5d66b751f3cdba98e04784be59bde",
    "awesome-tanks-1": "2aa33dc4a7d36ccfcde146fb9ef7feb49919c341b1e7a95a6578c0f417c91b07",
    "awesome-tanks-2": "1b14a3c0f7b5f4879cde78df09dd33ed49c7d907640af46c6273720f3c736de5",
}


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def decode_swf(raw: bytes) -> tuple[int, bytearray]:
    if len(raw) < 8 or raw[:3] != b"CWS":
        raise ValueError(f"Expected CWS compressed SWF, got {raw[:3]!r}")
    version = raw[3]
    expected_len = struct.unpack_from("<I", raw, 4)[0]
    body = zlib.decompress(raw[8:])
    if len(body) + 8 != expected_len:
        raise ValueError(f"SWF length mismatch: header={expected_len}, actual={len(body) + 8}")
    return version, bytearray(body)


def encode_swf(version: int, body: bytes | bytearray) -> bytes:
    header = b"CWS" + bytes([version]) + struct.pack("<I", len(body) + 8)
    return header + zlib.compress(bytes(body), 9)


def swf_tags_start(body: bytes | bytearray) -> int:
    nbits = body[0] >> 3
    rect_bytes = (5 + 4 * nbits + 7) // 8
    return rect_bytes + 4  # skip frame rate (2) + frame count (2)


def replace_unique(buf: bytearray, start: int, end: int, old: bytes, new: bytes, label: str) -> int:
    if len(old) != len(new):
        raise ValueError(f"{label}: patch length mismatch ({len(old)} != {len(new)})")
    region = bytes(buf[start:end])
    count = region.count(old)
    if count != 1:
        raise ValueError(f"{label}: expected exactly 1 match, found {count}")
    rel = region.index(old)
    abs_off = start + rel
    buf[abs_off : abs_off + len(new)] = new
    return sum(1 for a, b in zip(old, new) if a != b)


def find_doabc2_region(body: bytearray, abc_name: bytes) -> tuple[int, int]:
    pos = swf_tags_start(body)
    while pos < len(body):
        h = struct.unpack_from("<H", body, pos)[0]
        pos += 2
        tag_type = h >> 6
        tag_len = h & 0x3F
        if tag_len == 0x3F:
            tag_len = struct.unpack_from("<I", body, pos)[0]
            pos += 4
        tag_start = pos
        tag_end = pos + tag_len
        if tag_type == 82:
            nul = body.index(0, tag_start + 4)
            name = bytes(body[tag_start + 4 : nul])
            if name == abc_name:
                return nul + 1, tag_end
        pos = tag_end
        if tag_type == 0:
            break
    raise ValueError(f"DoABC2 tag {abc_name!r} not found")


def find_sprite_subtag_region(body: bytearray, sprite_id: int, subtag_type: int) -> tuple[int, int]:
    pos = swf_tags_start(body)
    while pos < len(body):
        h = struct.unpack_from("<H", body, pos)[0]
        pos += 2
        tag_type = h >> 6
        tag_len = h & 0x3F
        if tag_len == 0x3F:
            tag_len = struct.unpack_from("<I", body, pos)[0]
            pos += 4
        tag_start = pos
        tag_end = pos + tag_len
        if tag_type == 39 and struct.unpack_from("<H", body, tag_start)[0] == sprite_id:
            sp = tag_start + 4
            while sp < tag_end:
                sh = struct.unpack_from("<H", body, sp)[0]
                sp += 2
                st = sh >> 6
                sl = sh & 0x3F
                if sl == 0x3F:
                    sl = struct.unpack_from("<I", body, sp)[0]
                    sp += 4
                sub_start = sp
                sub_end = sp + sl
                if st == subtag_type:
                    return sub_start, sub_end
                sp = sub_end
                if st == 0:
                    break
        pos = tag_end
        if tag_type == 0:
            break
    raise ValueError(f"Sprite({sprite_id}) subtag {subtag_type} not found")


def patch_tank_2010(body: bytearray) -> int:
    """Zero player tank0.armor damage and prevent lives decrement in Sprite(339) tag 253."""
    start, end = find_sprite_subtag_region(body, sprite_id=339, subtag_type=253)
    changed = 0
    # 1. tank0.armor = tank0.armor - p_damage[i]  ->  pop p_damage[i] (0x0b Sub -> 0x17 Pop)
    old_sub = bytes.fromhex("082b1c96020008564e96020008021c96020008401c4e0b4f")
    new_sub = bytes.fromhex("082b1c96020008564e96020008021c96020008401c4e174f")
    changed += replace_unique(body, start, end, old_sub, new_sub, "tank-2010:tank0.armor-=p_damage")

    # 2. tank0.armor--  ->  ToNumber no-op (0x51 Dec -> 0x4a ToNumber)
    old_dec_armor = bytes.fromhex("0856082b1c96020008564e514f")
    new_dec_armor = bytes.fromhex("0856082b1c96020008564e4a4f")
    changed += replace_unique(body, start, end, old_dec_armor, new_dec_armor, "tank-2010:tank0.armor--")

    # 3. reg1.lives--  ->  ToNumber no-op (0x51 Dec -> 0x4a ToNumber)
    old_dec_l1 = bytes.fromhex("960800040108fe040108fe4e514f")
    new_dec_l1 = bytes.fromhex("960800040108fe040108fe4e4a4f")
    changed += replace_unique(body, start, end, old_dec_l1, new_dec_l1, "tank-2010:reg1.lives--")

    # 4. reg2.lives--  ->  ToNumber no-op (0x51 Dec -> 0x4a ToNumber)
    old_dec_l2 = bytes.fromhex("960800040208fe040208fe4e514f")
    new_dec_l2 = bytes.fromhex("960800040208fe040208fe4e4a4f")
    changed += replace_unique(body, start, end, old_dec_l2, new_dec_l2, "tank-2010:reg2.lives--")
    return changed


def patch_awesome_tanks_1(body: bytearray) -> int:
    """Zero bullet.damage in playerJeepController.BulletHit (AVM2 frame2)."""
    start, end = find_doabc2_region(body, b"frame2")
    # d0 d0 66 8407  d1 66 f809  a1 68 8407
    # -> replace `d1 66 f809` (bullet.damage) with `24 00 02 02` (pushbyte 0; nop; nop)
    old_hit = bytes.fromhex("110d0000d0d0668407d166f809a1688407")
    new_hit = bytes.fromhex("110d0000d0d066840724000202a1688407")
    return replace_unique(body, start, end, old_hit, new_hit, "awesome-tanks-1:BulletHit")


def patch_awesome_tanks_2(body: bytearray) -> int:
    """Zero bullet.damage and fire burn damage in playerJeepController (AVM2 frame2)."""
    start, end = find_doabc2_region(body, b"frame2")
    changed = 0
    # 1. playerJeepController.BulletHit: this.HitPoints -= bullet.damage
    old_hit = bytes.fromhex("110d0000d0d066a308d166f20ba168a308")
    new_hit = bytes.fromhex("110d0000d0d066a30824000202a168a308")
    changed += replace_unique(body, start, end, old_hit, new_hit, "awesome-tanks-2:BulletHit")

    # 2. playerJeepController.processOnFire: this.HitPoints -= this.onFireDamage
    old_fire = bytes.fromhex("110d0000d0d066a308d066980ba168a308")
    new_fire = bytes.fromhex("110d0000d0d066a30824000202a168a308")
    changed += replace_unique(body, start, end, old_fire, new_fire, "awesome-tanks-2:processOnFire")
    return changed


PATCHERS = {
    "tank-2010": (patch_tank_2010, 4),
    "awesome-tanks-1": (patch_awesome_tanks_1, 4),
    "awesome-tanks-2": (patch_awesome_tanks_2, 8),
}


def atomic_write(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(dir=path.parent, prefix=".tmp_god_", suffix=".swf")
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(data)
        os.replace(tmp_name, path)
    except Exception:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)
        raise


def build_edition(game_id: str) -> dict[str, object]:
    orig_path = EDITIONS_DIR / game_id / "original.swf"
    god_path = EDITIONS_DIR / game_id / "god.swf"
    raw = orig_path.read_bytes()
    orig_digest = sha256_bytes(raw)
    expected = ORIGINAL_SHA256[game_id]
    if orig_digest != expected:
        raise ValueError(f"{game_id}: original.swf SHA-256 mismatch: {orig_digest} != {expected}")

    version, orig_body = decode_swf(raw)
    patched_body = bytearray(orig_body)
    patch_fn, expected_diff = PATCHERS[game_id]
    reported_diff = patch_fn(patched_body)
    actual_diff = sum(1 for a, b in zip(orig_body, patched_body) if a != b)
    if len(orig_body) != len(patched_body):
        raise ValueError(f"{game_id}: uncompressed length changed")
    if actual_diff != expected_diff or reported_diff != expected_diff:
        raise ValueError(
            f"{game_id}: unexpected byte diff count (actual={actual_diff}, reported={reported_diff}, expected={expected_diff})"
        )

    god_raw = encode_swf(version, patched_body)
    # Re-decode round-trip verification
    v2, check_body = decode_swf(god_raw)
    if v2 != version or check_body != patched_body:
        raise ValueError(f"{game_id}: round-trip SWF encode verification failed")

    god_digest = sha256_bytes(god_raw)
    if god_digest == orig_digest:
        raise ValueError(f"{game_id}: god.swf digest matches original.swf")

    atomic_write(god_path, god_raw)
    return {
        "id": game_id,
        "version": version,
        "bytes_patched": actual_diff,
        "originalSHA256": orig_digest,
        "godSHA256": god_digest,
        "originalSize": len(raw),
        "godSize": len(god_raw),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate Track-C god-mode SWFs.")
    parser.add_argument("games", nargs="*", choices=list(PATCHERS.keys()), help="Specific game IDs (default: all)")
    args = parser.parse_args()
    targets = args.games or list(PATCHERS.keys())
    for gid in targets:
        info = build_edition(gid)
        print(
            f"[OK] {info['id']}: Flash v{info['version']}, diff={info['bytes_patched']}B, "
            f"orig={info['originalSHA256']}, god={info['godSHA256']}"
        )


if __name__ == "__main__":
    main()
