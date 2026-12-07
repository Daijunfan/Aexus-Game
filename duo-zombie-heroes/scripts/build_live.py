#!/usr/bin/env python3
from swf_tools import Path, sha, unpack, pack, tags, tag
root = Path(__file__).resolve().parents[1]
movie = root / "OriginalPlayer/editions/boxhead"
original = (movie / "original.swf").read_bytes()
assert sha(original) == "34ff145d96891ddea20278700c8b1fb6fd6273ca0e71b73d8bdf0df183fdbece"
version, header, stream = unpack(original)
actions = (root / "scripts/as2/live.bin").read_bytes()
result = []
inserted = False
for kind, data in tags(stream):
    if kind == 1 and not inserted:
        result.append(tag(12, actions))
        inserted = True
    if kind == 56:
        import struct
        offset, aliases = 2, []
        for _ in range(int.from_bytes(data[:2], "little")):
            char_id = data[offset:offset+2]
            end = data.index(0, offset+2)
            name = data[offset+2:end]
            if name in (b"Head_Front_MC", b"Head_Side_MC", b"Head_Back_MC"):
                aliases.append(char_id + b"Swat_" + name[:-3] + bytes(1))
            offset = end+1
        if aliases:
            data = struct.pack("<H", int.from_bytes(data[:2], "little")+len(aliases)) + data[2:] + b"".join(aliases)
    result.append(tag(kind, data))
assert inserted
(movie / "live.swf").write_bytes(pack(version, header, b"".join(result)))
