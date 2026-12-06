"""Build deterministic god-mode SWFs for Track-K bonus classic armored vehicle titles.

Each patch operates strictly on verified original AVM1 DoAction bytecode with
zero byte-length changes (preserving all branch offsets and tag sizes):
- bonus-robo-slug:   zeros all 6 player `char.nrg -= N` damage operands.
- bonus-robo-slug-2: neutralizes `minusEnergy(x)` (`char.strength -= x` -> `-= 0`).
"""
import argparse
import hashlib
import os
from pathlib import Path
import struct
import tempfile
import zlib

EDITIONS_DIR = Path(__file__).resolve().parents[2] / "OriginalPlayer" / "editions"

# Pre-computed after verifying original downloads.
ROBO_SLUG_1_DAMAGE_OFFSETS = {
    10856: 15,
    38790: 5,
    52470: 15,
    53812: 10,
    55235: 15,
    57639: 9,
}

ROBO_SLUG_2_MINUS_ENERGY_OFFSET = 16855


def decode_swf(movie: bytes) -> tuple[bytes, bytes]:
    if len(movie) < 8 or movie[:3] != b"CWS":
        raise ValueError("expected a compressed CWS SWF")
    header = movie[:4]
    body = zlib.decompress(movie[8:])
    expected_len, = struct.unpack_from("<I", movie, 4)
    if len(body) + 8 != expected_len:
        raise ValueError("SWF uncompressed length mismatch")
    return header, body


def encode_swf(header: bytes, body: bytes) -> bytes:
    return header + struct.pack("<I", len(body) + 8) + zlib.compress(body, 9)


def patch_doaction_in_swf(body: bytes, target_len: int, patcher) -> bytes:
    first = (5 + 4 * (body[0] >> 3) + 7) // 8 + 4
    data = body[first:]
    out = bytearray()
    p = 0
    matched = 0
    while p < len(data):
        hdr, = struct.unpack_from("<H", data, p)
        tag, sz = hdr >> 6, hdr & 63
        head_end = p + 2
        if sz == 63:
            sz, = struct.unpack_from("<I", data, head_end)
            head_end += 4
        end = head_end + sz
        if end > len(data):
            raise ValueError("truncated SWF tag")
        payload = data[head_end:end]
        if tag == 12 and sz == target_len:
            patched = patcher(payload)
            if len(patched) != len(payload):
                raise ValueError("in-place patch changed DoAction length")
            out += data[p:head_end] + patched
            matched += 1
        else:
            out += data[p:end]
        p = end
    if matched != 1:
        raise ValueError(f"expected 1 matching DoAction tag of size {target_len}, found {matched}")
    return body[:first] + bytes(out)


def patch_robo_slug_1(payload: bytes) -> bytes:
    buf = bytearray(payload)
    for offset, amount in ROBO_SLUG_1_DAMAGE_OFFSETS.items():
        expected = b"\x96\x05\x00\x07" + struct.pack("<i", amount) + b"\x0b\x4f"
        if buf[offset:offset + len(expected)] != expected:
            raise ValueError(f"bonus-robo-slug: unexpected bytecode at offset {offset}")
        # Replace i32 damage operand with 0 (char.nrg -= 0)
        buf[offset + 4:offset + 8] = b"\x00\x00\x00\x00"
    return bytes(buf)


def patch_robo_slug_2(payload: bytes) -> bytes:
    buf = bytearray(payload)
    off = ROBO_SLUG_2_MINUS_ENERGY_OFFSET
    # Inside function minusEnergy(x): Push reg:2 (x), Subtract, SetMember
    expected = b"\x96\x02\x00\x04\x02\x0b\x4f"
    if buf[off:off + len(expected)] != expected:
        raise ValueError(f"bonus-robo-slug-2: unexpected minusEnergy bytecode at offset {off}")
    # Replace Push reg:2 with Push bool:false (numeric 0), keeping exact 7-byte length
    buf[off:off + 5] = b"\x96\x02\x00\x05\x00"
    return bytes(buf)


PATCHERS = {
    "bonus-robo-slug": (61329, patch_robo_slug_1),
    "bonus-robo-slug-2": (243020, patch_robo_slug_2),
}


def build_god(edition: str) -> tuple[str, str]:
    orig_path = EDITIONS_DIR / edition / "original.swf"
    god_path = EDITIONS_DIR / edition / "god.swf"
    raw = orig_path.read_bytes()
    orig_sha = hashlib.sha256(raw).hexdigest()
    header, body = decode_swf(raw)
    target_len, fn = PATCHERS[edition]
    patched_body = patch_doaction_in_swf(body, target_len, fn)
    god_bytes = encode_swf(header, patched_body)
    god_sha = hashlib.sha256(god_bytes).hexdigest()
    if god_sha == orig_sha:
        raise ValueError(f"{edition}: patched god.swf is identical to original.swf")
    with tempfile.NamedTemporaryFile(dir=god_path.parent, delete=False) as tmp:
        tmp.write(god_bytes)
        tmp_path = Path(tmp.name)
    try:
        tmp_path.chmod(0o644)
        os.replace(tmp_path, god_path)
    finally:
        tmp_path.unlink(missing_ok=True)
    return orig_sha, god_sha


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("edition", nargs="?", choices=list(PATCHERS))
    args = parser.parse_args()
    targets = [args.edition] if args.edition else list(PATCHERS)
    for edition in targets:
        orig_sha, god_sha = build_god(edition)
        print(f"{edition}: original={orig_sha} god={god_sha}")


if __name__ == "__main__":
    main()
