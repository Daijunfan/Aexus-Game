#!/usr/bin/env python3
"""Deterministic AVM1 bytecode patcher & diagnostic instrumenter for Nitrome's Mutiny (2008).

Builds OriginalPlayer/god.swf from the untouched OriginalPlayer/original.swf:
  1. Character.prototype.subtractHealth(amount):
     If this.team.number == 1 (Player 1's Red Pirate crew), returns immediately
     with zero HP loss while enemy AI / Team 2 pirates take full normal damage.
  2. Character.prototype.weaponIsInfinite(weapon):
     If this.team.number == 1, always returns true (infinite ammo, never consumed).
  3. Character.prototype.setWeapons(weaponsAttributes):
     If weaponsAttributes.type is 'redPirate' or 'redPirateCaptain', populates
     this.hasWeapons and this.infiniteWeapons with all 15 original Mutiny weapons.

Also supports --instrument to produce temporary verification SWFs that emit
ActionScript trace() telemetry (MUTINY_HIT_V1 / MUTINY_WEAPONS_V1) for headless
automated verification without modifying distributed binaries.
"""
import argparse
import hashlib
import os
from pathlib import Path
import struct
import tempfile
import zlib

ROOT = Path(__file__).resolve().parents[2]
PLAYER = ROOT / "OriginalPlayer"
ORIGINAL_SWF = PLAYER / "original.swf"
GOD_SWF = PLAYER / "god.swf"

EXPECTED_ORIGINAL_SHA256 = "85e108e8bd5b14edc46963fc733f4f8f6175c9f9bd9ee70bd28dfc74fd8b3ba1"
CHARACTER_CID = 2035

ALL_15_WEAPONS = [
    "cherryBomb",
    "dynamite",
    "boulder",
    "piecesOfEight",
    "rumBottle",
    "banana",
    "parachuteBomb",
    "woodenCrate",
    "gunpowderBarrel",
    "seagull",
    "mine",
    "cannon",
    "anchor",
    "voodooDoll",
    "tidalWave",
]


def decode_swf(movie: bytes) -> tuple[bytes, bytes]:
    if movie[:4] != b"CWS\x08":
        raise ValueError(f"Expected CWS Flash 8 movie, got {movie[:4]!r}")
    body = zlib.decompress(movie[8:])
    declared = struct.unpack_from("<I", movie, 4)[0]
    if len(body) + 8 != declared:
        raise ValueError(f"Uncompressed SWF size mismatch: {len(body)+8} != {declared}")
    nbits = body[0] >> 3
    rect_bytes = (5 + 4 * nbits + 7) // 8
    header_end = rect_bytes + 4
    return body[:header_end], body[header_end:]


def encode_swf(header: bytes, tags: bytes) -> bytes:
    body = header + tags
    return b"CWS\x08" + struct.pack("<I", len(body) + 8) + zlib.compress(body, 9)


def push_items(*items: bytes) -> bytes:
    payload = b"".join(items)
    return b"\x96" + struct.pack("<H", len(payload)) + payload


def p_str(s: str) -> bytes:
    return b"\x00" + s.encode("ascii") + b"\x00"


def p_undef() -> bytes:
    return b"\x03"


def p_reg(r: int) -> bytes:
    return bytes([4, r])


def p_bool(v: bool) -> bytes:
    return bytes([5, 1 if v else 0])


def p_i32(n: int) -> bytes:
    return b"\x07" + struct.pack("<i", n)


def p_cp(idx: int) -> bytes:
    if idx < 256:
        return bytes([8, idx])
    return b"\x09" + struct.pack("<H", idx)


def parse_cpool(actions: bytes) -> dict[str, int]:
    if len(actions) < 5 or actions[0] != 0x88:
        raise ValueError("Missing ConstantPool at start of Character DoInitAction")
    cnt, = struct.unpack_from("<H", actions, 3)
    p = 5
    cp = {}
    for i in range(cnt):
        e = actions.index(0, p)
        cp[actions[p:e].decode("latin1")] = i
        p = e + 1
    return cp


def parse_actions(actions: bytes):
    """Return list of (start, end, op, payload) for every AVM1 instruction."""
    ops = []
    pos = 0
    while pos < len(actions):
        op = actions[pos]
        start = pos
        pos += 1
        if op >= 0x80:
            ln, = struct.unpack_from("<H", actions, pos)
            pos += 2
            pl = actions[pos:pos + ln]
            pos += ln
        else:
            pl = b""
        ops.append((start, pos, op, pl))
    return ops


def find_method_ranges(actions: bytes, cp: dict[str, int]) -> dict[str, tuple[int, int, int, int]]:
    """Find (def_op_pos, codesize_field_pos, body_start, body_end) for methods on Character.prototype."""
    inv_cp = {v: k for k, v in cp.items()}
    ops = parse_actions(actions)
    methods = {}
    last_cp_name = None
    for start, end, op, pl in ops:
        if op == 0x96:
            p = 0
            while p < len(pl):
                t = pl[p]
                p += 1
                if t == 0:
                    p = pl.index(0, p) + 1
                elif t in (1, 7):
                    p += 4
                elif t in (2, 3):
                    pass
                elif t in (4, 5):
                    p += 1
                elif t == 6:
                    p += 8
                elif t == 8:
                    last_cp_name = inv_cp.get(pl[p])
                    p += 1
                elif t == 9:
                    idx2, = struct.unpack_from("<H", pl, p)
                    last_cp_name = inv_cp.get(idx2)
                    p += 2
        elif op == 0x8E and last_cp_name:
            codesize_field_pos = end - 2
            codesize, = struct.unpack_from("<H", actions, codesize_field_pos)
            methods[last_cp_name] = (start, codesize_field_pos, end, end + codesize)
            last_cp_name = None
    return methods


def build_team1_check(cp: dict[str, int], skip_len: int) -> bytes:
    """Emit: if (this.team.number != 1) jump +skip_len"""
    return (
        push_items(p_reg(1), p_cp(cp["team"]))
        + b"\x4e"  # GetMember
        + push_items(p_cp(cp["number"]))
        + b"\x4e"  # GetMember
        + push_items(p_i32(1))
        + b"\x49"  # Equals2
        + b"\x12"  # Not
        + b"\x9d" + struct.pack("<Hh", 2, skip_len)  # If +skip_len
    )


def build_god_setweapons(cp: dict[str, int]) -> bytes:
    """At start of setWeapons(r4: weaponsAttributes):
    if (r4.type == 'redPirate' || r4.type == 'redPirateCaptain') {
        this.hasWeapons = [all 15 weapons];
        this.infiniteWeapons = [all 15 weapons];
        this.luck = r4.luck ? r4.luck : 5;
        return;
    }
    """
    weapon_pushes = b"".join(p_cp(cp[w]) for w in ALL_15_WEAPONS)
    make_array = push_items(weapon_pushes, p_i32(len(ALL_15_WEAPONS))) + b"\x42"  # InitArray

    body = (
        push_items(p_reg(1), p_cp(cp["hasWeapons"]))
        + make_array
        + b"\x4f"  # SetMember
        + push_items(p_reg(1), p_cp(cp["infiniteWeapons"]))
        + make_array
        + b"\x4f"  # SetMember
        + push_items(p_reg(1), p_cp(cp["luck"]), p_i32(5))
        + b"\x4f"  # SetMember
        + push_items(p_undef())
        + b"\x3e"  # Return
    )

    # Check r4.type == "redPirate" || r4.type == "redPirateCaptain"
    check_captain = (
        push_items(p_reg(4), p_cp(cp["type"]))
        + b"\x4e"
        + push_items(p_str("redPirateCaptain"))
        + b"\x49"  # Equals2
        + b"\x12"  # Not
        + b"\x9d" + struct.pack("<Hh", 2, len(body))  # if not captain, skip body
    )
    check_red = (
        push_items(p_reg(4), p_cp(cp["type"]))
        + b"\x4e"
        + push_items(p_str("redPirate"))
        + b"\x49"  # Equals2
        + b"\x9d" + struct.pack("<Hh", 2, len(check_captain))  # if redPirate, jump to body
    )
    return check_red + check_captain + body


def build_hit_trace(cp: dict[str, int]) -> bytes:
    """Emit: trace('MUTINY_HIT_V1 team=' + this.team.number + ' amount=' + r2 + ' hp=' + this.health)"""
    return (
        push_items(p_str("MUTINY_HIT_V1 team="))
        + push_items(p_reg(1), p_cp(cp["team"])) + b"\x4e"
        + push_items(p_cp(cp["number"])) + b"\x4e"
        + b"\x47"  # Add2
        + push_items(p_str(" amount=")) + b"\x47"
        + push_items(p_reg(2)) + b"\x47"
        + push_items(p_str(" hp=")) + b"\x47"
        + push_items(p_reg(1), p_cp(cp["health"])) + b"\x4e"
        + b"\x47"
        + b"\x26"  # Trace
    )


def build_weapons_trace(cp: dict[str, int]) -> bytes:
    """Emit: trace('MUTINY_WEAPONS_V1 type=' + r4.type + ' count=' + this.hasWeapons.length + ' inf=' + this.infiniteWeapons.length)"""
    return (
        push_items(p_str("MUTINY_WEAPONS_V1 type="))
        + push_items(p_reg(4), p_cp(cp["type"])) + b"\x4e" + b"\x47"
        + push_items(p_str(" count=")) + b"\x47"
        + push_items(p_reg(1), p_cp(cp["hasWeapons"])) + b"\x4e"
        + push_items(p_cp(cp["length"])) + b"\x4e" + b"\x47"
        + push_items(p_str(" inf=")) + b"\x47"
        + push_items(p_reg(1), p_cp(cp["infiniteWeapons"])) + b"\x4e"
        + push_items(p_cp(cp["length"])) + b"\x4e" + b"\x47"
        + b"\x26"
    )


def apply_insertions(actions: bytes, insertions: dict[int, bytes]) -> bytes:
    """Insert bytecode blobs at exact offsets, relocating all Jump/If and DefineFunction2 codesizes."""
    ops = parse_actions(actions)
    result = bytearray(actions)

    def relocated(pos: int, prefer_after: bool = False) -> int:
        if prefer_after:
            return pos + sum(len(v) for k, v in insertions.items() if k <= pos)
        return pos + sum(len(v) for k, v in insertions.items() if k < pos)

    # Relocate all branches (Jump 0x99, If 0x9d) and DefineFunction2 (0x8e) / DefineFunction (0x9b)
    for start, end, op, pl in ops:
        if op in (0x99, 0x9D):
            off, = struct.unpack_from("<h", pl, 0)
            old_target = end + off
            # Branch end moves if any insertion is strictly before end (or at end if jumping forward? No, insertion at end runs after branch)
            new_end = relocated(end, prefer_after=False)
            new_target = relocated(old_target, prefer_after=False)
            new_off = new_target - new_end
            struct.pack_into("<h", result, start + 3, new_off)
        elif op in (0x8E, 0x9B):
            old_cs, = struct.unpack_from("<H", pl, len(pl) - 2)
            body_start = end
            body_end = end + old_cs
            # Insertions inside [body_start, body_end) belong to this function body
            added = sum(len(v) for k, v in insertions.items() if body_start <= k < body_end)
            if added:
                struct.pack_into("<H", result, end - 2, old_cs + added)

    for point in sorted(insertions.keys(), reverse=True):
        result[point:point] = insertions[point]
    return bytes(result)


def patch_character_actions(actions: bytes, god: bool, instrument: bool) -> bytes:
    cp = parse_cpool(actions)
    methods = find_method_ranges(actions, cp)
    for required in ("subtractHealth", "weaponIsInfinite", "setWeapons"):
        if required not in methods:
            raise ValueError(f"Could not find Character.{required}")

    insertions: dict[int, bytes] = {}

    if god:
        # 1. subtractHealth: if (this.team.number == 1) { [trace]; return; }
        _, _, sh_start, _ = methods["subtractHealth"]
        ret_undef = push_items(p_undef()) + b"\x3e"
        if instrument:
            early_body = build_hit_trace(cp) + ret_undef
        else:
            early_body = ret_undef
        insertions[sh_start] = build_team1_check(cp, len(early_body)) + early_body

        # 2. weaponIsInfinite: if (this.team.number == 1) return true;
        _, _, wi_start, _ = methods["weaponIsInfinite"]
        ret_true = push_items(p_bool(True)) + b"\x3e"
        insertions[wi_start] = build_team1_check(cp, len(ret_true)) + ret_true

        # 3. setWeapons: give redPirate / redPirateCaptain all 15 weapons infinitely
        _, _, sw_start, _ = methods["setWeapons"]
        sw_patch = build_god_setweapons(cp)
        if instrument:
            # Put trace right before return inside god setWeapons AND at end of original setWeapons
            # Simpler: insert trace before return by replacing the trailing Return in sw_patch
            ret_seq = push_items(p_undef()) + b"\x3e"
            assert sw_patch.endswith(ret_seq)
            # rebuild with trace inside body
            weapon_pushes = b"".join(p_cp(cp[w]) for w in ALL_15_WEAPONS)
            make_array = push_items(weapon_pushes, p_i32(len(ALL_15_WEAPONS))) + b"\x42"
            body = (
                push_items(p_reg(1), p_cp(cp["hasWeapons"])) + make_array + b"\x4f"
                + push_items(p_reg(1), p_cp(cp["infiniteWeapons"])) + make_array + b"\x4f"
                + push_items(p_reg(1), p_cp(cp["luck"]), p_i32(5)) + b"\x4f"
                + build_weapons_trace(cp)
                + push_items(p_undef()) + b"\x3e"
            )
            check_captain = (
                push_items(p_reg(4), p_cp(cp["type"])) + b"\x4e"
                + push_items(p_str("redPirateCaptain")) + b"\x49" + b"\x12"
                + b"\x9d" + struct.pack("<Hh", 2, len(body))
            )
            check_red = (
                push_items(p_reg(4), p_cp(cp["type"])) + b"\x4e"
                + push_items(p_str("redPirate")) + b"\x49"
                + b"\x9d" + struct.pack("<Hh", 2, len(check_captain))
            )
            sw_patch = check_red + check_captain + body
        insertions[sw_start] = sw_patch

    if instrument:
        # Also trace normal subtractHealth completion (after SetMember of health, at body_end - 1? No, right before body_end)
        _, _, _, sh_end = methods["subtractHealth"]
        # sh_end is the byte right after the last instruction of subtractHealth (before SetMember of method)
        # Note: subtractHealth has an If jumping to sh_end! If we insert at sh_end - 0, wait:
        # Insertions at k < body_end are inside function; let's insert at sh_end - 1? No, sh_end is after SetMember(alive=false).
        # Let's place trace right after `this.health = this.health - Math.round(amount)`!
        # Find the first SetMember (0x4f) inside subtractHealth!
        _, _, sh_start, sh_end = methods["subtractHealth"]
        first_set = actions.index(0x4F, sh_start, sh_end) + 1
        insertions[first_set] = build_hit_trace(cp)

        if not god:
            _, _, _, sw_end = methods["setWeapons"]
            # Insert right before the final SetMember of luck (at sw_end - 1? No, sw_end is after SetMember of luck!)
            # Actually insert right after SetMember(luck) by putting a tiny trace before sw_end?
            # Wait: sw_end is the SetMember that assigns setWeapons to prototype!
            # The last instruction INSIDE setWeapons is at sw_end - 1 (which is SetMember of luck).
            # Let's check: inserting at sw_end - 1 would run BEFORE SetMember(luck), which is safe because trace leaves stack unchanged!
            insertions[sw_end - 1] = build_weapons_trace(cp)

    return apply_insertions(actions, insertions)


def rewrite_swf(movie: bytes, god: bool, instrument: bool) -> bytes:
    header, tags = decode_swf(movie)
    out = bytearray()
    pos = 0
    patched = False
    while pos < len(tags):
        h, = struct.unpack_from("<H", tags, pos)
        tag, size = h >> 6, h & 63
        data_start = pos + 2
        if size == 63:
            size, = struct.unpack_from("<I", tags, data_start)
            data_start += 4
        end = data_start + size
        payload = tags[data_start:end]
        if tag == 59 and len(payload) >= 2 and struct.unpack_from("<H", payload, 0)[0] == CHARACTER_CID:
            new_actions = patch_character_actions(payload[2:], god=god, instrument=instrument)
            new_payload = payload[:2] + new_actions
            out += struct.pack("<HI", (tag << 6) | 63, len(new_payload)) + new_payload
            patched = True
        else:
            out += tags[pos:end]
        pos = end
        if tag == 0:
            break
    if not patched:
        raise RuntimeError(f"Character DoInitAction (cid={CHARACTER_CID}) not found")
    return encode_swf(header, bytes(out))


def atomic_write(path: Path, data: bytes) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        tmp.write(data)
        tmp_path = Path(tmp.name)
    try:
        tmp_path.chmod(0o644)
        os.replace(tmp_path, path)
    finally:
        tmp_path.unlink(missing_ok=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify-only", action="store_true", help="Verify original.swf and god.swf hashes")
    parser.add_argument("--instrument", choices=["original", "god"], help="Write instrumented diagnostic SWF")
    parser.add_argument("--out", type=Path, help="Output path for --instrument")
    args = parser.parse_args()

    orig_bytes = ORIGINAL_SWF.read_bytes()
    orig_sha = hashlib.sha256(orig_bytes).hexdigest()
    if orig_sha != EXPECTED_ORIGINAL_SHA256:
        raise SystemExit(f"original.swf SHA-256 mismatch: {orig_sha} != {EXPECTED_ORIGINAL_SHA256}")

    if args.instrument:
        if not args.out:
            raise SystemExit("--instrument requires --out <path>")
        out_bytes = rewrite_swf(orig_bytes, god=(args.instrument == "god"), instrument=True)
        atomic_write(args.out, out_bytes)
        print(f"instrumented {args.instrument}: {hashlib.sha256(out_bytes).hexdigest()} -> {args.out}")
        return

    god_bytes = rewrite_swf(orig_bytes, god=True, instrument=False)
    god_sha = hashlib.sha256(god_bytes).hexdigest()

    if args.verify_only:
        actual = hashlib.sha256(GOD_SWF.read_bytes()).hexdigest()
        if actual != god_sha:
            raise SystemExit(f"god.swf SHA-256 mismatch: {actual} != {god_sha}")
        print(f"OK original={orig_sha} god={god_sha}")
        return

    atomic_write(GOD_SWF, god_bytes)
    print(f"original.swf {orig_sha} ({len(orig_bytes)} bytes)")
    print(f"god.swf      {god_sha} ({len(god_bytes)} bytes)")


if __name__ == "__main__":
    main()
