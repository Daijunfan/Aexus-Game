"""Generate an instrumented copy of the original movie for the gameplay verifier.

The inserted actions read Flash state and write trace messages. The source
movie stays intact. Print the derived movie's absolute path on success.
"""
import argparse
import hashlib
import os
import struct
import tempfile
import zlib
from pathlib import Path

DEFAULT_SOURCE = Path(__file__).resolve().parents[2] / "OriginalPlayer" / "original.swf"
ORIGINAL_SHA256 = "bac2ce02a078dad91d91144a576bacdfb4e872fd2d6ef2b053eb472df84cba35"

# frame, depth, character ID -> authored instance. The first is removed at
# frame 10, when the level controller is installed. Both have EnterFrame events.
ANCHORS = {(1, 313, 91): "mutebutton", (10, 110, 251): "concerningobjects"}


def push_string(value):
    data = b"\x00" + value.encode("ascii") + b"\x00"
    return b"\x96" + struct.pack("<H", len(data)) + data


def snapshot(fields, prefix="HOBO_OBS_V1"):
    # Only Push, GetVariable, GetMember, StringAdd and Trace. Each path
    # starts at _root explicitly. No locals, registers or constant pool edits.
    actions = bytearray(push_string(prefix))
    for key, path in fields:
        actions += push_string(" " + key + "=") + b"\x21"
        actions += push_string("_root") + b"\x1c"
        for member in path.split("."):
            actions += push_string(member) + b"\x4e"
        actions += b"\x21"
    actions += b"\x26"  # ActionTrace pops the single complete line.
    return bytes(actions)


def observation_fields():
    fields = [
        ("scene", "_currentframe"), ("level", "level"), ("hp", "hobohealth"),
        ("x", "hobo._x"), ("y", "hobo._y"), ("pose", "hobo._currentframe"),
        ("action", "hobo.carry._currentframe"), ("n", "enemyamount"),
        ("left", "leftallowed"), ("right", "rightallowed"),
        ("leftblock", "leftblock"), ("rightblock", "rightblock"),
        ("paused", "pause"), ("pause", "pauseplay._currentframe"),
        ("combo", "combos._currentframe"), ("unlock", "combosunlockedpic"),
        ("canA", "punchallowed"), ("canS", "kickallowed"),
        ("truckbar", "enemy4hud.truckhealth.healthbar._currentframe"),
        ("bg1x", "bg1._x"), ("bg1frame", "bg1._currentframe"),
        ("bg2x", "bg2._x"), ("bg2frame", "bg2._currentframe"),
        ("truckhp", "truckhealth"), ("truckx", "bottle4._x"),
        ("trucky", "bottle4._y"), ("truckpose", "bottle4._currentframe"),
    ]
    for slot in range(1, 6):
        enemy = f"enemy{slot}"
        for suffix, path in (
            ("x", "._x"), ("y", "._y"), ("hp", "health"), ("alive", "alive"),
            ("pose", "._currentframe"), ("visible", "._visible"),
        ):
            fields.append((f"e{slot}{suffix}", enemy + path))
    return fields


def patch_event(payload, name, actions):
    # For these exact original PlaceObject2 records no ClipDepth field follows
    # the name. CLIPACTIONS starts with Reserved:UI16 and AllEventFlags:UI32.
    if payload[0] & 0xe0 != 0xa0:
        raise ValueError(f"unexpected placement flags for {name}")
    marker = name.encode("ascii") + b"\x00"
    if payload.count(marker) < 1:
        raise ValueError(f"missing instance name {name}")
    start = payload.index(marker) + len(marker)
    reserved, all_events = struct.unpack_from("<HI", payload, start)
    if reserved or not all_events & 2:
        raise ValueError(f"missing EnterFrame for {name}")
    cursor = start + 6
    while cursor + 4 <= len(payload):
        flags, = struct.unpack_from("<I", payload, cursor)
        if not flags:
            break
        size, = struct.unpack_from("<I", payload, cursor + 4)
        first = cursor + 8
        if first + size > len(payload):
            raise ValueError(f"truncated clip event for {name}")
        if flags == 2:
            # Prepend to the first pure EnterFrame handler. Every existing
            # instruction and relative branch displacement stays intact.
            return (payload[:cursor + 4] + struct.pack("<I", size + len(actions))
                    + actions + payload[first:])
        cursor = first + size
    raise ValueError(f"EnterFrame handler not found for {name}")


def tag(code, payload):
    if len(payload) < 63:
        return struct.pack("<H", code << 6 | len(payload)) + payload
    return struct.pack("<HI", code << 6 | 63, len(payload)) + payload


def instrument(movie):
    if hashlib.sha256(movie).hexdigest() != ORIGINAL_SHA256 or movie[:4] != b"CWS\x06":
        raise ValueError("expected the pinned Hobo 2008 reference SWF")
    body = zlib.decompress(movie[8:])
    if len(body) + 8 != struct.unpack_from("<I", movie, 4)[0]:
        raise ValueError("SWF decompressed length mismatch")
    rect_bits = body[0] >> 3
    cursor = (5 + rect_bits * 4 + 7) // 8 + 4  # RECT, frame rate and frame count
    result = bytearray(body[:cursor])
    frame = 1
    patched = set()
    full = snapshot(observation_fields())
    menu = snapshot([("scene", "_currentframe"), ("intro", "intromovie._currentframe"),
                     ("outro", "outtro._currentframe"), ("menu", "mainmenu._currentframe"),
                     ("difficulty", "difficultyy._currentframe"),
                     ("checkpoint", "checkpoint._currentframe")])
    while cursor < len(body):
        start = cursor
        header, = struct.unpack_from("<H", body, cursor)
        cursor += 2
        code, size = header >> 6, header & 63
        if size == 63:
            size, = struct.unpack_from("<I", body, cursor)
            cursor += 4
        end = cursor + size
        if end > len(body):
            raise ValueError("truncated root tag")
        payload = body[cursor:end]
        record = body[start:end]
        if code == 26 and payload[0] & 2:
            depth, symbol = struct.unpack_from("<HH", payload, 1)
            key = (frame, depth, symbol)
            if key in ANCHORS:
                if key in patched:
                    raise ValueError("duplicate anchor")
                record = tag(code, patch_event(payload, ANCHORS[key], menu if frame == 1 else full))
                patched.add(key)
        if code == 1:
            # A separate root action makes even a brief scene entry observable.
            # Each literal is its authored root frame, independent of event order.
            result += tag(12, push_string(f"HOBO_SCENE_V1 scene={frame}") + b"\x26\x00")
            frame += 1
        result += record
        cursor = end
    if patched != set(ANCHORS) or frame != 14:
        raise ValueError("unexpected root timeline")
    return movie[:4] + struct.pack("<I", len(result) + 8) + zlib.compress(result, level=9)


def publish(movie, output, source):
    # Resolve the parent, retaining the leaf so os.replace does not follow a
    # destination symlink. Detect both symlink and hard-link aliases of inputs.
    output = output.parent.resolve() / output.name
    for protected in (source, DEFAULT_SOURCE):
        if output.resolve() == protected.resolve() or (
            output.exists() and protected.exists() and output.samefile(protected)
        ):
            raise ValueError(f"output points to a protected source movie: {output}")

    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(
            dir=output.parent, prefix=".observed-", suffix=".swf", delete=False
        ) as stream:
            temporary = Path(stream.name)
            stream.write(movie)
        os.replace(temporary, output)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)
    return output


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--source", type=Path, default=DEFAULT_SOURCE,
        help="pinned original SWF (default: repository OriginalPlayer/original.swf)",
    )
    parser.add_argument(
        "--out", type=Path, metavar="SWF",
        help="derived SWF path (default: observed.swf in a fresh temporary directory)",
    )
    args = parser.parse_args()
    try:
        source = args.source.expanduser().resolve(strict=True)
        movie = instrument(source.read_bytes())
        output = (
            args.out.expanduser() if args.out is not None
            else Path(tempfile.mkdtemp(prefix="hobo-observer-")) / "observed.swf"
        )
        print(publish(movie, output, source))
    except (OSError, ValueError, zlib.error, struct.error) as exc:
        parser.exit(1, f"{parser.prog}: {exc}\n")


if __name__ == "__main__":
    main()
