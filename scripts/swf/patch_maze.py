"""Build Track-E maze/arena tank god-mode SWFs from pinned original SWFs.

Each patch operates strictly on verified AVM1 bytecode in the original publisher
SWF, preserving all artwork, audio, stages, and enemy AI untouched:

1. tank-trouble (Tank Trouble, CWS v8 AVM1):
   Inserts a 22-byte guard at the entry of `destroyTank(r3:number)` in main
   frame 41 (`if (number == 0) return;`) and increments the DefineFunction2
   `codesz` by 22 bytes. P1 (`tank0`) becomes immune to bullets, lasers,
   homing missiles, frag bombs, and death rays while opponents are destroyed
   and scored normally.

2. maze-tank-trouble-2 (Tank Trouble 2 / AZ Tank Trouble, CWS v8 AVM1):
   Inserts a 22-byte guard at the entry of `destroyTank(r4:number)` in main
   frame 53 (`if (number == 0) return;`) and increments the DefineFunction2
   `codesz` by 22 bytes. P1 (`tank0`) becomes immune to all weapons while
   opponents and Laika AI are destroyed normally.

3. maze-wii-tanks (Wii Tanks! Flash Edition, FWS v9 AVM1):
   In-place patches the integer operand in `player_CheckDeath()` in main
   frame 1 from `if (this.isDestroyed == 1)` to `if (this.isDestroyed == 99)`.
   The player tank is immune to enemy shells and mines while enemy tanks
   continue to explode via `enemy1_CheckDeath` / `enemy*_CheckDeath`.

4. maze-super-tank (SuperTank, CWS v8 AVM1):
   In-place writes unconditional AVM1 `Jump` instructions at the start of
   `hurt(num)` (codesz=153 -> Jump +148) and `die()` (codesz=16 -> Jump +11)
   in main frame 1, preventing all player damage and Game Over transitions.
"""

from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import struct
import tempfile
import zlib

EDITIONS_ROOT = Path(__file__).resolve().parents[2] / "OriginalPlayer" / "editions"

PINNED_ORIGINALS: dict[str, str] = {
    "tank-trouble": "8f30b15e2bbcb0aaea78dd7c74b1c9527ffc37bdff5c91dd3fab75c47b1a135e",
    "maze-tank-trouble-2": "01085756954ca41d4660bcf2cc3509d9a46e9a32f41cfcb7a7651db3705f0e85",
    "maze-wii-tanks": "3e668532298c44a051590b1f5292ec8857cd9575f4a036bc3cd853a5f4a98b18",
    "maze-super-tank": "638a9733b0e22ed8993d37bd4c1eab7836075bf013b4a6809a5afb19dcf9c2cc",
}


def decode_swf(raw: bytes) -> tuple[bytes, int, bytes]:
    """Return (sig, version, uncompressed_body) and verify SWF header length."""
    if len(raw) < 8:
        raise ValueError("SWF too short")
    sig = raw[:3]
    version = raw[3]
    declared_len = struct.unpack_from("<I", raw, 4)[0]
    if sig == b"CWS":
        body = zlib.decompress(raw[8:])
    elif sig == b"FWS":
        body = raw[8:]
    else:
        raise ValueError(f"Unsupported SWF signature: {sig!r}")
    if len(body) + 8 != declared_len:
        raise ValueError(f"SWF length mismatch: header={declared_len}, actual={len(body) + 8}")
    return sig, version, body


def encode_swf(sig: bytes, version: int, body: bytes) -> bytes:
    header = sig + bytes([version]) + struct.pack("<I", len(body) + 8)
    if sig == b"CWS":
        return header + zlib.compress(body, 9)
    if sig == b"FWS":
        return header + body
    raise ValueError(f"Unsupported SWF signature: {sig!r}")


def swf_header_offset(body: bytes) -> int:
    """Byte offset where the first SWF tag starts inside uncompressed body."""
    nbits = body[0] >> 3
    rect_bytes = (5 + 4 * nbits + 7) // 8
    return rect_bytes + 4


def rewrite_top_level_doaction(body: bytes, target_frame: int, patcher) -> bytes:
    """Walk top-level SWF tags, apply patcher(payload) to matching DoAction tag."""
    first = swf_header_offset(body)
    data = body[first:]
    out = bytearray()
    pos = 0
    frame = 1
    patched = 0

    while pos < len(data):
        if pos + 2 > len(data):
            raise ValueError("Truncated SWF tag header")
        hdr, = struct.unpack_from("<H", data, pos)
        tag = hdr >> 6
        short_size = hdr & 63
        payload_start = pos + 2
        if short_size == 63:
            if payload_start + 4 > len(data):
                raise ValueError("Truncated long SWF tag length")
            size, = struct.unpack_from("<I", data, payload_start)
            payload_start += 4
        else:
            size = short_size
        end = payload_start + size
        if end > len(data):
            raise ValueError("Truncated SWF tag payload")

        payload = data[payload_start:end]
        replacement = None
        if tag == 12 and frame == target_frame:
            replacement = patcher(payload)
            if replacement is not None:
                patched += 1

        if replacement is None:
            out += data[pos:end]
        elif len(replacement) == size and short_size != 63:
            out += data[pos:payload_start] + replacement
        else:
            out += struct.pack("<HI", (tag << 6) | 63, len(replacement)) + replacement

        if tag == 1:
            frame += 1
        pos = end
        if tag == 0:
            break

    if patched != 1:
        raise ValueError(f"Expected exactly 1 patched DoAction on frame {target_frame}, got {patched}")
    return body[:first] + bytes(out)


def _insert_destroy_tank_guard(payload: bytes, expected_hdr: bytes, expected_codesz: int, param_reg: int, label: str) -> bytes | None:
    idx = payload.find(expected_hdr)
    if idx == -1:
        return None
    if payload.find(expected_hdr, idx + 1) != -1:
        raise ValueError(f"{label}: duplicate destroyTank header found")

    body_start = idx + len(expected_hdr)
    old_codesz, = struct.unpack_from("<H", payload, body_start - 2)
    if old_codesz != expected_codesz:
        raise ValueError(f"{label}: unexpected destroyTank codesz {old_codesz}")

    # Verify no Jump/If in this DoAction crosses body_start
    i = 0
    while i < len(payload):
        off = i
        op = payload[i]
        i += 1
        if op == 0:
            break
        length = struct.unpack_from("<H", payload, i)[0] if op >= 0x80 else 0
        if op >= 0x80:
            i += 2
        if op in (0x99, 0x9D) and length == 2:
            rel, = struct.unpack_from("<h", payload, i)
            target = i + 2 + rel
            if (off < body_start < target) or (target < body_start < off):
                raise ValueError(f"{label}: branch at {off} crosses {body_start} -> {target}")
        i += length

    # Guard bytecode (22 bytes):
    #   Push reg<param_reg>, i:0  (96 07 00 04 <reg> 07 00 00 00 00)
    #   Equals2                   (49)
    #   Not                       (12)
    #   If +5                     (9d 02 00 05 00) -> skips Push undef; Return
    #   Push undef                (96 01 00 03)
    #   Return                    (3e)
    guard = bytes([0x96, 0x07, 0x00, 0x04, param_reg, 0x07, 0x00, 0x00, 0x00, 0x00]) + bytes.fromhex("49129d02000500960100033e")
    assert len(guard) == 22

    result = bytearray(payload)
    struct.pack_into("<H", result, body_start - 2, old_codesz + len(guard))
    result[body_start:body_start] = guard
    return bytes(result)


def patch_tank_trouble_action(payload: bytes) -> bytes | None:
    """Guard destroyTank(r3:number) in main frame 41 so tank0 (P1) never dies."""
    expected_hdr = bytes.fromhex("8e1b0064657374726f7954616e6b000100066900036e756d626572004c14")
    return _insert_destroy_tank_guard(payload, expected_hdr, 5196, 3, "tank-trouble")


def patch_tank_trouble_2_action(payload: bytes) -> bytes | None:
    """Guard destroyTank(r4:number) in main frame 53 so tank0 (P1) never dies."""
    expected_hdr = bytes.fromhex("8e1b0064657374726f7954616e6b000100066900046e756d626572006013")
    return _insert_destroy_tank_guard(payload, expected_hdr, 4960, 4, "maze-tank-trouble-2")


def patch_wii_tanks_action(payload: bytes) -> bytes | None:
    """In-place patch player_CheckDeath in main frame 1: isDestroyed == 1 -> == 99."""
    if len(payload) < 40000:
        return None
    needle = bytes.fromhex("9604000401087e4e960500070100000049129d02008b00")
    idx = payload.find(needle)
    if idx == -1:
        raise ValueError("maze-wii-tanks: player_CheckDeath signature not found")
    if payload.find(needle, idx + 1) != -1:
        raise ValueError("maze-wii-tanks: duplicate player_CheckDeath signature")

    result = bytearray(payload)
    assert result[idx + 12] == 0x01
    result[idx + 12] = 99  # 0x63
    return bytes(result)


def patch_super_tank_action(payload: bytes) -> bytes | None:
    """In-place patch hurt(num) and die() in main frame 1 to jump directly to function end."""
    if len(payload) < 1500:
        return None
    hurt_hdr = bytes.fromhex("8e110068757274000100036a00026e756d009900")
    die_hdr = bytes.fromhex("8e0b00646965000000026a001000")

    hurt_idx = payload.find(hurt_hdr)
    die_idx = payload.find(die_hdr)
    if hurt_idx == -1 or die_idx == -1:
        raise ValueError("maze-super-tank: hurt() or die() header not found")
    if payload.find(hurt_hdr, hurt_idx + 1) != -1 or payload.find(die_hdr, die_idx + 1) != -1:
        raise ValueError("maze-super-tank: duplicate hurt() or die() header")

    result = bytearray(payload)
    hurt_body = hurt_idx + len(hurt_hdr)
    result[hurt_body:hurt_body + 5] = struct.pack("<BHH", 0x99, 2, 153 - 5)

    die_body = die_idx + len(die_hdr)
    result[die_body:die_body + 5] = struct.pack("<BHH", 0x99, 2, 16 - 5)
    return bytes(result)


PATCH_SPECS = {
    "tank-trouble": (41, patch_tank_trouble_action),
    "maze-tank-trouble-2": (53, patch_tank_trouble_2_action),
    "maze-wii-tanks": (1, patch_wii_tanks_action),
    "maze-super-tank": (1, patch_super_tank_action),
}


def build_god_swf(game_id: str) -> tuple[str, str]:
    edition_dir = EDITIONS_ROOT / game_id
    original_path = edition_dir / "original.swf"
    god_path = edition_dir / "god.swf"

    raw = original_path.read_bytes()
    orig_sha = hashlib.sha256(raw).hexdigest()
    expected = PINNED_ORIGINALS[game_id]
    if orig_sha != expected:
        raise ValueError(f"{game_id}: original.swf SHA-256 mismatch: got {orig_sha}, expected {expected}")

    sig, version, body = decode_swf(raw)
    target_frame, patcher = PATCH_SPECS[game_id]
    patched_body = rewrite_top_level_doaction(body, target_frame, patcher)
    variant = encode_swf(sig, version, patched_body)

    v_sig, v_ver, v_body = decode_swf(variant)
    assert v_sig == sig and v_ver == version and v_body == patched_body
    if variant == raw:
        raise ValueError(f"{game_id}: god.swf is identical to original.swf")

    with tempfile.NamedTemporaryFile(dir=edition_dir, delete=False) as tmp:
        tmp.write(variant)
    temp_path = Path(tmp.name)
    try:
        temp_path.chmod(0o644)
        os.replace(temp_path, god_path)
    finally:
        temp_path.unlink(missing_ok=True)

    god_sha = hashlib.sha256(variant).hexdigest()
    return orig_sha, god_sha


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("game", nargs="?", choices=list(PINNED_ORIGINALS))
    args = parser.parse_args()
    targets = [args.game] if args.game else list(PINNED_ORIGINALS)
    for game_id in targets:
        orig_sha, god_sha = build_god_swf(game_id)
        print(f"{game_id}:")
        print(f"  originalSHA256 = {orig_sha}")
        print(f"  godSHA256      = {god_sha}")


if __name__ == "__main__":
    main()
