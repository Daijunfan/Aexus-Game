#!/usr/bin/env python3
"""Deterministic AVM1 bytecode patcher & live JS<->AVM1 bridge builder for Nitrome's Mutiny (2008).

Builds OriginalPlayer/live.swf from the untouched OriginalPlayer/original.swf:
  1. Preserves 100% authentic original gameplay by default (cheats start OFF unless toggled).
  2. Injects a bidirectional AVM1 <-> JavaScript ExternalInterface bridge (`mutinyBridge` callback
     + `__mutinyOnAVM1State` telemetry) in Frame 0 DoAction with ZERO reload required:
     - `setInfHP` ("1"|"0"): Real-time Team 1 (Red Pirate crew) invincibility against explosions,
       cannonballs, sweeping flames, boulders, anchors, mines, and tidal waves; turning OFF
       immediately restores normal HP damage in the middle of the current turn.
     - `setInfAmmo` ("1"|"0"): Real-time unlock of all 15 original weapons with infinite ammo (`∞`)
       on all active Team 1 pirates; turning OFF immediately restores each pirate's exact pre-cheat
       weapon inventory and ammo counts (and cleanly unequips any unfired non-owned weapon).
     - `setAllLevels` ("1"|"0"): Unlocks all 15 single-player Treasure Map levels (1..15) and all
       18 two-player hotseat arenas (16..33) in SharedObject & NitromeGame, live-refreshing map
       buttons (`_root.ls_1..ls_15`) in-place without reloading; turning OFF restores prior progress.
     - `jump` ("1".."33" | "map1p" | "map2p" | "title"): Direct zero-reload level / screen jump.
     - `getState`: Synchronous JSON state snapshot for UI & automated headless verification.
"""
from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import struct
import tempfile
from typing import Callable
import zlib

ROOT = Path(__file__).resolve().parents[2]
PLAYER = ROOT / "OriginalPlayer"
ORIGINAL_SWF = PLAYER / "original.swf"
LIVE_SWF = PLAYER / "live.swf"

EXPECTED_ORIGINAL_SHA256 = "85e108e8bd5b14edc46963fc733f4f8f6175c9f9bd9ee70bd28dfc74fd8b3ba1"
CHARACTER_CID = 2035

# Exact 5x3 Weapon Drawer visual order in Sprite 1858 (Row 1..3, Left..Right)
ALL_15_WEAPONS = [
    "cherryBomb",
    "boulder",
    "dynamite",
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
        raise ValueError(f"Uncompressed SWF size mismatch: {len(body) + 8} != {declared}")
    nbits = body[0] >> 3
    rect_bytes = (5 + 4 * nbits + 7) // 8
    header_end = rect_bytes + 4
    return body[:header_end], body[header_end:]


def encode_swf(header: bytes, tags: bytes) -> bytes:
    body = header + tags
    return b"CWS\x08" + struct.pack("<I", len(body) + 8) + zlib.compress(body, 9)


def push_raw(*items: bytes) -> bytes:
    payload = b"".join(items)
    return b"\x96" + struct.pack("<H", len(payload)) + payload


def p_str(s: str) -> bytes:
    return b"\x00" + s.encode("latin1") + b"\x00"


def p_null() -> bytes:
    return b"\x02"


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


class AVM1Builder:
    """Symbolic AVM1 bytecode assembler with label relocation and DefineFunction2 support."""

    def __init__(self, cpool: dict[str, int] | None = None) -> None:
        self.cpool = cpool
        self.chunks: list[tuple[str, object]] = []

    def val(self, v: object) -> bytes:
        if isinstance(v, tuple) and len(v) == 2 and v[0] == "reg":
            return p_reg(int(v[1]))
        if v is None:
            return p_null()
        if v == ("undef",):
            return p_undef()
        if isinstance(v, bool):
            return p_bool(v)
        if isinstance(v, int):
            return p_i32(v)
        if isinstance(v, str):
            if self.cpool is not None and v in self.cpool:
                return p_cp(self.cpool[v])
            return p_str(v)
        raise TypeError(f"Unsupported AVM1 push value: {v!r}")

    def emit(self, raw: bytes) -> "AVM1Builder":
        self.chunks.append(("raw", raw))
        return self

    def push(self, *vals: object) -> "AVM1Builder":
        # Chunk push payloads under 16KB for cleanliness
        encoded = [self.val(v) for v in vals]
        return self.emit(push_raw(*encoded))

    def pop(self) -> "AVM1Builder":
        return self.emit(b"\x17")

    def add2(self) -> "AVM1Builder":
        return self.emit(b"\x47")

    def sub(self) -> "AVM1Builder":
        return self.emit(b"\x0b")

    def less2(self) -> "AVM1Builder":
        return self.emit(b"\x48")

    def greater(self) -> "AVM1Builder":
        return self.emit(b"\x67")

    def eq2(self) -> "AVM1Builder":
        return self.emit(b"\x49")

    def lnot(self) -> "AVM1Builder":
        return self.emit(b"\x12")

    def inc(self) -> "AVM1Builder":
        return self.emit(b"\x50")

    def to_num(self) -> "AVM1Builder":
        return self.emit(b"\x4a")

    def dup(self) -> "AVM1Builder":
        return self.emit(b"\x4c")

    def get_var(self, name: str) -> "AVM1Builder":
        return self.push(name).emit(b"\x1c")

    def set_var(self) -> "AVM1Builder":
        return self.emit(b"\x1d")

    def get_member(self) -> "AVM1Builder":
        return self.emit(b"\x4e")

    def set_member(self) -> "AVM1Builder":
        return self.emit(b"\x4f")

    def delete_member(self) -> "AVM1Builder":
        return self.emit(b"\x3a")

    def call_method(self) -> "AVM1Builder":
        return self.emit(b"\x52")

    def call_func(self) -> "AVM1Builder":
        return self.emit(b"\x3d")

    def new_object(self) -> "AVM1Builder":
        return self.emit(b"\x40")

    def init_array(self) -> "AVM1Builder":
        return self.emit(b"\x42")

    def init_object(self) -> "AVM1Builder":
        return self.emit(b"\x43")

    def ret(self) -> "AVM1Builder":
        return self.emit(b"\x3e")

    def store_reg(self, r: int) -> "AVM1Builder":
        return self.emit(b"\x87\x01\x00" + bytes([r]))

    def label(self, name: str) -> "AVM1Builder":
        self.chunks.append(("label", name))
        return self

    def jump(self, label: str) -> "AVM1Builder":
        self.chunks.append(("jump", label))
        return self

    def if_true(self, label: str) -> "AVM1Builder":
        self.chunks.append(("if", label))
        return self

    def if_false(self, label: str) -> "AVM1Builder":
        return self.lnot().if_true(label)

    def define_func2(
        self,
        reg_count: int,
        params: list[tuple[int, str]],
        flags: int,
        build_body: Callable[["AVM1Builder"], None],
        name: str = "",
    ) -> "AVM1Builder":
        sub = AVM1Builder(self.cpool)
        build_body(sub)
        body_bytes = sub.assemble()
        hdr = bytearray()
        hdr += name.encode("latin1") + b"\x00"
        hdr += struct.pack("<HBH", len(params), reg_count, flags)
        for r, pname in params:
            hdr += bytes([r]) + pname.encode("latin1") + b"\x00"
        hdr += struct.pack("<H", len(body_bytes))
        return self.emit(b"\x8e" + struct.pack("<H", len(hdr)) + bytes(hdr) + body_bytes)

    def get_path(self, root_var: str, *members: str) -> "AVM1Builder":
        self.get_var(root_var)
        for m in members:
            self.push(m).get_member()
        return self

    def assemble(self) -> bytes:
        labels: dict[str, int] = {}
        pos = 0
        for kind, val in self.chunks:
            if kind == "label":
                labels[str(val)] = pos
            elif kind == "raw":
                pos += len(val)  # type: ignore[arg-type]
            elif kind in ("jump", "if"):
                pos += 5

        out = bytearray()
        pos = 0
        for kind, val in self.chunks:
            if kind == "label":
                continue
            if kind == "raw":
                b = bytes(val)  # type: ignore[arg-type]
                out += b
                pos += len(b)
            elif kind in ("jump", "if"):
                target = labels[str(val)]
                end = pos + 5
                off = target - end
                if not (-32768 <= off <= 32767):
                    raise ValueError(f"Branch offset out of range for label {val}: {off}")
                op = b"\x99" if kind == "jump" else b"\x9d"
                out += op + struct.pack("<Hh", 2, off)
                pos = end
        return bytes(out)


def build_frame0_bridge() -> bytes:
    """Builds the live AVM1 <-> JS bridge appended to Frame 0 DoAction."""
    pool_strings = [
        "_global",
        "_root",
        "__mutinyInfHP",
        "__mutinyInfAmmo",
        "__mutinyAllUnlocked",
        "__mutinyBlockedHits",
        "__mutinyNormalHits",
        "__mutinyReloadGen",
        "__mutinyAll15",
        "__mutinySavedLevels",
        "__mutinyApplyChar",
        "__mutinyOnSetWeapons",
        "__mutinySyncAmmo",
        "__mutinySetAllLevels",
        "__mutinyGetState",
        "__mutinyPushState",
        "__mutinyJump",
        "__mutinyDispatch",
        "com",
        "nitrome",
        "throwgame",
        "Controller",
        "teams",
        "characters",
        "length",
        "team",
        "number",
        "_isTeam1",
        "_ammoCheated",
        "_savedHas",
        "_savedInf",
        "hasWeapons",
        "infiniteWeapons",
        "concat",
        "equippedWeapon",
        "fired",
        "thrown",
        "weaponType",
        "equippedWeaponIndex",
        "firstIndexOfWeapon",
        "unequip",
        "weaponSelected",
        "redPirate",
        "redPirateCaptain",
        "bluePirate",
        "bluePirateCaptain",
        "aiControlled",
        "SharedObject",
        "getLocal",
        "so_mutiny1",
        "data",
        "levels_unlocked",
        "flush",
        "ng",
        "setLevelUnlocked",
        "getLevelUnlocked",
        "ls_",
        "onRollOver",
        "onRollOut",
        "onPress",
        "gotoAndStop",
        "up",
        "pirate_clip",
        "Color",
        "setTransform",
        "ra",
        "rb",
        "ga",
        "gb",
        "ba",
        "bb",
        "aa",
        "ab",
        "init",
        "_currentframe",
        "game_type",
        "selected_level",
        "score",
        "currentTeam",
        "selectedCharacter",
        "health",
        "getTotalHealth",
        "holder",
        "onEnterFrame",
        "endGame",
        "changeLevel",
        "tileSystem",
        "panToCharacter",
        "content",
        "_x",
        "_y",
        "_xmouse",
        "_ymouse",
        "isNaN",
        "x",
        "y",
        "speechBubble",
        "popup",
        "show",
        "Math",
        "round",
        "alive",
        "level_select_1p",
        "level_select_2p",
        "title_screen",
        "game_select",
        "game",
        "tt",
        "next_frame",
        "next_frame_function",
        "stop",
        "flash",
        "external",
        "ExternalInterface",
        "call",
        "addCallback",
        "mutinyBridge",
        "__mutinyOnAVM1State",
        "getState",
        "setInfHP",
        "setInfAmmo",
        "setAllLevels",
        "setGod",
        "jump",
        "map1p",
        "map2p",
        "title",
        *ALL_15_WEAPONS,
    ]
    # Deduplicate preserving order
    seen: dict[str, int] = {}
    dedup: list[str] = []
    for s in pool_strings:
        if s not in seen:
            seen[s] = len(dedup)
            dedup.append(s)

    cp_payload = struct.pack("<H", len(dedup)) + b"".join(s.encode("latin1") + b"\x00" for s in dedup)
    cp_op = b"\x88" + struct.pack("<H", len(cp_payload)) + cp_payload

    b = AVM1Builder(seen)
    b.emit(cp_op)

    def set_global_prop(prop: str, val_fn: Callable[[AVM1Builder], None]) -> None:
        b.get_var("_global").push(prop)
        val_fn(b)
        b.set_member()

    set_global_prop("__mutinyInfHP", lambda x: x.push(False))
    set_global_prop("__mutinyInfAmmo", lambda x: x.push(False))
    set_global_prop("__mutinyAllUnlocked", lambda x: x.push(False))
    set_global_prop("__mutinyBlockedHits", lambda x: x.push(0))
    set_global_prop("__mutinyNormalHits", lambda x: x.push(0))
    set_global_prop("__mutinyReloadGen", lambda x: x.push(1))

    def push_all15(x: AVM1Builder) -> None:
        # Note: AVM1 InitArray pops count, then pops elements in reverse (top of stack -> index 0)!
        for w in reversed(ALL_15_WEAPONS):
            x.push(w)
        x.push(len(ALL_15_WEAPONS)).init_array()

    set_global_prop("__mutinyAll15", push_all15)

    # 1. _global.__mutinyApplyChar(r2: ch)
    def build_apply_char(f: AVM1Builder) -> None:
        r_ch = ("reg", 2)
        r_idx = ("reg", 3)
        f.push(r_ch, None).eq2().if_true("ret_done")
        # Human pirate check: Team 1 in 1P/2P, plus Team 2 human player in 2P hotseat (never AI teams)
        f.push(r_ch, "_isTeam1").get_member().push(True).eq2().if_true("team_ok")
        f.push(r_ch, "team").get_member().push(None).eq2().if_true("ret_done")
        f.push(r_ch, "team").get_member().push("aiControlled").get_member().push(True).eq2().if_true("ret_done")
        f.push(r_ch, "team").get_member().push("number").get_member().push(1).eq2().if_true("team_ok")
        f.get_path("_root", "game_type").push(2).eq2().if_false("ret_done")
        f.label("team_ok")

        f.get_path("_global", "__mutinyInfAmmo").push(True).eq2().if_false("disable_branch")

        # Enable branch: snapshot pre-cheat weapons if !_ammoCheated
        f.push(r_ch, "_ammoCheated").get_member().push(True).eq2().if_true("already_snap")
        f.push(r_ch, "_savedHas", 0, r_ch, "hasWeapons").get_member().push("concat").call_method().set_member()
        f.push(r_ch, "_savedInf", 0, r_ch, "infiniteWeapons").get_member().push("concat").call_method().set_member()
        f.push(r_ch, "_ammoCheated", True).set_member()
        f.label("already_snap")

        f.push(r_ch, "hasWeapons", 0).get_path("_global", "__mutinyAll15").push("concat").call_method().set_member()
        f.push(r_ch, "infiniteWeapons", 0).get_path("_global", "__mutinyAll15").push("concat").call_method().set_member()

        # Keep equippedWeaponIndex valid if an unfired weapon is currently equipped
        f.push(r_ch, "equippedWeapon").get_member().push(None).eq2().if_true("ret_done")
        f.push(r_ch, "equippedWeapon").get_member().push("fired").get_member().push(True).eq2().if_true("ret_done")
        f.push(r_ch, "equippedWeaponIndex")
        f.push(r_ch, "equippedWeapon").get_member().push("weaponType").get_member()
        f.push(1, r_ch, "firstIndexOfWeapon").call_method()
        f.set_member()
        f.jump("ret_done")

        # Disable branch: restore _savedHas & _savedInf if _ammoCheated == true
        f.label("disable_branch")
        f.push(r_ch, "_ammoCheated").get_member().push(True).eq2().if_false("ret_done")
        f.push(r_ch, "hasWeapons", 0, r_ch, "_savedHas").get_member().push("concat").call_method().set_member()
        f.push(r_ch, "infiniteWeapons", 0, r_ch, "_savedInf").get_member().push("concat").call_method().set_member()
        f.push(r_ch, "_ammoCheated", False).set_member()

        # If an unfired weapon is equipped, either re-index or unequip if no longer owned
        f.push(r_ch, "equippedWeapon").get_member().push(None).eq2().if_true("ret_done")
        f.push(r_ch, "equippedWeapon").get_member().push("fired").get_member().push(True).eq2().if_true("ret_done")
        f.push(r_ch, "equippedWeapon").get_member().push("thrown").get_member().push(True).eq2().if_true("ret_done")
        f.push(r_ch, "equippedWeapon").get_member().push("weaponType").get_member()
        f.push(1, r_ch, "firstIndexOfWeapon").call_method()
        f.store_reg(3).pop()
        f.push(r_idx, 0).less2().if_false("reindex_ok")
        f.push(0, r_ch, "unequip").call_method().pop()
        f.push(r_ch, "weaponSelected", False).set_member()
        f.jump("ret_done")
        f.label("reindex_ok")
        f.push(r_ch, "equippedWeaponIndex", r_idx).set_member()

        f.label("ret_done")
        f.push(("undef",)).ret()

    set_global_prop("__mutinyApplyChar", lambda x: x.define_func2(4, [(2, "ch")], 0, build_apply_char))

    # 2. _global.__mutinyOnSetWeapons(r2: ch, r3: charType)
    def build_on_set_weapons(f: AVM1Builder) -> None:
        r_ch = ("reg", 2)
        r_tp = ("reg", 3)
        f.push(r_tp, "redPirate").eq2().if_true("mark_t1")
        f.push(r_tp, "redPirateCaptain").eq2().if_true("mark_t1")
        f.push(r_tp, "bluePirate").eq2().if_true("mark_t1")
        f.push(r_tp, "bluePirateCaptain").eq2().if_true("mark_t1")
        f.push(r_ch, "_isTeam1", False).set_member()
        f.jump("after_mark")
        f.label("mark_t1")
        f.push(r_ch, "_isTeam1", True).set_member()
        f.label("after_mark")
        f.push(r_ch, "_ammoCheated", False).set_member()
        f.push(r_ch, 1).get_var("_global").push("__mutinyApplyChar").call_method().pop()
        f.push(("undef",)).ret()

    set_global_prop("__mutinyOnSetWeapons", lambda x: x.define_func2(4, [(2, "ch"), (3, "tp")], 0, build_on_set_weapons))

    # 3. _global.__mutinySyncAmmo() — syncs Team 1 (and human Team 2 in 2P hotseat)
    def build_sync_ammo(f: AVM1Builder) -> None:
        r_chars = ("reg", 2)
        r_i = ("reg", 3)
        r_t = ("reg", 4)
        f.push(0).store_reg(4).pop()
        f.label("team_loop")
        f.push(r_t, 2).less2().if_false("sync_done")
        f.get_path("com", "nitrome", "throwgame", "Controller", "teams").push(r_t).get_member().push(None).eq2().if_true("next_team")
        f.get_path("com", "nitrome", "throwgame", "Controller", "teams").push(r_t).get_member().push("aiControlled").get_member().push(True).eq2().if_true("next_team")
        f.get_path("com", "nitrome", "throwgame", "Controller", "teams").push(r_t).get_member()
        f.push("characters").get_member().store_reg(2).pop()
        f.push(r_chars, None).eq2().if_true("next_team")
        f.push(0).store_reg(3).pop()
        f.label("sync_loop")
        f.push(r_i, r_chars, "length").get_member().less2().if_false("next_team")
        f.push(r_chars, r_i).get_member().push(1).get_var("_global").push("__mutinyApplyChar").call_method().pop()
        f.push(r_i).inc().store_reg(3).pop()
        f.jump("sync_loop")
        f.label("next_team")
        f.push(r_t).inc().store_reg(4).pop()
        f.jump("team_loop")
        f.label("sync_done")
        f.push(("undef",)).ret()

    set_global_prop("__mutinySyncAmmo", lambda x: x.define_func2(5, [], 0, build_sync_ammo))

    # 4. _global.__mutinySetAllLevels(r2: unlockFlag)
    def build_set_levels(f: AVM1Builder) -> None:
        r_flag = ("reg", 2)
        r_so = ("reg", 3)
        r_i = ("reg", 4)
        r_btn = ("reg", 5)
        r_col = ("reg", 6)

        # Ensure SharedObject levels_unlocked array exists
        f.push(1, 1).get_path("_root", "ng").push("getLevelUnlocked").call_method().pop()
        f.push("so_mutiny1", 1).get_var("SharedObject").push("getLocal").call_method().store_reg(3).pop()

        f.push(r_flag, True).eq2().if_false("lock_restore")
        # Save original levels_unlocked snapshot before unlocking
        f.get_path("_global", "__mutinyAllUnlocked").push(True).eq2().if_true("do_unlock_loop")
        f.get_var("_global").push("__mutinySavedLevels")
        f.push(0, r_so, "data").get_member().push("levels_unlocked").get_member().push("concat").call_method()
        f.set_member()
        f.get_var("_global").push("__mutinyAllUnlocked", True).set_member()

        f.label("do_unlock_loop")
        f.push(1).store_reg(4).pop()
        f.label("ul_loop")
        f.push(r_i, 33).greater().if_true("refresh_map")
        f.push(r_i, 1).get_path("_root", "ng").push("setLevelUnlocked").call_method().pop()
        f.push(r_i).inc().store_reg(4).pop()
        f.jump("ul_loop")

        f.label("lock_restore")
        f.get_path("_global", "__mutinyAllUnlocked").push(True).eq2().if_false("set_ul_false")
        f.get_path("_global", "__mutinySavedLevels").push(None).eq2().if_true("set_ul_false")
        f.push(r_so, "data").get_member().push("levels_unlocked")
        f.push(0).get_path("_global", "__mutinySavedLevels").push("concat").call_method()
        f.set_member()
        f.push(0, r_so, "flush").call_method().pop()
        f.label("set_ul_false")
        f.get_var("_global").push("__mutinyAllUnlocked", False).set_member()

        # Live-refresh _root.ls_1 .. _root.ls_15 if present on level_select_1p!
        f.label("refresh_map")
        f.push(1).store_reg(4).pop()
        f.label("btn_loop")
        f.push(r_i, 15).greater().if_true("levels_done")
        f.get_var("_root").push("ls_", r_i).add2().get_member().store_reg(5).pop()
        f.push(r_btn, None).eq2().if_true("next_btn")
        f.push(r_btn, "onRollOver").delete_member().pop()
        f.push(r_btn, "onRollOut").delete_member().pop()
        f.push(r_btn, "onPress").delete_member().pop()
        f.push("up", 1, r_btn, "gotoAndStop").call_method().pop()
        f.push(r_btn, "pirate_clip").get_member().push(1, "Color").new_object().store_reg(6).pop()
        # {ra:100, rb:0, ga:100, gb:0, ba:100, bb:0, aa:100, ab:0}
        f.push("ra", 100, "rb", 0, "ga", 100, "gb", 0, "ba", 100, "bb", 0, "aa", 100, "ab", 0, 8).init_object()
        f.push(1, r_col, "setTransform").call_method().pop()
        f.push(0, r_btn, "init").call_method().pop()
        f.label("next_btn")
        f.push(r_i).inc().store_reg(4).pop()
        f.jump("btn_loop")

        f.label("levels_done")
        f.push(("undef",)).ret()

    set_global_prop("__mutinySetAllLevels", lambda x: x.define_func2(7, [(2, "flag")], 0, build_set_levels))

    # 5. _global.__mutinyGetState() -> JSON string
    def build_get_state(f: AVM1Builder) -> None:
        r_u1 = ("reg", 2)
        r_u2 = ("reg", 3)
        r_i = ("reg", 4)
        r_t1hp = ("reg", 5)
        r_t2hp = ("reg", 6)
        r_sel = ("reg", 7)
        r_shp = ("reg", 8)
        r_swc = ("reg", 9)
        r_sic = ("reg", 10)
        r_c0x = ("reg", 11)
        r_c0y = ("reg", 12)
        r_ch0 = ("reg", 13)
        r_ct = ("reg", 14)

        f.push(0).store_reg(14).pop()

        f.push(0).store_reg(2).pop()
        f.push(1).store_reg(4).pop()
        f.label("c1_loop")
        f.push(r_i, 15).greater().if_true("c1_done")
        f.push(r_i, 1).get_path("_root", "ng").push("getLevelUnlocked").call_method().push(True).eq2().if_false("c1_next")
        f.push(r_u1).inc().store_reg(2).pop()
        f.label("c1_next")
        f.push(r_i).inc().store_reg(4).pop()
        f.jump("c1_loop")
        f.label("c1_done")

        f.push(0).store_reg(3).pop()
        f.push(16).store_reg(4).pop()
        f.label("c2_loop")
        f.push(r_i, 33).greater().if_true("c2_done")
        f.push(r_i, 1).get_path("_root", "ng").push("getLevelUnlocked").call_method().push(True).eq2().if_false("c2_next")
        f.push(r_u2).inc().store_reg(3).pop()
        f.label("c2_next")
        f.push(r_i).inc().store_reg(4).pop()
        f.jump("c2_loop")
        f.label("c2_done")

        f.push(-1).store_reg(5).pop()
        f.push(-1).store_reg(6).pop()
        f.get_path("com", "nitrome", "throwgame", "Controller", "holder", "onEnterFrame").push(None).eq2().if_true("no_battle")
        f.get_path("com", "nitrome", "throwgame", "Controller", "teams").push(0).get_member().push(None).eq2().if_true("chk_t2")
        f.push(0).get_path("com", "nitrome", "throwgame", "Controller", "teams").push(0).get_member().push("getTotalHealth").call_method().store_reg(5).pop()
        f.label("chk_t2")
        f.get_path("com", "nitrome", "throwgame", "Controller", "teams").push(1).get_member().push(None).eq2().if_true("chk_sel")
        f.push(0).get_path("com", "nitrome", "throwgame", "Controller", "teams").push(1).get_member().push("getTotalHealth").call_method().store_reg(6).pop()
        f.label("chk_sel")

        f.push(-1).store_reg(8).pop()
        f.push(-1).store_reg(9).pop()
        f.push(-1).store_reg(10).pop()
        f.push(-1).store_reg(11).pop()
        f.push(-1).store_reg(12).pop()

        # Compute stage coordinates (c0x, c0y) of first alive pirate on screen in teams[0].characters
        f.get_path("com", "nitrome", "throwgame", "Controller", "teams").push(0).get_member().push("characters").get_member().push(0).get_member().store_reg(13).pop()
        f.push(r_ch0, None).eq2().if_true("after_c0")
        f.push(r_ch0, "x").get_member().get_path("com", "nitrome", "throwgame", "Controller", "content", "_x").add2()
        f.push(1).get_var("Math").push("round").call_method().store_reg(11).pop()
        f.push(r_c0x, 1, "isNaN").call_func().push(True).eq2().if_false("x_ok")
        f.push(-1).store_reg(11).pop()
        f.label("x_ok")
        f.push(r_ch0, "y").get_member().get_path("com", "nitrome", "throwgame", "Controller", "content", "_y").add2()
        f.push(1).get_var("Math").push("round").call_method().store_reg(12).pop()
        f.push(r_c0y, 1, "isNaN").call_func().push(True).eq2().if_false("after_c0")
        f.push(-1).store_reg(12).pop()
        f.label("after_c0")

        f.get_path("com", "nitrome", "throwgame", "Controller", "currentTeam", "number").store_reg(14).pop()
        f.get_path("com", "nitrome", "throwgame", "Controller", "currentTeam", "selectedCharacter").store_reg(7).pop()
        f.push(r_sel, None).eq2().if_true("after_battle")
        f.push(r_sel, "health").get_member().store_reg(8).pop()
        f.push(r_sel, "hasWeapons").get_member().push("length").get_member().store_reg(9).pop()
        f.push(r_sel, "infiniteWeapons").get_member().push("length").get_member().store_reg(10).pop()
        f.jump("after_battle")

        f.label("no_battle")
        f.push(-1).store_reg(8).pop()
        f.push(-1).store_reg(9).pop()
        f.push(-1).store_reg(10).pop()
        f.push(-1).store_reg(11).pop()
        f.push(-1).store_reg(12).pop()

        f.label("after_battle")
        # Build JSON string cleanly
        f.push('{"frame":').get_path("_root", "_currentframe").add2()
        f.push(',"gameType":').add2().get_path("_root", "game_type").add2()
        f.push(',"level":').add2().get_path("_root", "selected_level").add2()
        f.push(',"infHP":').add2()
        f.get_path("_global", "__mutinyInfHP").push(True).eq2().if_false("hp_f")
        f.push("true").jump("hp_j")
        f.label("hp_f")
        f.push("false")
        f.label("hp_j")
        f.add2()

        f.push(',"infAmmo":').add2()
        f.get_path("_global", "__mutinyInfAmmo").push(True).eq2().if_false("am_f")
        f.push("true").jump("am_j")
        f.label("am_f")
        f.push("false")
        f.label("am_j")
        f.add2()

        f.push(',"allUnlocked":').add2()
        f.get_path("_global", "__mutinyAllUnlocked").push(True).eq2().if_false("ul_f")
        f.push("true").jump("ul_j")
        f.label("ul_f")
        f.push("false")
        f.label("ul_j")
        f.add2()

        f.push(',"u1p":').add2().push(r_u1).add2()
        f.push(',"u2p":').add2().push(r_u2).add2()
        f.push(',"t1hp":').add2().push(r_t1hp).add2()
        f.push(',"t2hp":').add2().push(r_t2hp).add2()
        f.push(',"selHP":').add2().push(r_shp).add2()
        f.push(',"selWeaps":').add2().push(r_swc).add2()
        f.push(',"selInf":').add2().push(r_sic).add2()
        f.push(',"c0x":').add2().push(r_c0x).add2()
        f.push(',"c0y":').add2().push(r_c0y).add2()
        f.push(',"ct":').add2().push(r_ct).add2()
        f.push(',"speech":').add2()
        f.get_path("com", "nitrome", "throwgame", "Controller", "speechBubble").push(None).eq2().if_true("sp_f")
        f.push("true").jump("sp_j")
        f.label("sp_f")
        f.push("false")
        f.label("sp_j")
        f.add2()
        f.push(',"blockedHits":').add2().get_path("_global", "__mutinyBlockedHits").add2()
        f.push(',"normalHits":').add2().get_path("_global", "__mutinyNormalHits").add2()
        f.push(',"reloadGen":').add2().get_path("_global", "__mutinyReloadGen").add2()
        f.push("}").add2()
        f.ret()

    set_global_prop("__mutinyGetState", lambda x: x.define_func2(15, [], 0, build_get_state))

    # 6. _global.__mutinyPushState()
    def build_push_state(f: AVM1Builder) -> None:
        f.push(0).get_var("_global").push("__mutinyGetState").call_method()
        f.push("__mutinyOnAVM1State", 2).get_path("flash", "external", "ExternalInterface").push("call").call_method().pop()
        f.push(("undef",)).ret()

    set_global_prop("__mutinyPushState", lambda x: x.define_func2(2, [], 0, build_push_state))

    # 7. _global.__mutinyJump(r2: target)
    def build_jump(f: AVM1Builder) -> None:
        r_tgt = ("reg", 2)
        r_lv = ("reg", 3)

        # Cancel any in-flight TransitionTween wipe so it cannot hijack _root later
        f.get_path("_root", "tt").push(None).eq2().if_true("after_tt")
        f.get_path("_root", "tt").push("next_frame", None).set_member()
        f.get_path("_root", "tt").push("next_frame_function", None).set_member()
        f.push(1, 1).get_path("_root", "tt").push("gotoAndStop").call_method().pop()
        f.label("after_tt")

        # Stop root timeline if it was still playing intro frames (mtv / nitrome)
        f.push(0).get_var("_root").push("stop").call_method().pop()
        f.get_path("_root", "_currentframe").push(39).less2().if_false("past_intro")
        f.push("title_screen", 1).get_var("_root").push("gotoAndStop").call_method().pop()
        f.label("past_intro")

        f.push(r_tgt, "map1p").eq2().if_false("chk_map2p")
        f.get_path("com", "nitrome", "throwgame", "Controller", "holder", "onEnterFrame").push(None).eq2().if_true("go_m1")
        f.push(0).get_path("com", "nitrome", "throwgame", "Controller").push("endGame").call_method().pop()
        f.label("go_m1")
        f.get_var("_root").push("game_type", 1).set_member()
        f.push("level_select_1p", 1).get_var("_root").push("gotoAndStop").call_method().pop()
        f.jump("jump_done")

        f.label("chk_map2p")
        f.push(r_tgt, "map2p").eq2().if_false("chk_title")
        f.get_path("com", "nitrome", "throwgame", "Controller", "holder", "onEnterFrame").push(None).eq2().if_true("go_m2")
        f.push(0).get_path("com", "nitrome", "throwgame", "Controller").push("endGame").call_method().pop()
        f.label("go_m2")
        f.get_var("_root").push("game_type", 2).set_member()
        f.push("level_select_2p", 1).get_var("_root").push("gotoAndStop").call_method().pop()
        f.jump("jump_done")

        f.label("chk_title")
        f.push(r_tgt, "title").eq2().if_false("chk_num")
        f.get_path("com", "nitrome", "throwgame", "Controller", "holder", "onEnterFrame").push(None).eq2().if_true("go_ttl")
        f.push(0).get_path("com", "nitrome", "throwgame", "Controller").push("endGame").call_method().pop()
        f.label("go_ttl")
        f.push("title_screen", 1).get_var("_root").push("gotoAndStop").call_method().pop()
        f.jump("jump_done")

        f.label("chk_num")
        f.push(r_tgt).to_num().store_reg(3).pop()
        f.push(r_lv, 1).less2().if_true("jump_done")
        f.push(r_lv, 33).greater().if_true("jump_done")
        f.push(r_lv, 1).get_path("_root", "ng").push("setLevelUnlocked").call_method().pop()
        f.push(r_lv, 15).greater().if_true("is_2p")
        f.get_var("_root").push("game_type", 1).set_member()
        f.get_path("com", "nitrome", "throwgame", "Controller").push("game_type", 1).set_member()
        f.get_var("_root").push("score", 0).set_member()
        f.jump("go_game")
        f.label("is_2p")
        f.get_var("_root").push("game_type", 2).set_member()
        f.get_path("com", "nitrome", "throwgame", "Controller").push("game_type", 2).set_member()
        f.label("go_game")
        f.get_var("_root").push("selected_level", r_lv).set_member()
        f.get_path("com", "nitrome", "throwgame", "Controller").push("selected_level", r_lv).set_member()

        # If already in active battle, call Controller.changeLevel(r_lv) directly; else gotoAndStop("game")!
        f.get_path("com", "nitrome", "throwgame", "Controller", "holder", "onEnterFrame").push(None).eq2().if_true("enter_fresh_game")
        f.get_path("com", "nitrome", "throwgame", "Controller").push("speechBubble", None).set_member()
        f.get_path("com", "nitrome", "throwgame", "Controller", "popup").push("show", False).set_member()
        f.push(r_lv, 1).get_path("com", "nitrome", "throwgame", "Controller").push("changeLevel").call_method().pop()
        f.get_path("com", "nitrome", "throwgame", "Controller", "tileSystem").push("panToCharacter")
        f.get_path("com", "nitrome", "throwgame", "Controller", "teams").push(0).get_member().push("characters").get_member().push(0).get_member()
        f.set_member()
        f.jump("jump_done")

        f.label("enter_fresh_game")
        f.push("game", 1).get_var("_root").push("gotoAndStop").call_method().pop()

        f.label("jump_done")
        f.push(0).get_var("_global").push("__mutinyPushState").call_method().pop()
        f.push(0).get_var("_global").push("__mutinyGetState").call_method().ret()

    set_global_prop("__mutinyJump", lambda x: x.define_func2(4, [(2, "target")], 0, build_jump))

    # 8. _global.__mutinyDispatch(r2: cmd, r3: arg)
    def build_dispatch(f: AVM1Builder) -> None:
        r_cmd = ("reg", 2)
        r_arg = ("reg", 3)
        r_bool = ("reg", 4)

        # Convert arg ("1" | 1 | true) -> r_bool
        f.push(False).store_reg(4).pop()
        f.push(r_arg, "1").eq2().if_true("set_b_true")
        f.push(r_arg, 1).eq2().if_true("set_b_true")
        f.push(r_arg, True).eq2().if_true("set_b_true")
        f.jump("after_b")
        f.label("set_b_true")
        f.push(True).store_reg(4).pop()
        f.label("after_b")

        f.push(r_cmd, "setInfHP").eq2().if_false("d_ammo")
        f.get_var("_global").push("__mutinyInfHP", r_bool).set_member()
        f.push(0).get_var("_global").push("__mutinyPushState").call_method().pop()
        f.jump("d_ret")

        f.label("d_ammo")
        f.push(r_cmd, "setInfAmmo").eq2().if_false("d_levels")
        f.get_var("_global").push("__mutinyInfAmmo", r_bool).set_member()
        f.push(0).get_var("_global").push("__mutinySyncAmmo").call_method().pop()
        f.push(0).get_var("_global").push("__mutinyPushState").call_method().pop()
        f.jump("d_ret")

        f.label("d_levels")
        f.push(r_cmd, "setAllLevels").eq2().if_false("d_god")
        f.push(r_bool, 1).get_var("_global").push("__mutinySetAllLevels").call_method().pop()
        f.push(0).get_var("_global").push("__mutinyPushState").call_method().pop()
        f.jump("d_ret")

        f.label("d_god")
        f.push(r_cmd, "setGod").eq2().if_false("d_jump")
        f.get_var("_global").push("__mutinyInfHP", r_bool).set_member()
        f.get_var("_global").push("__mutinyInfAmmo", r_bool).set_member()
        f.push(0).get_var("_global").push("__mutinySyncAmmo").call_method().pop()
        f.push(0).get_var("_global").push("__mutinyPushState").call_method().pop()
        f.jump("d_ret")

        f.label("d_jump")
        f.push(r_cmd, "jump").eq2().if_false("d_ret")
        f.push(r_arg, 1).get_var("_global").push("__mutinyJump").call_method().ret()

        f.label("d_ret")
        f.push(0).get_var("_global").push("__mutinyGetState").call_method().ret()

    set_global_prop("__mutinyDispatch", lambda x: x.define_func2(5, [(2, "cmd"), (3, "arg")], 0, build_dispatch))

    # Register ExternalInterface.addCallback("mutinyBridge", null, _global.__mutinyDispatch)
    b.get_path("_global", "__mutinyDispatch")
    b.push(None, "mutinyBridge", 3)
    b.get_path("flash", "external", "ExternalInterface").push("addCallback").call_method().pop()

    # Push initial state to JS
    b.push(0).get_var("_global").push("__mutinyPushState").call_method().pop()
    return b.assemble()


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


def parse_actions(actions: bytes) -> list[tuple[int, int, int, bytes]]:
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


def apply_insertions(
    actions: bytes,
    insertions: dict[int, bytes],
    end_inclusive_bodies: set[int] | None = None,
) -> bytes:
    """Insert bytecode blobs at exact offsets, relocating Jump/If and DefineFunction2 codesizes."""
    ops = parse_actions(actions)
    result = bytearray(actions)
    end_inclusive_bodies = end_inclusive_bodies or set()

    def relocated(pos: int) -> int:
        return pos + sum(len(v) for k, v in insertions.items() if k < pos)

    for start, end, op, pl in ops:
        if op in (0x99, 0x9D):
            off, = struct.unpack_from("<h", pl, 0)
            old_target = end + off
            new_end = relocated(end)
            new_target = relocated(old_target)
            new_off = new_target - new_end
            struct.pack_into("<h", result, start + 3, new_off)
        elif op in (0x8E, 0x9B):
            old_cs, = struct.unpack_from("<H", pl, len(pl) - 2)
            body_start = end
            body_end = end + old_cs
            if body_end in end_inclusive_bodies:
                added = sum(len(v) for k, v in insertions.items() if body_start <= k <= body_end)
            else:
                added = sum(len(v) for k, v in insertions.items() if body_start <= k < body_end)
            if added:
                struct.pack_into("<H", result, end - 2, old_cs + added)

    for point in sorted(insertions.keys(), reverse=True):
        result[point:point] = insertions[point]
    return bytes(result)


def patch_character_actions(actions: bytes) -> bytes:
    cp = parse_cpool(actions)
    methods = find_method_ranges(actions, cp)
    for required in ("subtractHealth", "weaponIsInfinite", "setWeapons"):
        if required not in methods:
            raise ValueError(f"Could not find Character.{required}")

    insertions: dict[int, bytes] = {}
    end_inclusive: set[int] = set()

    # 1. Character.prototype.subtractHealth(r2: amount)
    #    if (_global.__mutinyInfHP == true && this.team.number == 1) {
    #        _global.__mutinyBlockedHits++; _global.__mutinyPushState(); return;
    #    }
    #    _global.__mutinyNormalHits++;
    sh_b = AVM1Builder(cp)
    sh_b.get_path("_global", "__mutinyInfHP").push(True).eq2().if_false("normal_hit")
    sh_b.push(("reg", 1), "team").get_member().push("number").get_member().push(1).eq2().if_false("normal_hit")
    sh_b.get_var("_global").push("__mutinyBlockedHits")
    sh_b.get_path("_global", "__mutinyBlockedHits").inc().set_member()
    sh_b.push(0).get_var("_global").push("__mutinyPushState").call_method().pop()
    sh_b.push(("undef",)).ret()
    sh_b.label("normal_hit")
    sh_b.get_var("_global").push("__mutinyNormalHits")
    sh_b.get_path("_global", "__mutinyNormalHits").inc().set_member()
    _, _, sh_start, _ = methods["subtractHealth"]
    insertions[sh_start] = sh_b.assemble()

    # 2. Character.prototype.weaponIsInfinite(r3: weapon)
    #    if (_global.__mutinyInfAmmo == true && this.team.aiControlled != true) return true;
    wi_b = AVM1Builder(cp)
    wi_b.get_path("_global", "__mutinyInfAmmo").push(True).eq2().if_false("wi_orig")
    wi_b.push(("reg", 1), "team").get_member().push("aiControlled").get_member().push(True).eq2().if_true("wi_orig")
    wi_b.push(True).ret()
    wi_b.label("wi_orig")
    _, _, wi_start, _ = methods["weaponIsInfinite"]
    insertions[wi_start] = wi_b.assemble()

    # 3. Character.prototype.setWeapons(r4: weaponsAttributes)
    #    At end of original setWeapons body: _global.__mutinyOnSetWeapons(this, r4.type)
    sw_b = AVM1Builder(cp)
    sw_b.push(("reg", 4), "type").get_member()
    sw_b.push(("reg", 1), 2).get_var("_global").push("__mutinyOnSetWeapons").call_method().pop()
    _, _, _, sw_end = methods["setWeapons"]
    insertions[sw_end] = sw_b.assemble()
    end_inclusive.add(sw_end)

    return apply_insertions(actions, insertions, end_inclusive_bodies=end_inclusive)


def rewrite_live_swf(movie: bytes) -> bytes:
    header, tags = decode_swf(movie)
    out = bytearray()
    pos = 0
    patched_frame0 = False
    patched_char = False
    frame = 0

    while pos < len(tags):
        h, = struct.unpack_from("<H", tags, pos)
        tag, size = h >> 6, h & 63
        data_start = pos + 2
        if size == 63:
            size, = struct.unpack_from("<I", tags, data_start)
            data_start += 4
        end = data_start + size
        payload = tags[data_start:end]

        if tag == 1:
            frame += 1
            out += tags[pos:end]
        elif tag == 12 and frame == 0 and not patched_frame0:
            if payload[-1:] != b"\x00":
                raise RuntimeError("Unexpected Frame 0 DoAction terminator")
            new_doaction = payload[:-1] + build_frame0_bridge() + b"\x00"
            out += struct.pack("<HI", (tag << 6) | 63, len(new_doaction)) + new_doaction
            patched_frame0 = True
        elif tag == 59 and len(payload) >= 2 and struct.unpack_from("<H", payload, 0)[0] == CHARACTER_CID:
            new_actions = patch_character_actions(payload[2:])
            new_payload = payload[:2] + new_actions
            out += struct.pack("<HI", (tag << 6) | 63, len(new_payload)) + new_payload
            patched_char = True
        else:
            out += tags[pos:end]

        pos = end
        if tag == 0:
            break

    if not patched_frame0:
        raise RuntimeError("Frame 0 DoAction not found")
    if not patched_char:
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
    parser.add_argument("--verify-only", action="store_true", help="Verify original.swf and live.swf hashes")
    args = parser.parse_args()

    orig_bytes = ORIGINAL_SWF.read_bytes()
    orig_sha = hashlib.sha256(orig_bytes).hexdigest()
    if orig_sha != EXPECTED_ORIGINAL_SHA256:
        raise SystemExit(f"original.swf SHA-256 mismatch: {orig_sha} != {EXPECTED_ORIGINAL_SHA256}")

    live_bytes = rewrite_live_swf(orig_bytes)
    live_sha = hashlib.sha256(live_bytes).hexdigest()

    if args.verify_only:
        if not LIVE_SWF.exists():
            raise SystemExit("live.swf missing")
        actual = hashlib.sha256(LIVE_SWF.read_bytes()).hexdigest()
        if actual != live_sha:
            raise SystemExit(f"live.swf SHA-256 mismatch: {actual} != {live_sha}")
        print(f"OK original={orig_sha} live={live_sha}")
        return

    atomic_write(LIVE_SWF, live_bytes)
    # Remove obsolete reload-based god.swf if present
    (PLAYER / "god.swf").unlink(missing_ok=True)
    print(f"original.swf {orig_sha} ({len(orig_bytes)} bytes)")
    print(f"live.swf     {live_sha} ({len(live_bytes)} bytes)")


if __name__ == "__main__":
    main()
