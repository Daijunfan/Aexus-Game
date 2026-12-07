"""Build Hobo's seven health-only variants from the pinned publisher SWFs.

The AVM1 compiler emitted identical damage actions on several sprite timelines
in each game. Only the three integer operands of those exact scripts change.
For diagnostic copies, instrument_hits emits one trace per executed damage
assignment with the authored damage and the resulting real player health.
"""
import argparse
import hashlib
import os
from pathlib import Path
import struct
import tempfile
import zlib

PLAYER = Path(__file__).resolve().parents[2] / "OriginalPlayer"
# Edition -> publisher file digest and number of sprite frames with the damage action.
EDITIONS = {
    "hobo1": ("bac2ce02a078dad91d91144a576bacdfb4e872fd2d6ef2b053eb472df84cba35", 2),
    "hobo2": ("9a59e49481c35a9a9f8475300eb6683afb8ab247b629eca143a34a518286116a", 4),
    "hobo3": ("27fd29d4fc1bc7b5cb66f5787921f57e6c166362afc5e049bbf7ba4d5c617457", 8),
    "hobo4": ("fb42eb259601a52bf07d6f65cb6e7eaf80b47256dc6e1077ba8c32c2d361771a", 12),
    "hobo5": ("50be7ec0857ac26e8b65bdb3c995b84c50b88fe74d5b3bc19580fff77e6abc6c", 66),
    "hobo6": ("032c63a45a39961d7ec1d7345fa36cd2b5692c36778baca61734f2de92843aec", 12),
    "hobo7": ("4cf8c3be580c7e14baa4281c4b99d3ebe263ffa7261249389d5a91d04e86d42f", 12),
}
# SHA-256 of the complete 219-byte DoAction (constant pool through ActionEnd).
DAMAGE_SCRIPT = "ee5c5d0f0c076912ad83680c085c1d597df020c63de1e11a7d9553fad353835b"
# AVM1 ActionPush(integer N), Subtract, SetMember. Each difficulty has one.
AMOUNTS = {84: 1, 146: 1, 208: 2}
BRANCHES = (59, 94, 121, 156, 183)


def original_path(edition):
    if edition == "hobo1":
        return PLAYER / "original.swf"
    return PLAYER / "editions" / edition / "original.swf"


def decode(movie):
    if movie[:4] != b"CWS\x06":
        raise ValueError("expected a compressed Flash 6 movie")
    body = zlib.decompress(movie[8:])
    if len(body) + 8 != struct.unpack_from("<I", movie, 4)[0]:
        raise ValueError("incorrect uncompressed SWF size")
    return body


def encode(body):
    return b"CWS\x06" + struct.pack("<I", len(body) + 8) + zlib.compress(body, 9)


def push_string(value):
    value = b"\0" + value.encode("ascii") + b"\0"
    return b"\x96" + struct.pack("<H", len(value)) + value


def hit_trace(amount, sprite, frame):
    # GetVariable and GetMember read the value immediately after SetMember.
    # StringAdd and Trace leave the original stack unchanged.
    return (push_string(f"HOBO_HIT_V1 attempted={amount} hp=")
            + push_string("_root") + b"\x1c" + push_string("hobohealth") + b"\x4e\x21"
            + push_string(f" sprite={sprite} frame={frame}") + b"\x21\x26")


def damage_action(payload, trace, sprite, frame):
    if len(payload) != 219 or not payload.startswith(b"\x88\x1e\x00\x03\x00_root\0difficulty\0hobohealth\0"):
        return None
    original = bytearray(payload)
    amounts = []
    for start, amount in AMOUNTS.items():
        operation = b"\x96\x05\x00\x07" + struct.pack("<I", amount) + b"\x0b\x4f"
        offset = start + 4
        amounts.append(payload[offset])
        original[offset] = amount
        if original[start:start+10] != operation:
            raise ValueError("unexpected AVM1 health subtraction")
    if amounts not in ([1, 1, 2], [0, 0, 0]) or hashlib.sha256(original).hexdigest() != DAMAGE_SCRIPT:
        raise ValueError("unrecognized AVM1 damage script")
    result = bytearray(payload)
    if not trace:
        for start in AMOUNTS:
            result[start + 4] = 0
        return result

    # Insert after each SetMember. A jump that originally landed on the next
    # instruction must continue to skip the unexecuted assignment and trace.
    insertions = {start + 10: hit_trace(amount, sprite, frame)
                  for start, amount in AMOUNTS.items()}

    def relocated(position):
        return position + sum(len(v) for k, v in insertions.items() if k <= position)

    for branch in BRANCHES:
        if payload[branch] not in (0x99, 0x9d):
            raise ValueError("unexpected AVM1 branch")
        old_end = branch + 5
        dest = old_end + struct.unpack_from("<h", payload, branch + 3)[0]
        struct.pack_into("<h", result, branch + 3, relocated(dest) - (relocated(branch) + 5))
    for point in sorted(insertions, reverse=True):
        result[point:point] = insertions[point]
    return result


def rewrite(body, edition, trace):
    count = 0

    def timeline(data, sprite=None):
        nonlocal count
        result = bytearray()
        start, frame = 0, 1
        while start < len(data):
            header, = struct.unpack_from("<H", data, start)
            tag, size = header >> 6, header & 63
            first = start + 2
            if size == 63:
                size, = struct.unpack_from("<I", data, first)
                first += 4
            end = first + size
            if end > len(data):
                raise ValueError("truncated SWF tag")
            payload = data[first:end]
            replacement = None
            if tag == 39:  # DefineSprite, nested control tags start after id/frame count
                changed, nested = timeline(payload[4:], struct.unpack_from("<H", payload)[0])
                if changed:
                    replacement = payload[:4] + nested
            elif tag == 12 and sprite is not None:  # DoAction
                replacement = damage_action(payload, trace, sprite, frame)
                if replacement is not None:
                    count += 1
            if replacement is None:
                result += data[start:end]
            elif len(replacement) == size:
                result += data[start:first] + replacement
            else:
                result += struct.pack("<HI", tag << 6 | 63, len(replacement)) + replacement
            if tag == 1:
                frame += 1
            start = end
        return (result != data), result

    first = (5 + 4 * (body[0] >> 3) + 7) // 8 + 4
    _, result = timeline(body[first:])
    if count != EDITIONS[edition][1]:
        raise ValueError(f"{edition}: expected {EDITIONS[edition][1]} damage scripts, found {count}")
    return body[:first] + result


def pinned_original(movie, edition):
    if hashlib.sha256(movie).hexdigest() != EDITIONS[edition][0]:
        raise ValueError(f"{edition}: publisher SHA-256 mismatch")
    return decode(movie)


def instrument_hits(movie, edition):
    """Instrument untouched distribution bytes, before adding any scene observer."""
    body = decode(movie)
    source = original_path(edition).read_bytes()
    baseline = pinned_original(source, edition)
    if body != baseline and body != rewrite(baseline, edition, trace=False):
        raise ValueError(f"{edition}: diagnostic input differs from both distributed modes")
    return encode(rewrite(body, edition, trace=True))


def write_god(edition):
    source = original_path(edition).read_bytes()
    variant = encode(rewrite(pinned_original(source, edition), edition, trace=False))
    target = PLAYER / "editions" / edition / "god.swf"
    target.parent.mkdir(parents=True, exist_ok=True)
    # Replace the destination only after the complete derived movie is written.
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as tmp:
        tmp.write(variant)
    temporary = Path(tmp.name)
    try:
        temporary.chmod(0o644)
        os.replace(temporary, target)
    finally:
        temporary.unlink(missing_ok=True)
    print(edition, hashlib.sha256(variant).hexdigest(), target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("edition", nargs="?", choices=list(EDITIONS))
    args = parser.parse_args()
    for name in ([args.edition] if args.edition else EDITIONS):
        write_god(name)
