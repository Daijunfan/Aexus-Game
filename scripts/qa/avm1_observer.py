#!/usr/bin/env python3
"""Create a derived SWF with a persistent, read-only AVM1 EnterFrame observer."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import struct
import tempfile
import zlib
from pathlib import Path

IDENT = re.compile(r"^[A-Za-z_$][A-Za-z0-9_$]*$")
LABEL = re.compile(r"^[A-Za-z0-9_.-]{1,48}$")
ROOTS = {"_root", "_global", "_level0"}
RESERVED_FIELDS = {"rootFrame"}
MAX_FIELDS = 64
ENTER_FRAME = 0x00000040
KEY_PRESS = 0x00020000

# Tags whose first UI16 payload field is a CharacterID.
CHARACTER_DEFINITION_TAGS = {
    2, 6, 7, 10, 11, 13, 14, 17, 20, 21, 22, 23, 32, 33, 34, 35, 36, 37,
    39, 46, 48, 60, 62, 73, 75, 78, 83, 84, 87, 88, 90, 91,
}


def push_string(value: str) -> bytes:
    try:
        raw = value.encode("ascii")
    except UnicodeEncodeError as exc:
        raise ValueError(f"AVM1 strings must be ASCII: {value!r}") from exc
    payload = b"\x00" + raw + b"\x00"
    if len(payload) > 0xFFFF:
        raise ValueError("ActionPush string exceeds UI16 length")
    return b"\x96" + struct.pack("<H", len(payload)) + payload


def parse_fields(raw: str) -> list[tuple[str, str]]:
    if raw.startswith("@"):
        raw = Path(raw[1:]).expanduser().read_text(encoding="utf-8")
    try:
        obj = json.loads(raw)
    except json.JSONDecodeError as exc:
        raise ValueError(f"--fields must be a JSON object or @JSON-file: {exc}") from exc
    if not isinstance(obj, dict) or not obj or len(obj) > MAX_FIELDS:
        raise ValueError(f"--fields must be a non-empty object with at most {MAX_FIELDS} entries")
    fields = []
    for name, path in obj.items():
        if not isinstance(name, str) or not IDENT.fullmatch(name):
            raise ValueError(f"invalid trace key: {name!r}")
        if name in RESERVED_FIELDS:
            raise ValueError(f"{name!r} is reserved by the observer")
        if not isinstance(path, str) or not path or len(path) > 256:
            raise ValueError(f"invalid variable path for {name!r}")
        if any(not IDENT.fullmatch(part) for part in path.split(".")):
            raise ValueError(f"invalid dotted path: {path!r}")
        fields.append((name, path))
    return fields


def read_path(path: str) -> bytes:
    parts = path.split(".")
    if parts[0] in ROOTS:
        actions = bytearray(push_string(parts.pop(0)) + b"\x1c")
    else:
        actions = bytearray(push_string("_root") + b"\x1c")
    for part in parts:
        actions += push_string(part) + b"\x4e"
    return bytes(actions)


def observer_actions(fields: list[tuple[str, str]], label: str, source_sha256: str) -> bytes:
    actions = bytearray(push_string(
        f"QA_OBSERVER_V2 label={label} source_sha256={source_sha256} rootFrame="
    ))
    actions += read_path("_root._currentframe") + b"\x21"
    for key, path in fields:
        actions += push_string(f" {key}=") + b"\x21"
        actions += read_path(path) + b"\x21"
    actions += b"\x26\x00"  # ActionTrace, ActionEnd
    return bytes(actions)


def encode_tag(code: int, payload: bytes) -> bytes:
    if not 0 <= code <= 1023:
        raise ValueError(f"invalid SWF tag code: {code}")
    if len(payload) < 63:
        return struct.pack("<H", (code << 6) | len(payload)) + payload
    return struct.pack("<HI", (code << 6) | 63, len(payload)) + payload


def iter_tags(data: bytes):
    """Yield (code, payload, start_offset) from one SWF control-tag stream."""
    pos = 0
    saw_end = False
    while pos < len(data):
        start = pos
        if pos + 2 > len(data):
            raise ValueError("truncated SWF tag header")
        header = struct.unpack_from("<H", data, pos)[0]
        pos += 2
        code, short = header >> 6, header & 0x3F
        if short == 0x3F:
            if pos + 4 > len(data):
                raise ValueError("truncated extended SWF tag length")
            size = struct.unpack_from("<I", data, pos)[0]
            pos += 4
        else:
            size = short
        end = pos + size
        if end > len(data):
            raise ValueError(f"SWF tag {code} at {start} exceeds its containing stream")
        payload = data[pos:end]
        yield code, payload, start
        pos = end
        if code == 0:
            saw_end = True
            if pos != len(data):
                raise ValueError("unexpected bytes after SWF End tag")
            break
    if not saw_end:
        raise ValueError("SWF control-tag stream has no End tag")


def walk_nested_tags(data: bytes, depth: int = 0, max_depth: int = 64):
    """Walk root and nested DefineSprite timelines without modifying them."""
    if depth > max_depth:
        raise ValueError(f"DefineSprite nesting exceeds {max_depth}")
    for code, payload, offset in iter_tags(data):
        yield depth, code, payload, offset
        if code == 39:
            if len(payload) < 4:
                raise ValueError("truncated DefineSprite header")
            yield from walk_nested_tags(payload[4:], depth + 1, max_depth)


def iter_actions(data: bytes):
    """Yield (opcode, payload, offset) from one AVM1 action record stream."""
    pos = 0
    saw_end = False
    while pos < len(data):
        start = pos
        opcode = data[pos]
        pos += 1
        if opcode == 0:
            yield opcode, b"", start
            saw_end = True
            if pos != len(data):
                raise ValueError("unexpected bytes after AVM1 ActionEnd")
            break
        if opcode < 0x80:
            payload = b""
        else:
            if pos + 2 > len(data):
                raise ValueError("truncated AVM1 action length")
            size = struct.unpack_from("<H", data, pos)[0]
            pos += 2
            end = pos + size
            if end > len(data):
                raise ValueError(f"AVM1 action 0x{opcode:02x} exceeds its block")
            payload = data[pos:end]
            pos = end
        yield opcode, payload, start
    if not saw_end:
        raise ValueError("AVM1 action block has no ActionEnd")


def iter_function_bodies(action_stream: bytes, version: int = 6):
    """Yield metadata for nested ActionDefineFunction/Function2 code bodies."""
    for action_index, (opcode, payload, offset) in enumerate(iter_actions(action_stream)):
        if opcode not in (0x8E, 0x9B):
            continue
        pos = 0
        function_name, pos = read_c_string(payload, pos, version)
        if pos + 2 > len(payload):
            raise ValueError("truncated AVM1 function parameter count")
        parameter_count = struct.unpack_from("<H", payload, pos)[0]
        pos += 2
        if opcode == 0x8E:  # ActionDefineFunction2
            if pos + 3 > len(payload):
                raise ValueError("truncated AVM1 Function2 register/flags")
            register_count = payload[pos]
            pos += 1
            preload_flags = struct.unpack_from("<H", payload, pos)[0]
            pos += 2
            for _ in range(parameter_count):
                if pos >= len(payload):
                    raise ValueError("truncated AVM1 Function2 parameter register")
                pos += 1  # RegisterNumber
                _parameter_name, pos = read_c_string(payload, pos, version)
        else:  # ActionDefineFunction
            register_count = 0
            preload_flags = 0
            for _ in range(parameter_count):
                _parameter_name, pos = read_c_string(payload, pos, version)
        if pos + 2 > len(payload):
            raise ValueError("truncated AVM1 function CodeSize")
        code_size_offset = pos
        code_size = struct.unpack_from("<H", payload, pos)[0]
        pos += 2
        body_end = pos + code_size
        if body_end != len(payload):
            raise ValueError("AVM1 function CodeSize does not match function action payload")
        yield {
            "action_index": action_index,
            "opcode": opcode,
            "offset": offset,
            "name": function_name,
            "parameter_count": parameter_count,
            "register_count": register_count,
            "preload_flags": preload_flags,
            "code_size_offset": code_size_offset,
            "body_start": pos,
            "body_end": body_end,
            "body": payload[pos:body_end],
        }


def replace_function_body(
    action_stream: bytes, action_index: int, new_body: bytes, version: int = 6
) -> bytes:
    """Resize one AVM1 function body and its enclosing ActionRecord length."""
    sum(1 for _ in iter_actions(new_body))
    for opcode, payload, offset in iter_actions(action_stream):
        if action_index < 0:
            break
        if action_index == 0:
            if opcode not in (0x8E, 0x9B):
                raise ValueError("selected AVM1 action is not DefineFunction/DefineFunction2")
            if len(new_body) > 0xFFFF:
                raise ValueError("AVM1 function body exceeds UI16 CodeSize")
            function_meta = next(
                (item for item in iter_function_bodies(action_stream, version)
                 if item["offset"] == offset),
                None,
            )
            if function_meta is None:
                raise ValueError("unable to parse selected AVM1 function body")
            new_payload = (
                payload[:function_meta["code_size_offset"]]
                + struct.pack("<H", len(new_body)) + new_body
            )
            if len(new_payload) > 0xFFFF:
                raise ValueError("resized AVM1 function action exceeds UI16 record length")
            new_record = bytes([opcode]) + struct.pack("<H", len(new_payload)) + new_payload
            record_end = offset + 3 + len(payload)
            return action_stream[:offset] + new_record + action_stream[record_end:]
        action_index -= 1
    raise IndexError("AVM1 action index out of range")


def replace_clip_action_function_body(
    payload: bytes, tag_code: int, version: int, record_index: int,
    function_action_index: int, new_body: bytes
) -> bytes:
    """Resize a nested function inside one PlaceObject2/3 clip-action record."""
    parsed = parse_place_object(tag_code, payload, version)
    records = parsed["clip_actions"]
    if record_index < 0 or record_index >= len(records):
        raise IndexError("clip-action record index out of range")
    event_actions = replace_function_body(
        records[record_index]["actions"], function_action_index, new_body, version
    )
    return replace_clip_action_actions(payload, tag_code, version, record_index, event_actions)


def _read_bits(data: bytes, bit_pos: int, count: int) -> tuple[int, int]:
    if count < 0 or bit_pos + count > len(data) * 8:
        raise ValueError("truncated bit-packed SWF structure")
    value = 0
    for _ in range(count):
        byte = data[bit_pos >> 3]
        shift = 7 - (bit_pos & 7)
        value = (value << 1) | ((byte >> shift) & 1)
        bit_pos += 1
    return value, bit_pos


def _skip_bits(data: bytes, bit_pos: int, count: int) -> int:
    if bit_pos + count > len(data) * 8:
        raise ValueError("truncated bit-packed SWF structure")
    return bit_pos + count


def skip_matrix(data: bytes, pos: int) -> int:
    bit_pos = pos * 8
    has_scale, bit_pos = _read_bits(data, bit_pos, 1)
    if has_scale:
        nbits, bit_pos = _read_bits(data, bit_pos, 5)
        bit_pos = _skip_bits(data, bit_pos, 2 * nbits)
    has_rotate, bit_pos = _read_bits(data, bit_pos, 1)
    if has_rotate:
        nbits, bit_pos = _read_bits(data, bit_pos, 5)
        bit_pos = _skip_bits(data, bit_pos, 2 * nbits)
    nbits, bit_pos = _read_bits(data, bit_pos, 5)
    bit_pos = _skip_bits(data, bit_pos, 2 * nbits)
    return (bit_pos + 7) // 8


def skip_cxform_with_alpha(data: bytes, pos: int) -> int:
    bit_pos = pos * 8
    has_add, bit_pos = _read_bits(data, bit_pos, 1)
    has_mult, bit_pos = _read_bits(data, bit_pos, 1)
    nbits, bit_pos = _read_bits(data, bit_pos, 4)
    if has_mult:
        bit_pos = _skip_bits(data, bit_pos, 4 * nbits)
    if has_add:
        bit_pos = _skip_bits(data, bit_pos, 4 * nbits)
    return (bit_pos + 7) // 8


def skip_filter_list(data: bytes, pos: int) -> int:
    if pos >= len(data):
        raise ValueError("truncated PlaceObject3 filter list")
    count = data[pos]
    pos += 1
    for _ in range(count):
        if pos >= len(data):
            raise ValueError("truncated filter record")
        filter_id = data[pos]
        pos += 1
        if filter_id == 0:      # DropShadow
            size = 23
        elif filter_id == 1:    # Blur
            size = 9
        elif filter_id == 2:    # Glow
            size = 15
        elif filter_id == 3:    # Bevel
            size = 27
        elif filter_id in (4, 7):  # GradientGlow / GradientBevel
            if pos >= len(data):
                raise ValueError("truncated gradient filter")
            colors = data[pos]
            size = 20 + 5 * colors
        elif filter_id == 5:    # Convolution
            if pos + 2 > len(data):
                raise ValueError("truncated convolution filter")
            matrix_x, matrix_y = data[pos], data[pos + 1]
            size = 15 + 4 * matrix_x * matrix_y
        elif filter_id == 6:    # ColorMatrix
            size = 80
        else:
            raise ValueError(f"unsupported PlaceObject3 filter id {filter_id}")
        if pos + size > len(data):
            raise ValueError("truncated PlaceObject3 filter payload")
        pos += size
    return pos


def read_c_string(data: bytes, pos: int, version: int = 6) -> tuple[str, int]:
    end = data.find(b"\x00", pos)
    if end < 0:
        raise ValueError("unterminated SWF string")
    encoding = "utf-8" if version >= 6 else "latin-1"
    try:
        value = data[pos:end].decode(encoding)
    except UnicodeDecodeError as exc:
        raise ValueError(f"invalid {encoding} SWF string") from exc
    return value, end + 1


def parse_clip_actions(data: bytes, pos: int, version: int) -> tuple[list[dict], int]:
    width = 2 if version <= 5 else 4
    if pos + 2 + width > len(data):
        raise ValueError("truncated CLIPACTIONS header")
    reserved = struct.unpack_from("<H", data, pos)[0]
    if reserved:
        raise ValueError("CLIPACTIONS reserved field must be zero")
    pos += 2
    all_flags = int.from_bytes(data[pos:pos + width], "little")
    pos += width
    records = []
    while True:
        if pos + width > len(data):
            raise ValueError("truncated CLIPACTIONS event flags")
        flags_offset = pos
        event_flags = int.from_bytes(data[pos:pos + width], "little")
        pos += width
        if event_flags == 0:
            break
        if event_flags & ~all_flags:
            raise ValueError("CLIPACTIONS record flags exceed AllEventFlags")
        if pos + 4 > len(data):
            raise ValueError("truncated CLIPACTIONS ActionRecordSize")
        size_offset = pos
        action_size = struct.unpack_from("<I", data, pos)[0]
        pos += 4
        key_code = None
        if event_flags & KEY_PRESS:
            if pos >= len(data):
                raise ValueError("truncated CLIPACTIONS KeyCode")
            key_code = data[pos]
            pos += 1
        action_start = pos
        action_end = action_start + action_size
        if action_end > len(data):
            raise ValueError("CLIPACTIONS action record exceeds placement tag")
        action_bytes = data[action_start:action_end]
        action_count = sum(1 for _ in iter_actions(action_bytes))
        records.append({
            "event_flags": event_flags,
            "all_event_flags": all_flags,
            "flags_offset": flags_offset,
            "size_offset": size_offset,
            "action_start": action_start,
            "action_end": action_end,
            "key_code": key_code,
            "action_count": action_count,
            "actions": action_bytes,
        })
        pos = action_end
    return records, pos


def parse_place_object(tag_code: int, payload: bytes, version: int) -> dict:
    """Parse PlaceObject2/3 fields and expose exact clip-action byte offsets."""
    if tag_code == 26:
        if len(payload) < 3:
            raise ValueError("truncated PlaceObject2")
        flags1 = payload[0]
        flags2 = 0
        depth = struct.unpack_from("<H", payload, 1)[0]
        pos = 3
    elif tag_code == 70:
        if len(payload) < 4:
            raise ValueError("truncated PlaceObject3")
        flags1, flags2 = payload[0], payload[1]
        depth = struct.unpack_from("<H", payload, 2)[0]
        pos = 4
    else:
        raise ValueError(f"not a PlaceObject2/3 tag: {tag_code}")

    has_character = bool(flags1 & 0x02)
    name = None
    character_id = None

    if tag_code == 70 and ((flags2 & 0x08) or ((flags2 & 0x10) and has_character)):
        _class_name, pos = read_c_string(payload, pos, version)
    if has_character:
        if pos + 2 > len(payload):
            raise ValueError("truncated PlaceObject character id")
        character_id = struct.unpack_from("<H", payload, pos)[0]
        pos += 2
    if flags1 & 0x04:
        pos = skip_matrix(payload, pos)
    if flags1 & 0x08:
        pos = skip_cxform_with_alpha(payload, pos)
    if flags1 & 0x10:
        pos += 2
    if flags1 & 0x20:
        name, pos = read_c_string(payload, pos, version)
    if flags1 & 0x40:
        pos += 2

    if tag_code == 70:
        if flags2 & 0x01:
            pos = skip_filter_list(payload, pos)
        if flags2 & 0x02:
            pos += 1  # BlendMode
        if flags2 & 0x04:
            pos += 1  # BitmapCache
        if flags2 & 0x20:
            pos += 1  # Visible
        if flags2 & 0x40:
            pos += 4  # OpaqueBackground RGBA

    if pos > len(payload):
        raise ValueError("PlaceObject optional fields exceed tag payload")

    records = []
    clip_start = clip_end = None
    if flags1 & 0x80:
        clip_start = pos
        records, clip_end = parse_clip_actions(payload, pos, version)
        if clip_end != len(payload):
            raise ValueError("unexpected bytes after PlaceObject CLIPACTIONS")
    return {
        "tag_code": tag_code,
        "depth": depth,
        "character_id": character_id,
        "name": name,
        "flags1": flags1,
        "flags2": flags2,
        "clip_actions": records,
        "clip_actions_start": clip_start,
        "clip_actions_end": clip_end,
    }


def iter_place_object_events(root_tags: bytes, version: int):
    """Yield nested PlaceObject2/3 metadata, including each clip-action record."""
    for container_depth, code, payload, offset in walk_nested_tags(root_tags):
        if code not in (26, 70):
            continue
        parsed = parse_place_object(code, payload, version)
        if parsed["clip_actions"]:
            yield {
                "container_depth": container_depth,
                "tag_offset": offset,
                **parsed,
            }


def replace_clip_action_actions(
    payload: bytes, tag_code: int, version: int, record_index: int, new_actions: bytes
) -> bytes:
    """Replace one clip-action body and repair ActionRecordSize without touching peers."""
    parsed = parse_place_object(tag_code, payload, version)
    records = parsed["clip_actions"]
    if record_index < 0 or record_index >= len(records):
        raise IndexError("clip-action record index out of range")
    # Validate the replacement AVM1 stream before changing any bytes.
    sum(1 for _ in iter_actions(new_actions))
    record = records[record_index]
    result = bytearray(
        payload[:record["action_start"]] + new_actions + payload[record["action_end"]:]
    )
    struct.pack_into("<I", result, record["size_offset"], len(new_actions))
    return bytes(result)


def inspect_nested_bytecode(root_tags: bytes) -> dict:
    tag_count = sprite_count = action_blocks = action_records = 0
    for _depth, code, payload, _offset in walk_nested_tags(root_tags):
        tag_count += 1
        if code == 39:
            sprite_count += 1
        if code == 12:
            action_data = payload
        elif code == 59:
            if len(payload) < 2:
                raise ValueError("truncated DoInitAction tag")
            action_data = payload[2:]
        else:
            continue
        action_blocks += 1
        action_records += sum(1 for _ in iter_actions(action_data))
    return {
        "nested_tag_count": tag_count,
        "define_sprite_count": sprite_count,
        "avm1_action_blocks": action_blocks,
        "avm1_action_records": action_records,
    }


def scan_movie_usage(root_tags: bytes, version: int) -> tuple[set[int], set[int], set[str], dict]:
    character_ids: set[int] = set()
    root_depths: set[int] = set()
    instance_names: set[str] = set()
    po2_events = po3_events = clip_records = 0

    for container_depth, code, payload, _offset in walk_nested_tags(root_tags):
        if code in CHARACTER_DEFINITION_TAGS and len(payload) >= 2:
            character_ids.add(struct.unpack_from("<H", payload, 0)[0])
        if code in (56, 57, 71, 76):  # ExportAssets, ImportAssets, ImportAssets2, SymbolClass
            table_pos = 0
            if code in (57, 71):
                _url, table_pos = read_c_string(payload, table_pos, version)
                if code == 71:
                    table_pos += 2  # ImportAssets2 reserved bytes
            if table_pos + 2 > len(payload):
                raise ValueError(f"truncated asset table tag {code}")
            count = struct.unpack_from("<H", payload, table_pos)[0]
            table_pos += 2
            for _ in range(count):
                if table_pos + 2 > len(payload):
                    raise ValueError(f"truncated asset table entry in tag {code}")
                character_ids.add(struct.unpack_from("<H", payload, table_pos)[0])
                table_pos += 2
                _symbol_name, table_pos = read_c_string(payload, table_pos, version)
        if code in (26, 70):
            parsed = parse_place_object(code, payload, version)
            if parsed["name"]:
                instance_names.add(parsed["name"])
            if parsed["character_id"] is not None:
                character_ids.add(parsed["character_id"])
            if container_depth == 0:
                root_depths.add(parsed["depth"])
            if parsed["clip_actions"]:
                clip_records += len(parsed["clip_actions"])
                if code == 26:
                    po2_events += 1
                else:
                    po3_events += 1
        elif code in (4, 5) and len(payload) >= 4:
            character_id, depth = struct.unpack_from("<HH", payload, 0)
            character_ids.add(character_id)
            if container_depth == 0:
                root_depths.add(depth)
        elif container_depth == 0 and code == 28 and len(payload) >= 2:
            root_depths.add(struct.unpack_from("<H", payload, 0)[0])

    return character_ids, root_depths, instance_names, {
        "placeobject2_event_anchors": po2_events,
        "placeobject3_event_anchors": po3_events,
        "existing_clip_action_records": clip_records,
    }


def choose_unused(values: set[int], label: str) -> int:
    for candidate in range(0xFFFF, 0, -1):
        if candidate not in values:
            return candidate
    raise ValueError(f"no unused {label} remains")


def choose_observer_depth(used_depths: set[int]) -> int:
    """Prefer a high free slot below the existing root depth high-water mark."""
    if used_depths:
        high_water = max(used_depths)
        for candidate in range(min(0xFFFF, high_water - 1), 0, -1):
            if candidate not in used_depths:
                return candidate
    return choose_unused(used_depths, "root timeline depth")


def choose_instance_name(names: set[str]) -> str:
    base = "__qaObserver"
    if base not in names:
        return base
    suffix = 1
    while f"{base}_{suffix}" in names:
        suffix += 1
    return f"{base}_{suffix}"


def encode_clip_actions(actions: bytes, version: int) -> bytes:
    width = 2 if version <= 5 else 4
    flags = ENTER_FRAME.to_bytes(width, "little")
    return (
        b"\x00\x00" + flags + flags + struct.pack("<I", len(actions))
        + actions + bytes(width)
    )


def make_empty_observer_sprite(character_id: int) -> bytes:
    sprite_timeline = encode_tag(1, b"") + encode_tag(0, b"")
    return encode_tag(39, struct.pack("<HH", character_id, 1) + sprite_timeline)


def make_observer_placement(
    character_id: int, depth: int, instance_name: str, actions: bytes, version: int
) -> bytes:
    flags = 0x80 | 0x20 | 0x02  # HasClipActions | HasName | HasCharacter
    payload = (
        bytes([flags]) + struct.pack("<HH", depth, character_id)
        + instance_name.encode("ascii") + b"\x00"
        + encode_clip_actions(actions, version)
    )
    return encode_tag(26, payload)


def make_observer_move(depth: int) -> bytes:
    return encode_tag(26, b"\x01" + struct.pack("<H", depth))


def decode_swf(movie: bytes) -> tuple[bytes, bytes, int]:
    if len(movie) < 8:
        raise ValueError("truncated SWF header")
    signature, version = movie[:3], movie[3]
    expected = struct.unpack_from("<I", movie, 4)[0]
    if signature == b"FWS":
        body = movie[8:]
    elif signature == b"CWS":
        body = zlib.decompress(movie[8:])
    elif signature == b"ZWS":
        raise ValueError("ZWS/LZMA is unsupported; provide FWS or CWS")
    else:
        raise ValueError(f"unsupported SWF signature: {signature!r}")
    if len(body) + 8 != expected:
        raise ValueError("SWF FileLength does not match decoded body")
    if version < 5:
        raise ValueError(f"Flash version {version} is too old for clip EnterFrame actions")
    return signature, body, version


def rect_and_frame_header_end(body: bytes) -> tuple[int, int]:
    if not body:
        raise ValueError("missing SWF frame header")
    rect_bits = body[0] >> 3
    rect_size = (5 + 4 * rect_bits + 7) // 8
    first_tag = rect_size + 4
    if first_tag > len(body):
        raise ValueError("truncated RECT/frame header")
    frame_count = struct.unpack_from("<H", body, rect_size + 2)[0]
    return first_tag, frame_count


def instrument_movie(movie: bytes, fields: list[tuple[str, str]], label: str) -> tuple[bytes, dict]:
    signature, body, version = decode_swf(movie)
    source_sha256 = hashlib.sha256(movie).hexdigest()
    first_tag, declared_frames = rect_and_frame_header_end(body)
    original_root_tags = body[first_tag:]

    inventory = inspect_nested_bytecode(original_root_tags)
    character_ids, root_depths, instance_names, event_inventory = scan_movie_usage(
        original_root_tags, version
    )
    character_id = choose_unused(character_ids, "CharacterID")
    depth = choose_observer_depth(root_depths)
    instance_name = choose_instance_name(instance_names)
    actions = observer_actions(fields, label, source_sha256)
    sprite_definition = make_empty_observer_sprite(character_id)
    first_placement = make_observer_placement(
        character_id, depth, instance_name, actions, version
    )
    move_placement = make_observer_move(depth)

    output = bytearray(body[:first_tag])
    output += sprite_definition
    cursor = first_tag
    frame = 0
    saw_end = False
    while cursor < len(body):
        start = cursor
        if cursor + 2 > len(body):
            raise ValueError("truncated root tag header")
        header = struct.unpack_from("<H", body, cursor)[0]
        cursor += 2
        code, short_length = header >> 6, header & 0x3F
        if short_length == 0x3F:
            if cursor + 4 > len(body):
                raise ValueError("truncated extended root tag length")
            payload_length = struct.unpack_from("<I", body, cursor)[0]
            cursor += 4
        else:
            payload_length = short_length
        payload_end = cursor + payload_length
        if payload_end > len(body):
            raise ValueError(f"root tag {code} exceeds SWF body")
        if code == 1:
            frame += 1
            output += first_placement if frame == 1 else move_placement
        output += body[start:payload_end]
        cursor = payload_end
        if code == 0:
            saw_end = True
            if cursor != len(body):
                raise ValueError("unexpected bytes after root End tag")
            break

    if not saw_end:
        raise ValueError("root timeline has no End tag")
    if frame != declared_frames or frame == 0:
        raise ValueError(f"root frame count mismatch: header={declared_frames}, tags={frame}")

    rewritten_body = bytes(output)
    if signature == b"CWS":
        rewritten_movie = (
            b"CWS" + bytes([version]) + struct.pack("<I", len(rewritten_body) + 8)
            + zlib.compress(rewritten_body, level=9)
        )
    else:
        rewritten_movie = (
            b"FWS" + bytes([version]) + struct.pack("<I", len(rewritten_body) + 8)
            + rewritten_body
        )

    report = {
        **inventory,
        **event_inventory,
        "format": "QA_OBSERVER_V2",
        "label": label,
        "source_sha256": source_sha256,
        "observer_sha256": hashlib.sha256(rewritten_movie).hexdigest(),
        "swf_version": version,
        "root_frames_instrumented": frame,
        "observer_character_id": character_id,
        "observer_depth": depth,
        "observer_depth_strategy": "highest unused slot below root high-water mark; high free fallback when no lower slot exists",
        "observer_instance_name": instance_name,
        "observer_event": "ClipEventEnterFrame",
        "clip_event_flag_width_bits": 16 if version <= 5 else 32,
        "observer_placements": frame,
        "fields": [{"name": key, "path": path} for key, path in fields],
        "injection": "empty DefineSprite + persistent PlaceObject2 clip EnterFrame; Move placement on subsequent root frames",
        "actions": ["ActionPush", "ActionGetVariable", "ActionGetMember",
                    "ActionStringAdd", "ActionTrace", "ActionEnd"],
    }
    return rewritten_movie, report


def publish(output: Path, movie: bytes, source: Path) -> Path:
    output = output.expanduser()
    output.parent.mkdir(parents=True, exist_ok=True)
    output = output.parent.resolve() / output.name
    if output.resolve() == source.resolve():
        raise ValueError("refusing to overwrite source SWF")
    if output.exists() and source.exists() and output.samefile(source):
        raise ValueError("output is a hard-link alias of source SWF")
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(
            dir=output.parent, prefix=".qa-observer-", suffix=".swf", delete=False
        ) as stream:
            temporary = Path(stream.name)
            stream.write(movie)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, output)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)
    return output


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=Path, help="original FWS/CWS SWF")
    parser.add_argument("--out", required=True, type=Path, help="derived QA-only SWF")
    parser.add_argument("--fields", required=True, help="JSON object name:path or @JSON-file")
    parser.add_argument("--label", default="QA_STATE", help="trace label")
    args = parser.parse_args()
    try:
        if not LABEL.fullmatch(args.label):
            raise ValueError("--label must be 1-48 ASCII letters, digits, dot, underscore or dash")
        source = args.source.expanduser().resolve(strict=True)
        fields = parse_fields(args.fields)
        derived, report = instrument_movie(source.read_bytes(), fields, args.label)
        output = publish(args.out, derived, source)
        report["output"] = str(output)
        print(json.dumps(report, sort_keys=True))
    except (OSError, ValueError, zlib.error, struct.error) as exc:
        parser.exit(2, f"{parser.prog}: {exc}\n")


if __name__ == "__main__":
    main()
