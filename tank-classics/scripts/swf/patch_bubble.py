#!/usr/bin/env python3
"""Build 100% authentic god-mode (invincible player) SWFs for the Bubble Tanks series.

Supports all three Ruffle-verified Bubble Tanks titles in Track-D:
  1. bubble-tanks-1      (AVM1 / Flash 8)  - patches AvatarHit multiplier (3 -> 0) and CheckBulletCollision Subtract -> Pop
  2. bubble-tanks-2      (AVM1 / Flash 8)  - patches AvatarHit multiplier (3 -> 0) and CheckBulletCollision Subtract -> Pop
  3. bubble-tanks-arenas (AVM2 / Flash 10) - patches _-Qo.Damage via tail trampoline to returnvoid when objData.intType == 1

Note: bubble-tanks-3 was dropped per MANAGER_AUDIT_04_SWF_SMOKE_TEST.md because the upstream SWF triggers
a panic in the bundled offline Ruffle WASM runtime.

All patches preserve enemy damage, progression, upgrades, audio, and original SWF structure.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import struct
import tempfile
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EDITIONS_DIR = ROOT / "OriginalPlayer" / "editions"

PINNED_ORIGINALS: dict[str, str] = {
    "bubble-tanks-1": "533db191718656a05ccb63853e507e4614d0cfd574f21974378ca4b99009c3ee",
    "bubble-tanks-2": "927f6cb37d92c3b5e528e06a39ae5956bb815faf57ec6ccbec180078ee32919a",
    "bubble-tanks-arenas": "31429e44a3d47ef74cd2fd55cfe0a311e0280504c1f349761d12d529a82a70f0",
}


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def decode_swf(raw: bytes) -> tuple[bytes, int, bytes]:
    if raw[:3] != b"CWS":
        raise ValueError(f"Expected CWS compressed SWF, got {raw[:3]!r}")
    version = raw[3]
    expected_len = struct.unpack_from("<I", raw, 4)[0]
    body = zlib.decompress(raw[8:])
    if len(body) + 8 != expected_len:
        raise ValueError(f"Uncompressed SWF length mismatch: {len(body) + 8} != {expected_len}")
    return raw[:4], version, body


def encode_swf(header4: bytes, body: bytes) -> bytes:
    return header4 + struct.pack("<I", len(body) + 8) + zlib.compress(body, 9)


def swf_header_size(body: bytes) -> int:
    nbits = body[0] >> 3
    return (5 + 4 * nbits + 7) // 8 + 4


def rewrite_swf_tags(body: bytes, handler) -> bytes:
    first = swf_header_size(body)
    data = body[first:]
    out = bytearray(body[:first])
    pos = 0
    while pos < len(data):
        hdr, = struct.unpack_from("<H", data, pos)
        tag, size = hdr >> 6, hdr & 63
        payload_start = pos + 2
        if size == 63:
            size, = struct.unpack_from("<I", data, payload_start)
            payload_start += 4
        end = payload_start + size
        if end > len(data):
            raise ValueError("Truncated SWF tag")
        payload = data[payload_start:end]
        replacement = handler(tag, payload)
        if replacement is None:
            out += data[pos:end]
        elif len(replacement) == size:
            out += data[pos:payload_start] + replacement
        else:
            if len(replacement) < 63:
                out += struct.pack("<H", (tag << 6) | len(replacement)) + replacement
            else:
                out += struct.pack("<HI", (tag << 6) | 63, len(replacement)) + replacement
        pos = end
        if tag == 0:
            break
    return bytes(out)


def read_u30(data: bytes, pos: int) -> tuple[int, int]:
    val = 0
    shift = 0
    while True:
        b = data[pos]
        pos += 1
        val |= (b & 0x7F) << shift
        if not (b & 0x80):
            break
        shift += 7
    return val, pos


def encode_u30(val: int) -> bytes:
    out = bytearray()
    while True:
        b = val & 0x7F
        val >>= 7
        if val:
            out.append(b | 0x80)
        else:
            out.append(b)
            break
    return bytes(out)


def encode_s24(val: int) -> bytes:
    return int(val).to_bytes(3, "little", signed=True)


# ---------------------------------------------------------------------------
# AVM1 Patchers: Bubble Tanks 1 & Bubble Tanks 2
# ---------------------------------------------------------------------------

def patch_bubble_tanks_1(body: bytes) -> bytes:
    patched_hits = 0

    def handle_tag(tag: int, payload: bytes) -> bytes | None:
        nonlocal patched_hits
        if tag != 59:  # DoInitAction
            return None
        sprite_id, = struct.unpack_from("<H", payload, 0)
        if sprite_id != 195:
            return None

        code = bytearray(payload[2:])

        # 1. AvatarHit (offset 18131): Push reg(3), i32(3); Multiply; Subtract; SetMember
        # Change i32(3) -> i32(0) so avatarLife -= numDamage * 0
        orig_hit = bytes.fromhex("960700040307030000000c0b4f")
        new_hit = bytes.fromhex("960700040307000000000c0b4f")
        if bytes(code[18131 : 18131 + len(orig_hit)]) != orig_hit:
            raise ValueError("bubble-tanks-1: AvatarHit bytecode signature mismatch")
        code[18131 : 18131 + len(orig_hit)] = new_hit

        # 2. CheckBulletCollision (offset 18546): Push cp[139]='_damage'; GetMember; Subtract; SetMember
        # Replace Subtract (0x0b) -> Pop (0x17) to discard bullet damage while preserving stack balance
        orig_bullet = bytes.fromhex("960200088b4e0b4f")
        new_bullet = bytes.fromhex("960200088b4e174f")
        if bytes(code[18546 : 18546 + len(orig_bullet)]) != orig_bullet:
            raise ValueError("bubble-tanks-1: CheckBulletCollision bytecode signature mismatch")
        code[18546 : 18546 + len(orig_bullet)] = new_bullet

        patched_hits += 1
        return payload[:2] + bytes(code)

    result = rewrite_swf_tags(body, handle_tag)
    if patched_hits != 1:
        raise ValueError(f"bubble-tanks-1: expected 1 patched DoInitAction, got {patched_hits}")
    return result


def patch_bubble_tanks_2(body: bytes) -> bytes:
    patched_hits = 0

    def handle_tag(tag: int, payload: bytes) -> bytes | None:
        nonlocal patched_hits
        if tag != 59:  # DoInitAction
            return None
        sprite_id, = struct.unpack_from("<H", payload, 0)
        if sprite_id != 878:
            return None

        code = bytearray(payload[2:])

        # 1. AvatarHit (offset 32289): Push reg(3), i32(3); Multiply; ... Math.round(...); Subtract
        # Change i32(3) -> i32(0) so avatarLife.Set(avatarLife.Get() - Math.round(numDamage * 0))
        orig_hit = bytes.fromhex("960700040307030000000c")
        new_hit = bytes.fromhex("960700040307000000000c")
        if bytes(code[32289 : 32289 + len(orig_hit)]) != orig_hit:
            raise ValueError("bubble-tanks-2: AvatarHit bytecode signature mismatch")
        code[32289 : 32289 + len(orig_hit)] = new_hit

        # 2. CheckBulletCollision (offset 33518): Push reg(11); Subtract; Push 1, reg(1), 'avatarLife'
        # Replace Subtract (0x0b) -> Pop (0x17) so bullet damage is discarded and avatarLife stays unchanged
        orig_bullet = bytes.fromhex("960200040b0b96090007010000000401080f")
        new_bullet = bytes.fromhex("960200040b1796090007010000000401080f")
        if bytes(code[33518 : 33518 + len(orig_bullet)]) != orig_bullet:
            raise ValueError("bubble-tanks-2: CheckBulletCollision bytecode signature mismatch")
        code[33518 : 33518 + len(orig_bullet)] = new_bullet

        patched_hits += 1
        return payload[:2] + bytes(code)

    result = rewrite_swf_tags(body, handle_tag)
    if patched_hits != 1:
        raise ValueError(f"bubble-tanks-2: expected 1 patched DoInitAction, got {patched_hits}")
    return result


# ---------------------------------------------------------------------------
# AVM2 (ABC) Patcher: Bubble Tanks Arenas
# ---------------------------------------------------------------------------

def locate_abc_method_body(abc: bytes, target_midx: int) -> tuple[int, int, int, int]:
    """Return (clen_off, clen_end, code_off, code_len) for method_body with method == target_midx."""
    p = 4  # minor, major
    # ints
    cnt, p = read_u30(abc, p)
    for _ in range(max(0, cnt - 1)):
        _, p = read_u30(abc, p)
    # uints
    cnt, p = read_u30(abc, p)
    for _ in range(max(0, cnt - 1)):
        _, p = read_u30(abc, p)
    # doubles
    cnt, p = read_u30(abc, p)
    p += max(0, cnt - 1) * 8
    # strings
    cnt, p = read_u30(abc, p)
    for _ in range(max(0, cnt - 1)):
        slen, p = read_u30(abc, p)
        p += slen
    # namespaces
    cnt, p = read_u30(abc, p)
    for _ in range(max(0, cnt - 1)):
        p += 1
        _, p = read_u30(abc, p)
    # ns_sets
    cnt, p = read_u30(abc, p)
    for _ in range(max(0, cnt - 1)):
        n, p = read_u30(abc, p)
        for _ in range(n):
            _, p = read_u30(abc, p)
    # multinames
    cnt, p = read_u30(abc, p)
    for _ in range(max(0, cnt - 1)):
        kind = abc[p]
        p += 1
        if kind in (0x07, 0x0D, 0x09, 0x0E):
            _, p = read_u30(abc, p)
            _, p = read_u30(abc, p)
        elif kind in (0x0F, 0x10, 0x1B, 0x1C):
            _, p = read_u30(abc, p)
        elif kind in (0x11, 0x12):
            pass
        elif kind == 0x1D:
            _, p = read_u30(abc, p)
            n, p = read_u30(abc, p)
            for _ in range(n):
                _, p = read_u30(abc, p)
        else:
            raise ValueError(f"Unsupported multiname kind {hex(kind)}")
    # methods
    mcnt, p = read_u30(abc, p)
    for _ in range(mcnt):
        pcnt, p = read_u30(abc, p)
        _, p = read_u30(abc, p)
        for _ in range(pcnt):
            _, p = read_u30(abc, p)
        _, p = read_u30(abc, p)
        flags = abc[p]
        p += 1
        if flags & 0x08:
            ocnt, p = read_u30(abc, p)
            for _ in range(ocnt):
                _, p = read_u30(abc, p)
                p += 1
        if flags & 0x80:
            for _ in range(pcnt):
                _, p = read_u30(abc, p)
    # metadata
    mdcnt, p = read_u30(abc, p)
    for _ in range(mdcnt):
        _, p = read_u30(abc, p)
        icnt, p = read_u30(abc, p)
        for _ in range(icnt):
            _, p = read_u30(abc, p)
            _, p = read_u30(abc, p)

    def skip_traits(pos: int) -> int:
        tcnt, pos = read_u30(abc, pos)
        for _ in range(tcnt):
            _, pos = read_u30(abc, pos)
            kind = abc[pos]
            pos += 1
            tk = kind & 0x0F
            if tk in (0, 6):
                _, pos = read_u30(abc, pos)
                _, pos = read_u30(abc, pos)
                vidx, pos = read_u30(abc, pos)
                if vidx:
                    pos += 1
            elif tk in (1, 2, 3, 4, 5):
                _, pos = read_u30(abc, pos)
                _, pos = read_u30(abc, pos)
            if kind & 0x40:
                mc, pos = read_u30(abc, pos)
                for _ in range(mc):
                    _, pos = read_u30(abc, pos)
        return pos

    # classes / instances
    ccnt, p = read_u30(abc, p)
    for _ in range(ccnt):
        _, p = read_u30(abc, p)
        _, p = read_u30(abc, p)
        flags = abc[p]
        p += 1
        if flags & 0x08:
            _, p = read_u30(abc, p)
        icnt, p = read_u30(abc, p)
        for _ in range(icnt):
            _, p = read_u30(abc, p)
        _, p = read_u30(abc, p)
        p = skip_traits(p)
    for _ in range(ccnt):
        _, p = read_u30(abc, p)
        p = skip_traits(p)
    # scripts
    scnt, p = read_u30(abc, p)
    for _ in range(scnt):
        _, p = read_u30(abc, p)
        p = skip_traits(p)
    # method_bodies
    bcnt, p = read_u30(abc, p)
    for _ in range(bcnt):
        midx, p = read_u30(abc, p)
        for _ in range(4):
            _, p = read_u30(abc, p)
        clen_off = p
        clen, p = read_u30(abc, p)
        code_off = p
        if midx == target_midx:
            return clen_off, code_off, code_off, clen
        p += clen
        ecnt, p = read_u30(abc, p)
        for _ in range(ecnt):
            for _ in range(5):
                _, p = read_u30(abc, p)
        p = skip_traits(p)
    raise ValueError(f"ABC method body {target_midx} not found")


def patch_bubble_tanks_arenas(body: bytes) -> bytes:
    """Patch _-Qo.Damage (midx=3607) via tail trampoline so Player (objData.intType == 1) takes 0 damage."""
    target_midx = 3607
    expected_len = 497
    patch_offset = 482
    expected_slice = bytes.fromhex("d0d066a607d1a168a60710ddffff")
    obj_data_mn = 52
    int_type_mn = 1064
    tank_life_mn = 934
    return_target = 461

    patched_abc = 0

    def handle_tag(tag: int, payload: bytes) -> bytes | None:
        nonlocal patched_abc
        if tag != 82 or len(payload) < 50_000:
            return None
        z = payload.find(b"\x00", 4)
        if z < 0:
            raise ValueError("bubble-tanks-arenas: malformed DoABC header")
        prefix = payload[: z + 1]
        abc = payload[z + 1 :]
        clen_off, _clen_end, code_off, clen = locate_abc_method_body(abc, target_midx)
        if clen != expected_len:
            raise ValueError(f"bubble-tanks-arenas: unexpected Damage length {clen} != {expected_len}")

        code = bytearray(abc[code_off : code_off + clen])
        if bytes(code[patch_offset : patch_offset + len(expected_slice)]) != expected_slice:
            raise ValueError("bubble-tanks-arenas: Damage subtraction bytecode signature mismatch")

        # Replace subtraction block with jump to appended tail trampoline (at offset 497), padded with NOPs.
        trampoline_off = clen
        jump_rel = trampoline_off - (patch_offset + 4)
        stub = b"\x10" + encode_s24(jump_rel) + (b"\x02" * (len(expected_slice) - 4))
        code[patch_offset : patch_offset + len(expected_slice)] = stub

        # Tail trampoline:
        #   if (this.objData.intType == 1) return;   // Player (Avatar) takes 0 damage
        #   this.intTankLife = this.intTankLife - local_1;
        #   jump 461;
        tail = bytearray()
        tail += b"\xd0"  # getlocal_0
        tail += b"\x66" + encode_u30(obj_data_mn)  # getproperty objData
        tail += b"\x66" + encode_u30(int_type_mn)  # getproperty intType
        tail += b"\x24\x01"  # pushbyte 1 (Avatar / Player)
        tail += b"\x14" + encode_s24(1)  # ifne -> skip returnvoid (1 byte)
        tail += b"\x47"  # returnvoid
        tail += b"\xd0\xd0"  # getlocal_0; getlocal_0
        tail += b"\x66" + encode_u30(tank_life_mn)  # getproperty intTankLife
        tail += b"\xd1"  # getlocal_1 (damage amount)
        tail += b"\xa1"  # subtract
        tail += b"\x68" + encode_u30(tank_life_mn)  # initproperty intTankLife
        jump_back_end = trampoline_off + len(tail) + 4
        tail += b"\x10" + encode_s24(return_target - jump_back_end)

        new_code = bytes(code) + bytes(tail)
        new_abc = abc[:clen_off] + encode_u30(len(new_code)) + new_code + abc[code_off + clen :]
        patched_abc += 1
        return prefix + new_abc

    result = rewrite_swf_tags(body, handle_tag)
    if patched_abc != 1:
        raise ValueError(f"bubble-tanks-arenas: expected 1 patched DoABC tag, got {patched_abc}")
    return result


PATCHERS = {
    "bubble-tanks-1": patch_bubble_tanks_1,
    "bubble-tanks-2": patch_bubble_tanks_2,
    "bubble-tanks-arenas": patch_bubble_tanks_arenas,
}


def build_god_swf(game_id: str) -> dict[str, str]:
    game_dir = EDITIONS_DIR / game_id
    orig_path = game_dir / "original.swf"
    god_path = game_dir / "god.swf"

    raw = orig_path.read_bytes()
    orig_sha = sha256_bytes(raw)
    if orig_sha != PINNED_ORIGINALS[game_id]:
        raise ValueError(
            f"{game_id}: original.swf SHA-256 mismatch: {orig_sha} != {PINNED_ORIGINALS[game_id]}"
        )

    header4, _ver, body = decode_swf(raw)
    patched_body = PATCHERS[game_id](body)
    if patched_body == body:
        raise ValueError(f"{game_id}: patched body is identical to original")
    god_raw = encode_swf(header4, patched_body)
    god_sha = sha256_bytes(god_raw)
    if god_sha == orig_sha:
        raise ValueError(f"{game_id}: god.swf digest matches original.swf")

    # Round-trip structural sanity check on the generated god.swf
    decode_swf(god_raw)

    with tempfile.NamedTemporaryFile(dir=game_dir, delete=False) as tmp:
        tmp.write(god_raw)
        tmp_path = Path(tmp.name)
    try:
        tmp_path.chmod(0o644)
        os.replace(tmp_path, god_path)
    finally:
        tmp_path.unlink(missing_ok=True)

    return {
        "id": game_id,
        "originalSHA256": orig_sha,
        "godSHA256": god_sha,
        "originalBytes": str(len(raw)),
        "godBytes": str(len(god_raw)),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate god.swf for Bubble Tanks Track-D titles.")
    parser.add_argument(
        "games",
        nargs="*",
        default=list(PATCHERS.keys()),
        help="Subset of Bubble Tanks IDs to patch (default: all 3 verified titles).",
    )
    parser.add_argument("--json", action="store_true", help="Output JSON summary.")
    args = parser.parse_args()

    results = [build_god_swf(g) for g in args.games]
    if args.json:
        print(json.dumps(results, indent=2))
    else:
        for r in results:
            print(
                f"{r['id']:20s} orig={r['originalSHA256']} ({r['originalBytes']}B)  "
                f"god={r['godSHA256']} ({r['godBytes']}B)"
            )


if __name__ == "__main__":
    main()
