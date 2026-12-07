"""Add read-only frame observations to a disposable Hobo 1–7 QA movie."""
import argparse
import struct
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'swf'))
from godmode import instrument_hits
from observer import observation_fields, patch_event, publish, push_string, snapshot, tag


def instrument(movie):
    if movie[:4] != b"CWS\x06":
        raise ValueError("Expected a compressed Flash 6 movie")
    body = zlib.decompress(movie[8:])
    if len(body) + 8 != struct.unpack_from("<I", movie, 4)[0]:
        raise ValueError("Invalid SWF length")
    header = (5 + 4 * (body[0] >> 3) + 7) // 8
    rate, count = struct.unpack_from("<HH", body, header)
    if (rate, count) != (25 * 256, 13):
        raise ValueError("Unrecognized root timeline")
    cursor = header + 4
    output = bytearray(body[:cursor])
    frame = 1
    seen = []
    menus = [("scene", "_currentframe"), ("intro", "intromovie._currentframe"),
             ("intro2", "intro._currentframe"), ("outro", "outtro._currentframe"),
             ("menu", "mainmenu._currentframe"), ("title", "title._currentframe"),
             ("difficulty", "difficultyy._currentframe"), ("checkpoint", "checkpoint._currentframe")]
    while cursor < len(body):
        begin = cursor
        packed, = struct.unpack_from("<H", body, cursor)
        cursor += 2
        code, length = packed >> 6, packed & 63
        if length == 63:
            length, = struct.unpack_from("<I", body, cursor)
            cursor += 4
        payload = body[cursor:cursor + length]
        cursor += length
        if len(payload) != length:
            raise ValueError("Truncated SWF tag")
        record = body[begin:cursor]
        if code == 26 and payload[0] & 0xA2 == 0xA2:
            for target, name, fields in [(1, "mutebutton", menus), (10, "concerningobjects", observation_fields() + [("diff", "difficulty")])]:
                if frame == target and name.encode() + b"\0" in payload[:100]:
                    record = tag(code, patch_event(payload, name, snapshot(fields)))
                    seen.append((frame, name))
        if code == 1:
            output.extend(tag(12, push_string(f"HOBO_SCENE_V1 scene={frame}") + b"\x26\x00"))
            frame += 1
        output.extend(record)
    if seen != [(1, "mutebutton"), (10, "concerningobjects")] or frame != 14:
        raise ValueError(f"Required observation anchors missing or duplicated: {seen}")
    return movie[:4] + struct.pack("<I", len(output) + 8) + zlib.compress(output, 3)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--edition", choices=[f"hobo{i}" for i in range(1, 8)], required=True)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2] / "OriginalPlayer"
    source = args.source.resolve(strict=True)
    if args.out.resolve().is_relative_to(root.resolve()):
        parser.error("Observer output must be outside the packaged resource directory")
    try:
        print(publish(instrument(instrument_hits(source.read_bytes(), args.edition)), args.out, source))
    except (OSError, ValueError, zlib.error, struct.error) as exc:
        parser.exit(1, f"{exc}\n")


if __name__ == "__main__":
    main()
