#!/usr/bin/env python3
"""
Deterministic SWF unpacker, offline sitelock stripper, and live AVM2 DEBridge
injector for Nitrome's Double Edged (2009, NTR-058).

Input:
  Nitrome official wrapper SWF (3,579,197 bytes, SHA-256 5a071ad8...) or already
  unpacked inner 2009 SWF (3,564,356 bytes, SHA-256 60d59c82...).

Output:
  Single controllable SWF (`OriginalPlayer/original.swf`) with:
  - 100% original sprites, animations, XML stages (1-1 .. 3-4), bosses, and 59 MP3 sounds;
  - Zero network requests (Lock.urlLock, NitromeGame.isAtURL, MochiBot, NitromeTracking,
    NitromeGamesIcon S3 loader, and BrassMonkey Touchy socket cleanly neutralized);
  - Default 100% vanilla gameplay when all cheats are OFF;
  - Live zero-restart JS <-> AVM2 ExternalInterface bridge (`deBridge`) supporting:
      * Dual-player Infinite Health (`infHealth`: zero HP bar loss, zero death, statue auto-recovery,
        while preserving 2P post-Behemoth Princess Duel ending);
      * Unbreakable / Never-Drop Weapons + Instant Special Charge (`infWeapon`);
      * Boss-Cutscene-Safe One-Hit Kill (`oneHitKill`, reversible via weak Dictionary when toggled OFF);
      * Instant All-12-Stage Unlock (`unlockAllLevels`) and Direct Stage Jump (`jumpToLevel`, 1P/2P);
      * Keyboard / Controller Pause & Unpause (`togglePause`) and live runtime telemetry (`getState`).
"""

from __future__ import annotations
import argparse
import hashlib
from pathlib import Path
import struct
import zlib

WRAPPER_SHA256 = "5a071ad83c4eb4a686123a5e3db308c587718d49e7483e6ae766da40a7750341"
INNER_SHA256 = "60d59c82311f24b95a3a6e722d144605b7b66816f9ce1e58259ebe3442d7da84"


def u30_encode(val: int) -> bytes:
    if val < 0:
        val &= 0xFFFFFFFF
    out = bytearray()
    while True:
        b = val & 0x7F
        val >>= 7
        if val:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def s24_encode(val: int) -> bytes:
    if val < 0:
        val += 1 << 24
    return bytes((val & 0xFF, (val >> 8) & 0xFF, (val >> 16) & 0xFF))


def unpack_if_wrapper(raw: bytes) -> bytes:
    digest = hashlib.sha256(raw).hexdigest()
    if digest == INNER_SHA256:
        return raw
    if digest != WRAPPER_SHA256:
        raise ValueError(f"Unexpected input SWF SHA-256: {digest}")
    body = zlib.decompress(raw[8:])
    nbits = body[0] >> 3
    pos = (5 + nbits * 4 + 7) // 8 + 4
    while pos < len(body):
        hdr = struct.unpack_from("<H", body, pos)[0]
        pos += 2
        tcode, tlen = hdr >> 6, hdr & 0x3F
        if tlen == 0x3F:
            tlen = struct.unpack_from("<I", body, pos)[0]
            pos += 4
        tdata = body[pos : pos + tlen]
        pos += tlen
        if tcode == 87:  # DefineBinaryData (Main_Archive0)
            payload = tdata[6:]
            dec_z = bytes((b - i) & 0xFF for i, b in enumerate(payload))
            inner = zlib.decompress(dec_z)
            if hashlib.sha256(inner).hexdigest() != INNER_SHA256:
                raise ValueError("Unpacked inner SWF SHA-256 mismatch")
            return inner
    raise ValueError("DefineBinaryData tag not found in wrapper SWF")


def patch_primary_doabc(tdata: bytes) -> bytes:
    """Surgical, zero-cpool-change method body hooks in DoABC #1."""
    end_name = tdata.find(b"\x00", 4)
    header_prefix = tdata[: end_name + 1]
    abc = tdata[end_name + 1 :]

    p = 4

    def ru30() -> int:
        nonlocal p
        res, sh = 0, 0
        while True:
            b = abc[p]
            p += 1
            res |= (b & 0x7F) << sh
            if not (b & 0x80):
                return res
            sh += 7

    # Skip constant pool
    for _ in range(max(0, ru30() - 1)):
        ru30()
    for _ in range(max(0, ru30() - 1)):
        ru30()
    for _ in range(max(0, ru30() - 1)):
        p += 8
    for _ in range(max(0, ru30() - 1)):
        sl = ru30()
        p += sl
    for _ in range(max(0, ru30() - 1)):
        p += 1
        ru30()
    for _ in range(max(0, ru30() - 1)):
        for _ in range(ru30()):
            ru30()
    for _ in range(max(0, ru30() - 1)):
        k = abc[p]
        p += 1
        if k in (0x07, 0x0D):
            ru30()
            ru30()
        elif k in (0x0F, 0x10):
            ru30()
        elif k in (0x11, 0x12):
            pass
        elif k in (0x09, 0x0E):
            ru30()
            ru30()
        elif k in (0x1B, 0x1C):
            ru30()
        elif k == 0x1D:
            ru30()
            for _ in range(ru30()):
                ru30()
        else:
            raise ValueError(f"Unknown multiname kind {k}")

    # Skip methods
    for _ in range(ru30()):
        pc = ru30()
        ru30()
        for _ in range(pc):
            ru30()
        ru30()
        fl = abc[p]
        p += 1
        if fl & 0x08:
            for _ in range(ru30()):
                ru30()
                p += 1
        if fl & 0x80:
            for _ in range(pc):
                ru30()

    # Skip metadata
    for _ in range(ru30()):
        ru30()
        for _ in range(ru30()):
            ru30()
            ru30()

    def skip_traits() -> None:
        nonlocal p
        for _ in range(ru30()):
            ru30()
            kb = abc[p]
            p += 1
            k, attr = kb & 0x0F, kb >> 4
            if k in (0, 6):
                ru30()
                ru30()
                vi = ru30()
                if vi:
                    p += 1
            elif k in (1, 2, 3, 4, 5):
                ru30()
                ru30()
            if attr & 0x04:
                for _ in range(ru30()):
                    ru30()

    class_cnt = ru30()
    for _ in range(class_cnt):
        ru30()
        ru30()
        fl = abc[p]
        p += 1
        if fl & 0x08:
            ru30()
        for _ in range(ru30()):
            ru30()
        ru30()
        skip_traits()
    for _ in range(class_cnt):
        ru30()
        skip_traits()
    for _ in range(ru30()):
        ru30()
        skip_traits()

    bodies_start = p
    body_cnt = ru30()

    # Verified DoABC #1 multiname indices:
    MN_ARR_IDX = 14        # MultinameL [] (includes public "")
    MN_THE_GAME = 18       # QName(com.nitrome.beatemup, "theGame")
    MN_NITROME_GAME = 31   # QName("", "NitromeGame")
    MN_HEALTH = 37         # QName(com.nitrome.beatemup, "health")
    MN_VISIBLE = 79        # QName("", "visible")
    MN_AI_CONTROL = 81     # QName(com.nitrome.beatemup, "aiControl")
    MN_GIRL_CHAL = 2552    # QName(com.nitrome.beatemup, "girlChallenged")
    MN_BONUS = 3047        # QName("", "bonus")

    # Helper to build:
    # if (!this.aiControl && NitromeGame.bonus && NitromeGame.bonus[1]) returnvoid;
    def build_inf_weapon_guard() -> bytes:
        body_check = bytearray()
        # getlocal0; pushscope
        body_check += b"\xd0\x30"
        # if (this.aiControl) jump skip
        body_check += b"\xd0\x66" + u30_encode(MN_AI_CONTROL)
        j1_pos = len(body_check)
        body_check += b"\x11\x00\x00\x00"
        # getlex NitromeGame; getproperty bonus; dup; iffalse pop_and_skip
        body_check += b"\x60" + u30_encode(MN_NITROME_GAME) + b"\x66" + u30_encode(MN_BONUS)
        body_check += b"\x2a"
        j2_pos = len(body_check)
        body_check += b"\x12\x00\x00\x00"
        # pushbyte 1; getproperty []; iffalse skip; returnvoid
        body_check += b"\x24\x01\x66" + u30_encode(MN_ARR_IDX)
        j3_pos = len(body_check)
        body_check += b"\x12\x00\x00\x00"
        body_check += b"\x47"  # returnvoid
        pop_label = len(body_check)
        body_check += b"\x29"  # pop (for null bonus)
        skip_label = len(body_check)
        body_check += b"\x1d"  # popscope (restore clean scope stack before original method!)
        body_check[j1_pos + 1 : j1_pos + 4] = s24_encode(skip_label - (j1_pos + 4))
        body_check[j2_pos + 1 : j2_pos + 4] = s24_encode(pop_label - (j2_pos + 4))
        body_check[j3_pos + 1 : j3_pos + 4] = s24_encode(skip_label - (j3_pos + 4))
        return bytes(body_check)

    # Helper to build pre-damage shield for players:
    # if (!this.aiControl && (!checkDuel || !this.theGame.girlChallenged) && NitromeGame.bonus && NitromeGame.bonus[0]) {
    #     this.health = 250;
    # }
    # (DEBridge.onTick immediately restores p.health = 100 and updates healthBars at end of frame,
    #  guaranteeing 0 death even on multi-boulder/stomp hits and 0 HUD bar drop!)
    def build_inf_health_shield(respect_princess_duel: bool = False) -> bytes:
        c = bytearray()
        c += b"\xd0\x30"  # getlocal0; pushscope
        c += b"\xd0\x66" + u30_encode(MN_AI_CONTROL)
        j_ai = len(c)
        c += b"\x11\x00\x00\x00"
        j_duel = None
        if respect_princess_duel:
            c += b"\xd0\x66" + u30_encode(MN_THE_GAME) + b"\x66" + u30_encode(MN_GIRL_CHAL)
            j_duel = len(c)
            c += b"\x11\x00\x00\x00"
        c += b"\x60" + u30_encode(MN_NITROME_GAME) + b"\x66" + u30_encode(MN_BONUS) + b"\x2a"
        j_null = len(c)
        c += b"\x12\x00\x00\x00"
        c += b"\x24\x00\x66" + u30_encode(MN_ARR_IDX)
        j_off = len(c)
        c += b"\x12\x00\x00\x00"
        # this.health = 250 (pushshort 250)
        c += b"\xd0\x25" + u30_encode(250) + b"\x61" + u30_encode(MN_HEALTH)
        j_done = len(c)
        c += b"\x10\x00\x00\x00"
        pop_lbl = len(c)
        c += b"\x29"
        skip_lbl = len(c)
        c += b"\x1d"  # popscope
        c[j_ai + 1 : j_ai + 4] = s24_encode(skip_lbl - (j_ai + 4))
        if j_duel is not None:
            c[j_duel + 1 : j_duel + 4] = s24_encode(skip_lbl - (j_duel + 4))
        c[j_null + 1 : j_null + 4] = s24_encode(pop_lbl - (j_null + 4))
        c[j_off + 1 : j_off + 4] = s24_encode(skip_lbl - (j_off + 4))
        c[j_done + 1 : j_done + 4] = s24_encode(skip_lbl - (j_done + 4))
        return bytes(c)

    inf_weapon_prefix = build_inf_weapon_guard()
    inf_health_prefix = build_inf_health_shield(False)
    inf_health_duel_prefix = build_inf_health_shield(True)

    # Full replacements for sitelock / tracking / dead S3, Touchy & online PHP probes:
    full_replacements: dict[int, bytes] = {
        3553: b"\x47",                  # Lock.urlLock -> returnvoid
        141: b"\x26\x48",               # NitromeGame.isAtURL -> pushtrue; returnvalue
        1641: b"\x20\x48",              # MochiBot.track -> pushnull; returnvalue
        1635: b"\x47",                  # NitromeTracking.track -> returnvoid
        1636: b"\x47",                  # NitromeTracking.trackObject -> returnvoid
        1407: b"\x47",                  # BrassMonkey SocketServerStream.connect -> returnvoid
        3693: b"\x47",                  # BrassController.onAdded -> returnvoid (prevents dead Touchy mobile pad setup)
        376: b"\x20\x48",               # BMControls.makeBitmapFrom -> pushnull; returnvalue
        835: b"\x47",                   # BMDPad.draw -> returnvoid
        3531: b"\x47",                  # Ticker.checkLogIn -> returnvoid
        3534: b"\x47",                  # Ticker.hasAvatarAlreadyBeenCollected -> returnvoid
        3536: b"\x47",                  # Ticker.checkIfAvatarAlreadyCollectedOnDetection -> returnvoid
        3538: b"\x47",                  # Ticker.updateProfileWithAvatar -> returnvoid
        3643: b"\x47",                  # HighScoreBoard.loadHighScores -> returnvoid
        3656: b"\x47",                  # ScoreSubmitPanel.submitScore -> returnvoid
        # NitromeGamesIcon & OtherGamesHolder -> hide dead S3 promo box & prevent OtherGamesComponent.swf fetch
        2898: b"\xd0\x30\xd0\x27\x61" + u30_encode(MN_VISIBLE) + b"\x47",  # OtherGamesHolder.init
        3464: b"\xd0\x30\xd0\x27\x61" + u30_encode(MN_VISIBLE) + b"\x47",  # NitromeGamesIcon.init
        3465: b"\x47",                                                     # NitromeGamesIcon.onEnterFrame -> returnvoid
    }

    prefix_patches: dict[int, bytes] = {
        3319: inf_weapon_prefix,       # CharacterFinal.dropWeapon
        3311: inf_health_prefix,       # CharacterFinal.hit
        3313: inf_health_duel_prefix,  # CharacterFinal.playerOnPlayerDamage (preserves 2P final duel!)
        3315: inf_health_prefix,       # CharacterFinal.projectileHit
        3316: inf_health_prefix,       # CharacterFinal.hitDangerObject
        3317: inf_health_prefix,       # CharacterFinal.talosStamped
        3318: inf_health_prefix,       # CharacterFinal.cyclopseSlapped
        3323: inf_health_prefix,       # CharacterFinal.turnToChicken
        3325: inf_health_prefix,       # CharacterFinal.slam
    }

    out = bytearray(abc[:bodies_start])
    out += u30_encode(body_cnt)

    patched_seen = set()
    for _ in range(body_cnt):
        mid = ru30()
        max_stack = ru30()
        local_cnt = ru30()
        init_sd = ru30()
        max_sd = ru30()
        clen = ru30()
        code = abc[p : p + clen]
        p += clen

        exc_start = p
        exc_cnt = ru30()
        excs = []
        for _ in range(exc_cnt):
            excs.append((ru30(), ru30(), ru30(), ru30(), ru30()))
        traits_start = p
        skip_traits()
        traits_bytes = abc[traits_start:p]

        if mid in full_replacements:
            code = full_replacements[mid]
            max_stack = max(max_stack, 3)
            max_sd = max(max_sd, init_sd + 1)
            excs = []
            traits_bytes = b"\x00"
            patched_seen.add(mid)
        elif mid in prefix_patches:
            pref = prefix_patches[mid]
            code = pref + code
            max_stack = max(max_stack, 4)
            max_sd = max(max_sd, init_sd + 2)
            excs = [(fr + len(pref), to + len(pref), tg + len(pref), et, vn) for fr, to, tg, et, vn in excs]
            patched_seen.add(mid)

        out += u30_encode(mid)
        out += u30_encode(max_stack)
        out += u30_encode(local_cnt)
        out += u30_encode(init_sd)
        out += u30_encode(max_sd)
        out += u30_encode(len(code))
        out += code
        out += u30_encode(len(excs))
        for fr, to, tg, et, vn in excs:
            out += u30_encode(fr) + u30_encode(to) + u30_encode(tg) + u30_encode(et) + u30_encode(vn)
        out += traits_bytes

    if p != len(abc):
        raise ValueError(f"ABC parse mismatch: {p} != {len(abc)}")
    expected_ids = set(full_replacements) | set(prefix_patches)
    if patched_seen != expected_ids:
        raise ValueError(f"Missing expected method IDs: {expected_ids - patched_seen}")

    return header_prefix + bytes(out)


class ABCBuilder:
    """Minimal pure-Python AVM2 ABC builder for DEBridge (Tag 82, eager script)."""

    def __init__(self) -> None:
        self.ints: list[int] = [0]
        self.uints: list[int] = [0]
        self.doubles: list[float] = [0.0]
        self.strings: list[str] = [""]
        self._str_map: dict[str, int] = {"": 0}
        self.namespaces: list[tuple[int, int]] = [(0, 0)]
        self._ns_map: dict[tuple[int, int], int] = {(0, 0): 0}
        self.nssets: list[tuple[int, ...]] = [()]
        self._nsset_map: dict[tuple[int, ...], int] = {(): 0}
        self.multinames: list[tuple] = [(0,)]
        self._mn_map: dict[tuple, int] = {(0,): 0}
        self.methods: list[tuple[list[int], int, int, int, list[tuple[int, int]]]] = []
        self.bodies: list[tuple[int, int, int, int, int, bytes]] = []

    def s(self, val: str) -> int:
        if val not in self._str_map:
            self._str_map[val] = len(self.strings)
            self.strings.append(val)
        return self._str_map[val]

    def ns(self, name: str, kind: int = 0x16) -> int:  # 0x16 = PackageNamespace
        key = (kind, self.s(name))
        if key not in self._ns_map:
            self._ns_map[key] = len(self.namespaces)
            self.namespaces.append(key)
        return self._ns_map[key]

    def nsset(self, ns_list: list[int]) -> int:
        key = tuple(ns_list)
        if key not in self._nsset_map:
            self._nsset_map[key] = len(self.nssets)
            self.nssets.append(key)
        return self._nsset_map[key]

    def qname(self, pkg: str, name: str) -> int:
        key = (0x07, self.ns(pkg, 0x16), self.s(name))
        if key not in self._mn_map:
            self._mn_map[key] = len(self.multinames)
            self.multinames.append(key)
        return self._mn_map[key]

    def mname(self, name: str, pkgs: list[str]) -> int:
        ns_ids = []
        for p in pkgs:
            ns_ids.append(self.ns(p, 0x16))
            ns_ids.append(self.ns(p, 0x17))
        nss = self.nsset(ns_ids)
        key = (0x09, self.s(name), nss)
        if key not in self._mn_map:
            self._mn_map[key] = len(self.multinames)
            self.multinames.append(key)
        return self._mn_map[key]

    def mnamel(self, pkgs: list[str]) -> int:
        ns_ids = []
        for p in pkgs:
            ns_ids.append(self.ns(p, 0x16))
            ns_ids.append(self.ns(p, 0x17))
        nss = self.nsset(ns_ids)
        key = (0x1B, nss)
        if key not in self._mn_map:
            self._mn_map[key] = len(self.multinames)
            self.multinames.append(key)
        return self._mn_map[key]

    def add_method(
        self,
        param_types: list[int],
        ret_type: int,
        code: bytes,
        max_stack: int = 8,
        local_cnt: int = 12,
        init_sd: int = 1,
        max_sd: int = 4,
        flags: int = 0,
        optionals: list[tuple[int, int]] | None = None,
    ) -> int:
        mid = len(self.methods)
        opts = optionals or []
        if opts:
            flags |= 0x08
        self.methods.append((param_types, ret_type, self.s(""), flags, opts))
        self.bodies.append((mid, max_stack, local_cnt, init_sd, max_sd, code))
        return mid

    def serialize_doabc(self, tag_name: str = "de_bridge", flags: int = 0) -> bytes:
        abc = bytearray()
        abc += struct.pack("<HH", 16, 46)  # version 46.16
        # ints, uints, doubles (0 means empty pool)
        abc += u30_encode(0) + u30_encode(0) + u30_encode(0)
        # strings
        abc += u30_encode(len(self.strings))
        for st in self.strings[1:]:
            b = st.encode("utf-8")
            abc += u30_encode(len(b)) + b
        # namespaces
        abc += u30_encode(len(self.namespaces))
        for kind, sidx in self.namespaces[1:]:
            abc.append(kind)
            abc += u30_encode(sidx)
        # nssets
        abc += u30_encode(len(self.nssets))
        for nss in self.nssets[1:]:
            abc += u30_encode(len(nss))
            for ni in nss:
                abc += u30_encode(ni)
        # multinames
        abc += u30_encode(len(self.multinames))
        for mn in self.multinames[1:]:
            abc.append(mn[0])
            if mn[0] == 0x07:
                abc += u30_encode(mn[1]) + u30_encode(mn[2])
            elif mn[0] == 0x09:
                abc += u30_encode(mn[1]) + u30_encode(mn[2])
            elif mn[0] == 0x1B:
                abc += u30_encode(mn[1])
        # methods
        abc += u30_encode(len(self.methods))
        for pts, rt, nm, fl, opts in self.methods:
            abc += u30_encode(len(pts)) + u30_encode(rt)
            for pt in pts:
                abc += u30_encode(pt)
            abc += u30_encode(nm)
            abc.append(fl)
            if opts:
                abc += u30_encode(len(opts))
                for val, vk in opts:
                    abc += u30_encode(val)
                    abc.append(vk)
        # metadata = 0, classes = 0, scripts = 1 (sinit = method 0, 0 traits)
        abc += u30_encode(0)
        abc += u30_encode(0)
        abc += u30_encode(1)
        abc += u30_encode(0) + u30_encode(0)  # sinit = method 0, trait_count = 0
        # method bodies
        abc += u30_encode(len(self.bodies))
        for mid, ms, lc, isd, msd, code in self.bodies:
            abc += u30_encode(mid) + u30_encode(ms) + u30_encode(lc) + u30_encode(isd) + u30_encode(msd)
            abc += u30_encode(len(code)) + code
            abc += u30_encode(0) + u30_encode(0)  # 0 exceptions, 0 traits

        return struct.pack("<I", flags) + tag_name.encode("ascii") + b"\x00" + bytes(abc)


def build_de_bridge_doabc() -> bytes:
    """
    Build eager DoABC #2 (`de_bridge`) providing:
      - NitromeGame.bonus = [infHealth, infWeapon, oneHitKill, allUnlocked, savedWeaponP1, savedWeaponP2]
      - ENTER_FRAME listener (`onTick`) enforcing live hot-toggleable cheats with Boss cutscene safety
        and reversible HP restoration via weak Dictionary when `oneHitKill` is turned OFF!
      - ExternalInterface.addCallback("deBridge", onCommand) supporting:
          * "getState"
          * "setCheats", "1,0,1" (infHealth, infWeapon, oneHitKill)
          * "unlockAllLevels"
          * "jumpToLevel", levelNum (1..12), numPlayers (1..2)
          * "togglePause"
          * "skipToTitle"
    """
    b = ABCBuilder()
    PKGS = ["", "com.nitrome.beatemup", "com.nitrome.game", "flash.events", "flash.external", "flash.utils", "flash.display"]

    def prop(name: str) -> int:
        return b.mname(name, PKGS)

    ARR = b.mnamel(PKGS)
    T_VOID = b.qname("", "void")
    T_STR = b.qname("", "String")
    T_ANY = 0

    # --- Method 1: onTick(event: *) : void ---
    # Locals:
    # 0: this, 1: event, 2: bonus(Array), 3: tl(MovieClip), 4: fgm(FightingGameMain),
    # 5: dict(Dictionary), 6: i(int), 7: obj(*), 8: len(int), 9: tmp(*)
    t = bytearray()
    t += b"\xd0\x30"  # getlocal0; pushscope
    # bonus = NitromeGame.bonus; if (!bonus) returnvoid
    t += b"\x60" + u30_encode(b.qname("", "NitromeGame")) + b"\x66" + u30_encode(prop("bonus")) + b"\xd6"
    t += b"\xd2\x11\x01\x00\x00\x47"  # iftrue +1; returnvoid
    # tl = NitromeGame.timeline; if (!tl) returnvoid
    t += b"\x60" + u30_encode(b.qname("", "NitromeGame")) + b"\x66" + u30_encode(prop("timeline")) + b"\xd7"
    t += b"\xd3\x11\x01\x00\x00\x47"
    # dict = NitromeGame.global (stores our weak Dictionary for reversible oneHitKill!)
    t += b"\x60" + u30_encode(b.qname("", "NitromeGame")) + b"\x66" + u30_encode(prop("global")) + b"\x63\x05"

    # fgm = tl.myFightingGame; if (!fgm) returnvoid
    t += b"\xd3\x66" + u30_encode(prop("myFightingGame")) + b"\x63\x04"
    t += b"\x62\x04\x11\x01\x00\x00\x47"

    # --- 1. Players loop: Infinite Health (bonus[0]) & Infinite Weapon (bonus[1]) ---
    # If !fgm.players: returnvoid
    t += b"\x62\x04\x66" + u30_encode(prop("players")) + b"\x11\x01\x00\x00\x47"
    t += b"\x24\x00\x63\x06"  # i = 0
    j_pl_cond = len(t)
    t += b"\x10\x00\x00\x00"
    pl_loop = len(t)
    t += b"\x09"
    t += b"\x62\x04\x66" + u30_encode(prop("players")) + b"\x62\x06\x66" + u30_encode(ARR) + b"\x63\x07"
    j_pl_null = len(t)
    t += b"\x62\x07\x12\x00\x00\x00"

    # Check bonus[0] (infHealth) AND !fgm.girlChallenged
    t += b"\xd2\x24\x00\x66" + u30_encode(ARR)
    j_no_ih = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x62\x04\x66" + u30_encode(prop("girlChallenged"))
    j_in_duel = len(t)
    t += b"\x11\x00\x00\x00"
    # p.health = 100; p.alive = true; p.deadCount = 0; if (p.lives < 3) p.lives = 3;
    t += b"\x62\x07\x24\x64\x61" + u30_encode(prop("health"))
    t += b"\x62\x07\x26\x61" + u30_encode(prop("alive"))
    t += b"\x62\x07\x24\x00\x61" + u30_encode(prop("deadCount"))
    t += b"\x62\x07\x66" + u30_encode(prop("lives")) + b"\x24\x03"
    j_lives_ok = len(t)
    t += b"\x18\x00\x00\x00"  # ifge
    t += b"\x62\x07\x24\x03\x61" + u30_encode(prop("lives"))
    lives_done = len(t)
    t[j_lives_ok + 1 : j_lives_ok + 4] = s24_encode(lives_done - (j_lives_ok + 4))
    # if (p.statuefied): p.unstatuefyness = p.unstatuefyness + 0.35 (smooth auto-breakout without dying!)
    t += b"\x62\x07\x66" + u30_encode(prop("statuefied"))
    j_not_stat = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x62\x07\x62\x07\x66" + u30_encode(prop("unstatuefyness")) + b"\x24\x01\xa0\x61" + u30_encode(prop("unstatuefyness"))
    stat_done = len(t)
    t[j_not_stat + 1 : j_not_stat + 4] = s24_encode(stat_done - (j_not_stat + 4))
    j_after_ih = len(t)
    t += b"\x10\x00\x00\x00"

    # Else (infHealth is OFF or in 2P duel): clamp any leftover >100 shield HP back to 100!
    ih_off_lbl = len(t)
    t += b"\x62\x07\x66" + u30_encode(prop("health")) + b"\x24\x64"
    j_hp_le100 = len(t)
    t += b"\x16\x00\x00\x00"  # ifle
    t += b"\x62\x07\x24\x64\x61" + u30_encode(prop("health"))
    after_ih = len(t)
    t[j_no_ih + 1 : j_no_ih + 4] = s24_encode(ih_off_lbl - (j_no_ih + 4))
    t[j_in_duel + 1 : j_in_duel + 4] = s24_encode(ih_off_lbl - (j_in_duel + 4))
    t[j_after_ih + 1 : j_after_ih + 4] = s24_encode(after_ih - (j_after_ih + 4))
    t[j_hp_le100 + 1 : j_hp_le100 + 4] = s24_encode(after_ih - (j_hp_le100 + 4))

    # Check bonus[1] (infWeapon):
    # - p.specialPercent = 100 (weapon special gauge never runs dry)
    # - Track non-zero weapon in bonus[4 + i]; if p.weaponType == 0 (e.g. after chicken/respawn), restore saved weapon (default 1 = Sword)!
    t += b"\xd2\x24\x01\x66" + u30_encode(ARR)
    j_no_iw = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x62\x07\x24\x64\x61" + u30_encode(prop("specialPercent"))
    # slot = 4 + i
    t += b"\x62\x07\x66" + u30_encode(prop("weaponType")) + b"\x24\x00"
    j_w_zero = len(t)
    t += b"\x16\x00\x00\x00"  # ifle (weaponType <= 0)
    # Save current weapon if != 7 (CHICKEN): bonus[4 + i] = p.weaponType
    t += b"\x62\x07\x66" + u30_encode(prop("weaponType")) + b"\x24\x07"
    j_is_chk = len(t)
    t += b"\x13\x00\x00\x00"  # ifeq
    t += b"\xd2\x24\x04\x62\x06\xa0\x62\x07\x66" + u30_encode(prop("weaponType")) + b"\x61" + u30_encode(ARR)
    j_iw_end = len(t)
    t += b"\x10\x00\x00\x00"
    w_zero_lbl = len(t)
    # Restore weapon if p.mode != CHICKEN (don't corrupt chicken polymorph sprite):
    t += b"\x62\x07\x66" + u30_encode(prop("mode"))
    t += b"\x60" + u30_encode(b.qname("com.nitrome.beatemup", "CharacterFinal")) + b"\x66" + u30_encode(prop("CHICKEN"))
    j_mode_chk = len(t)
    t += b"\x13\x00\x00\x00"
    # saved = bonus[4 + i] || 1; p.weaponType = saved; p.updatePartImages();
    t += b"\xd2\x24\x04\x62\x06\xa0\x66" + u30_encode(ARR) + b"\x63\x09"
    t += b"\x62\x09\x24\x00"
    j_has_saved = len(t)
    t += b"\x17\x00\x00\x00"  # ifgt
    t += b"\x24\x01\x63\x09"
    has_saved_lbl = len(t)
    t[j_has_saved + 1 : j_has_saved + 4] = s24_encode(has_saved_lbl - (j_has_saved + 4))
    t += b"\x62\x07\x62\x09\x61" + u30_encode(prop("weaponType"))
    t += b"\x62\x07\x4f" + u30_encode(prop("updatePartImages")) + b"\x00"
    after_iw = len(t)
    t[j_no_iw + 1 : j_no_iw + 4] = s24_encode(after_iw - (j_no_iw + 4))
    t[j_w_zero + 1 : j_w_zero + 4] = s24_encode(w_zero_lbl - (j_w_zero + 4))
    t[j_is_chk + 1 : j_is_chk + 4] = s24_encode(after_iw - (j_is_chk + 4))
    t[j_iw_end + 1 : j_iw_end + 4] = s24_encode(after_iw - (j_iw_end + 4))
    t[j_mode_chk + 1 : j_mode_chk + 4] = s24_encode(after_iw - (j_mode_chk + 4))

    pl_next = len(t)
    t[j_pl_null + 3 : j_pl_null + 6] = s24_encode(pl_next - (j_pl_null + 6))
    t += b"\xc2\x06"  # i++
    pl_cond = len(t)
    t[j_pl_cond + 1 : j_pl_cond + 4] = s24_encode(pl_cond - (j_pl_cond + 4))
    t += b"\x62\x06\x62\x04\x66" + u30_encode(prop("players")) + b"\x66" + u30_encode(prop("length"))
    t += b"\x15" + s24_encode(pl_loop - (len(t) + 4))

    # If infHealth or infWeapon active, refresh HUD bars immediately so scaleX is 1.0!
    t += b"\xd2\x24\x00\x66" + u30_encode(ARR)
    j_do_hb = len(t)
    t += b"\x11\x00\x00\x00"
    t += b"\xd2\x24\x01\x66" + u30_encode(ARR)
    j_skip_hb = len(t)
    t += b"\x12\x00\x00\x00"
    do_hb_lbl = len(t)
    t[j_do_hb + 1 : j_do_hb + 4] = s24_encode(do_hb_lbl - (j_do_hb + 4))
    t += b"\x62\x04\x4f" + u30_encode(prop("updateHealthBars")) + b"\x00"
    skip_hb_lbl = len(t)
    t[j_skip_hb + 1 : j_skip_hb + 4] = s24_encode(skip_hb_lbl - (j_skip_hb + 4))

    # Also if infWeapon (bonus[1]): keep ground droppedWeapons from blinking out (freeze at frame 14 when ONGROUND and currentFrame > 14)!
    t += b"\xd2\x24\x01\x66" + u30_encode(ARR)
    j_skip_dw = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x62\x04\x66" + u30_encode(prop("droppedWeapons"))
    j_null_dw = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x24\x00\x63\x06"
    j_dw_cond = len(t)
    t += b"\x10\x00\x00\x00"
    dw_loop = len(t)
    t += b"\x09"
    t += b"\x62\x04\x66" + u30_encode(prop("droppedWeapons")) + b"\x62\x06\x66" + u30_encode(ARR) + b"\x63\x07"
    j_dw_item = len(t)
    t += b"\x62\x07\x12\x00\x00\x00"
    t += b"\x62\x07\x66" + u30_encode(prop("currentFrame")) + b"\x24\x0e"  # > 14
    j_dw_fr = len(t)
    t += b"\x16\x00\x00\x00"  # ifle
    t += b"\x62\x07\x24\x0e\x4f" + u30_encode(prop("gotoAndStop")) + b"\x01"
    dw_next = len(t)
    t[j_dw_item + 3 : j_dw_item + 6] = s24_encode(dw_next - (j_dw_item + 6))
    t[j_dw_fr + 1 : j_dw_fr + 4] = s24_encode(dw_next - (j_dw_fr + 4))
    t += b"\xc2\x06"
    dw_cond = len(t)
    t[j_dw_cond + 1 : j_dw_cond + 4] = s24_encode(dw_cond - (j_dw_cond + 4))
    t += b"\x62\x06\x62\x04\x66" + u30_encode(prop("droppedWeapons")) + b"\x66" + u30_encode(prop("length"))
    t += b"\x15" + s24_encode(dw_loop - (len(t) + 4))
    after_dw = len(t)
    t[j_skip_dw + 1 : j_skip_dw + 4] = s24_encode(after_dw - (j_skip_dw + 4))
    t[j_null_dw + 1 : j_null_dw + 4] = s24_encode(after_dw - (j_null_dw + 4))

    # --- 2. One-Hit Kill (bonus[2]) with Boss Cutscene Safety & Reversible HP ---
    t += b"\xd2\x24\x02\x66" + u30_encode(ARR)
    j_ohk_off = len(t)
    t += b"\x12\x00\x00\x00"

    # ON branch:
    # A) activeBaddies: for each alive AI baddie (!rideable) with health > 1: save dict[b] = b.health; b.health = 1
    t += b"\x62\x04\x66" + u30_encode(prop("activeBaddies"))
    j_no_ab = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x24\x00\x63\x06"
    j_ab_cond = len(t)
    t += b"\x10\x00\x00\x00"
    ab_loop = len(t)
    t += b"\x09"
    t += b"\x62\x04\x66" + u30_encode(prop("activeBaddies")) + b"\x62\x06\x66" + u30_encode(ARR) + b"\x63\x07"
    j_ab_null = len(t)
    t += b"\x62\x07\x12\x00\x00\x00"
    t += b"\x62\x07\x66" + u30_encode(prop("alive"))
    j_ab_dead = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x62\x07\x66" + u30_encode(prop("rideable"))
    j_ab_ride = len(t)
    t += b"\x11\x00\x00\x00"
    t += b"\x62\x07\x66" + u30_encode(prop("health")) + b"\x24\x01"
    j_ab_le1 = len(t)
    t += b"\x16\x00\x00\x00"
    # save in dict if not already saved
    t += b"\x62\x05\x62\x07\x66" + u30_encode(ARR)
    j_ab_has = len(t)
    t += b"\x11\x00\x00\x00"
    t += b"\x62\x05\x62\x07\x62\x07\x66" + u30_encode(prop("health")) + b"\x61" + u30_encode(ARR)
    ab_set1 = len(t)
    t[j_ab_has + 1 : j_ab_has + 4] = s24_encode(ab_set1 - (j_ab_has + 4))
    t += b"\x62\x07\x24\x01\x61" + u30_encode(prop("health"))
    ab_next = len(t)
    t[j_ab_null + 3 : j_ab_null + 6] = s24_encode(ab_next - (j_ab_null + 6))
    t[j_ab_dead + 1 : j_ab_dead + 4] = s24_encode(ab_next - (j_ab_dead + 4))
    t[j_ab_ride + 1 : j_ab_ride + 4] = s24_encode(ab_next - (j_ab_ride + 4))
    t[j_ab_le1 + 1 : j_ab_le1 + 4] = s24_encode(ab_next - (j_ab_le1 + 4))
    t += b"\xc2\x06"
    ab_cond = len(t)
    t[j_ab_cond + 1 : j_ab_cond + 4] = s24_encode(ab_cond - (j_ab_cond + 4))
    t += b"\x62\x06\x62\x04\x66" + u30_encode(prop("activeBaddies")) + b"\x66" + u30_encode(prop("length"))
    t += b"\x15" + s24_encode(ab_loop - (len(t) + 4))
    after_ab = len(t)
    t[j_no_ab + 1 : j_no_ab + 4] = s24_encode(after_ab - (j_no_ab + 4))

    # B) Talos (Stage 1-4): clamp leftHealth & rightHealth to <= 1; if either <= 0 while !playedDeath, set the other to 0 too so 1 Achilles heel hit triggers the full bronze collapse cutscene!
    t += b"\x62\x04\x66" + u30_encode(prop("talos")) + b"\x63\x07"
    j_no_talos = len(t)
    t += b"\x62\x07\x12\x00\x00\x00"
    t += b"\x62\x07\x66" + u30_encode(prop("alive"))
    j_talos_dead = len(t)
    t += b"\x12\x00\x00\x00"
    # save [leftHealth, rightHealth] if > 1
    t += b"\x62\x07\x66" + u30_encode(prop("leftHealth")) + b"\x24\x01"
    j_tl_le1 = len(t)
    t += b"\x16\x00\x00\x00"
    t += b"\x62\x05\x62\x07\x62\x07\x66" + u30_encode(prop("leftHealth")) + b"\x62\x07\x66" + u30_encode(prop("rightHealth")) + b"\x56\x02\x61" + u30_encode(ARR)
    t += b"\x62\x07\x24\x01\x61" + u30_encode(prop("leftHealth"))
    tl_chk_r = len(t)
    t[j_tl_le1 + 1 : j_tl_le1 + 4] = s24_encode(tl_chk_r - (j_tl_le1 + 4))
    t += b"\x62\x07\x66" + u30_encode(prop("rightHealth")) + b"\x24\x01"
    j_tr_le1 = len(t)
    t += b"\x16\x00\x00\x00"
    t += b"\x62\x07\x24\x01\x61" + u30_encode(prop("rightHealth"))
    tr_done = len(t)
    t[j_tr_le1 + 1 : j_tr_le1 + 4] = s24_encode(tr_done - (j_tr_le1 + 4))
    # If one heel just got hit to <= 0, set the other to 0 too so Talos plays its full collapse cutscene in 1 hit!
    t += b"\x62\x07\x66" + u30_encode(prop("leftHealth")) + b"\x24\x00"
    j_tl_gt0 = len(t)
    t += b"\x17\x00\x00\x00"  # ifgt
    t += b"\x62\x07\x24\x00\x61" + u30_encode(prop("rightHealth"))
    tl_gt0_lbl = len(t)
    t[j_tl_gt0 + 1 : j_tl_gt0 + 4] = s24_encode(tl_gt0_lbl - (j_tl_gt0 + 4))
    t += b"\x62\x07\x66" + u30_encode(prop("rightHealth")) + b"\x24\x00"
    j_tr_gt0 = len(t)
    t += b"\x17\x00\x00\x00"
    t += b"\x62\x07\x24\x00\x61" + u30_encode(prop("leftHealth"))
    after_talos = len(t)
    t[j_no_talos + 3 : j_no_talos + 6] = s24_encode(after_talos - (j_no_talos + 6))
    t[j_talos_dead + 1 : j_talos_dead + 4] = s24_encode(after_talos - (j_talos_dead + 4))
    t[j_tr_gt0 + 1 : j_tr_gt0 + 4] = s24_encode(after_talos - (j_tr_gt0 + 4))

    # C) Cyclopse / Behemoth (Stage 3-4):
    #    - 1 chin hit drops head (chinHitCount = HITSTODOWN - 1 when mode == UP)
    #    - 1 eye hit kills Behemoth cleanly via checkConnected -> gotoAndPlay("dead") -> Princess cutscene!
    t += b"\x62\x04\x66" + u30_encode(prop("cyclopse")) + b"\x63\x07"
    j_no_cyc = len(t)
    t += b"\x62\x07\x12\x00\x00\x00"
    t += b"\x62\x07\x66" + u30_encode(prop("alive"))
    j_cyc_dead = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x62\x07\x66" + u30_encode(prop("health")) + b"\x24\x01"
    j_cyc_le1 = len(t)
    t += b"\x16\x00\x00\x00"
    t += b"\x62\x05\x62\x07\x62\x07\x66" + u30_encode(prop("health")) + b"\x61" + u30_encode(ARR)
    t += b"\x62\x07\x24\x01\x61" + u30_encode(prop("health"))
    cyc_chin = len(t)
    t[j_cyc_le1 + 1 : j_cyc_le1 + 4] = s24_encode(cyc_chin - (j_cyc_le1 + 4))
    # Set chinHitCount = Cyclopse.HITSTODOWN - 1 if smaller
    t += b"\x60" + u30_encode(b.qname("com.nitrome.beatemup", "Cyclopse")) + b"\x66" + u30_encode(prop("HITSTODOWN")) + b"\x24\x01\xa1\x63\x09"
    t += b"\x62\x07\x66" + u30_encode(prop("chinHitCount")) + b"\x62\x09"
    j_chin_ok = len(t)
    t += b"\x18\x00\x00\x00"  # ifge
    t += b"\x62\x07\x62\x09\x61" + u30_encode(prop("chinHitCount"))
    after_cyc = len(t)
    t[j_no_cyc + 3 : j_no_cyc + 6] = s24_encode(after_cyc - (j_no_cyc + 6))
    t[j_cyc_dead + 1 : j_cyc_dead + 4] = s24_encode(after_cyc - (j_cyc_dead + 4))
    t[j_chin_ok + 1 : j_chin_ok + 4] = s24_encode(after_cyc - (j_chin_ok + 4))
    j_tick_done = len(t)
    t += b"\x10\x00\x00\x00"

    # OFF branch for oneHitKill: restore untouched enemy/boss HP from weak Dictionary!
    ohk_off_lbl = len(t)
    t[j_ohk_off + 1 : j_ohk_off + 4] = s24_encode(ohk_off_lbl - (j_ohk_off + 4))
    # Restore activeBaddies if alive and health == 1 and dict[b] > 1
    t += b"\x62\x04\x66" + u30_encode(prop("activeBaddies"))
    j_off_noab = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x24\x00\x63\x06"
    j_off_cond = len(t)
    t += b"\x10\x00\x00\x00"
    off_loop = len(t)
    t += b"\x09"
    t += b"\x62\x04\x66" + u30_encode(prop("activeBaddies")) + b"\x62\x06\x66" + u30_encode(ARR) + b"\x63\x07"
    j_off_null = len(t)
    t += b"\x62\x07\x12\x00\x00\x00"
    t += b"\x62\x05\x62\x07\x66" + u30_encode(ARR) + b"\x63\x09"
    j_off_nosav = len(t)
    t += b"\x62\x09\x12\x00\x00\x00"
    t += b"\x62\x07\x66" + u30_encode(prop("alive"))
    j_off_dead = len(t)
    t += b"\x12\x00\x00\x00"
    t += b"\x62\x07\x62\x09\x61" + u30_encode(prop("health"))
    off_del = len(t)
    t[j_off_dead + 1 : j_off_dead + 4] = s24_encode(off_del - (j_off_dead + 4))
    t += b"\x62\x05\x62\x07\x6a" + u30_encode(ARR) + b"\x29"  # delete dict[b]; pop
    off_next = len(t)
    t[j_off_null + 3 : j_off_null + 6] = s24_encode(off_next - (j_off_null + 6))
    t[j_off_nosav + 3 : j_off_nosav + 6] = s24_encode(off_next - (j_off_nosav + 6))
    t += b"\xc2\x06"
    off_cond = len(t)
    t[j_off_cond + 1 : j_off_cond + 4] = s24_encode(off_cond - (j_off_cond + 4))
    t += b"\x62\x06\x62\x04\x66" + u30_encode(prop("activeBaddies")) + b"\x66" + u30_encode(prop("length"))
    t += b"\x15" + s24_encode(off_loop - (len(t) + 4))
    after_off_ab = len(t)
    t[j_off_noab + 1 : j_off_noab + 4] = s24_encode(after_off_ab - (j_off_noab + 4))

    # Restore Talos & Cyclopse if saved
    t += b"\x62\x04\x66" + u30_encode(prop("talos")) + b"\x63\x07"
    j_off_notl = len(t)
    t += b"\x62\x07\x12\x00\x00\x00"
    t += b"\x62\x05\x62\x07\x66" + u30_encode(ARR) + b"\x63\x09"
    j_off_notlsav = len(t)
    t += b"\x62\x09\x12\x00\x00\x00"
    t += b"\x62\x07\x62\x09\x24\x00\x66" + u30_encode(ARR) + b"\x61" + u30_encode(prop("leftHealth"))
    t += b"\x62\x07\x62\x09\x24\x01\x66" + u30_encode(ARR) + b"\x61" + u30_encode(prop("rightHealth"))
    t += b"\x62\x05\x62\x07\x6a" + u30_encode(ARR) + b"\x29"
    after_off_tl = len(t)
    t[j_off_notl + 3 : j_off_notl + 6] = s24_encode(after_off_tl - (j_off_notl + 6))
    t[j_off_notlsav + 3 : j_off_notlsav + 6] = s24_encode(after_off_tl - (j_off_notlsav + 6))

    t += b"\x62\x04\x66" + u30_encode(prop("cyclopse")) + b"\x63\x07"
    j_off_nocyc = len(t)
    t += b"\x62\x07\x12\x00\x00\x00"
    t += b"\x62\x05\x62\x07\x66" + u30_encode(ARR) + b"\x63\x09"
    j_off_nocycsav = len(t)
    t += b"\x62\x09\x12\x00\x00\x00"
    t += b"\x62\x07\x62\x09\x61" + u30_encode(prop("health"))
    t += b"\x62\x07\x24\x00\x61" + u30_encode(prop("chinHitCount"))
    t += b"\x62\x05\x62\x07\x6a" + u30_encode(ARR) + b"\x29"
    tick_end = len(t)
    t[j_off_nocyc + 3 : j_off_nocyc + 6] = s24_encode(tick_end - (j_off_nocyc + 6))
    t[j_off_nocycsav + 3 : j_off_nocycsav + 6] = s24_encode(tick_end - (j_off_nocycsav + 6))
    t[j_tick_done + 1 : j_tick_done + 4] = s24_encode(tick_end - (j_tick_done + 4))
    t += b"\x47"  # returnvoid

    # --- Method 2: onCommand(cmd: *, arg1: * = "", arg2: * = "") : String ---
    # Locals: 0:this, 1:cmd, 2:arg1, 3:arg2, 4:bonus, 5:tl, 6:fgm, 7:parts/num, 8:plrs, 9:out
    c = bytearray()
    c += b"\xd0\x30"
    c += b"\x60" + u30_encode(b.qname("", "NitromeGame")) + b"\x66" + u30_encode(prop("bonus")) + b"\x63\x04"
    c += b"\x60" + u30_encode(b.qname("", "NitromeGame")) + b"\x66" + u30_encode(prop("timeline")) + b"\x63\x05"
    # Guard if called on Frame 1 before NitromeGame.init sets timeline (still allow setCheats on bonus!):
    early_s = b.s("preloader|1|1|1|0|0|0|0|0|-1|-1|-1|-1|0|-1|-1|-1|-1")
    c += b"\x62\x04\x11" + s24_encode(2 + len(u30_encode(early_s))) + b"\x2c" + u30_encode(early_s) + b"\x48"

    # Branch 1: cmd == "setCheats" -> arg1 is "1,0,1" (infHealth, infWeapon, oneHitKill)
    c += b"\xd1\x2c" + u30_encode(b.s("setCheats"))
    j_not_sc = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\xd2\x70\x2c" + u30_encode(b.s(",")) + b"\x46" + u30_encode(prop("split")) + b"\x01\x63\x07"
    for idx in range(3):
        c += b"\x62\x04" + bytes((0x24, idx))
        c += b"\x62\x07" + bytes((0x24, idx)) + b"\x66" + u30_encode(ARR) + b"\x2c" + u30_encode(b.s("1")) + b"\xab"  # equals
        c += b"\x61" + u30_encode(ARR)
    # Run immediate tick via bonus[6](null) so state updates synchronously before returning!
    c += b"\x62\x04\x24\x06\x66" + u30_encode(ARR) + b"\x20\x20\x41\x01\x29"
    j_to_state_1 = len(c)
    c += b"\x10\x00\x00\x00"
    not_sc_lbl = len(c)
    c[j_not_sc + 1 : j_not_sc + 4] = s24_encode(not_sc_lbl - (j_not_sc + 4))

    # Branch 2: cmd == "unlockAllLevels"
    c += b"\xd1\x2c" + u30_encode(b.s("unlockAllLevels"))
    j_not_ul = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\x60" + u30_encode(b.qname("", "NitromeGame")) + b"\x24\x00\x4f" + u30_encode(prop("unlockAllLevels")) + b"\x01"
    c += b"\x60" + u30_encode(b.qname("", "NitromeGame")) + b"\x24\x01\x4f" + u30_encode(prop("unlockAllLevels")) + b"\x01"
    c += b"\x62\x04\x24\x03\x26\x61" + u30_encode(ARR)  # bonus[3] = true
    # If currently viewing level_select, re-enter frame so all 12 LevelStartButtons refresh unlocked state immediately!
    j_ul_tl = len(c)
    c += b"\x62\x05\x12\x00\x00\x00"
    c += b"\x62\x05\x66" + u30_encode(prop("currentLabel")) + b"\x2c" + u30_encode(b.s("level_select"))
    j_ul_notls = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\x62\x05\x24\x31\x4f" + u30_encode(prop("gotoAndStop")) + b"\x01"
    c += b"\x62\x05\x2c" + u30_encode(b.s("level_select")) + b"\x4f" + u30_encode(prop("gotoAndStop")) + b"\x01"
    ul_done_lbl = len(c)
    c[j_ul_tl + 3 : j_ul_tl + 6] = s24_encode(ul_done_lbl - (j_ul_tl + 6))
    c[j_ul_notls + 1 : j_ul_notls + 4] = s24_encode(ul_done_lbl - (j_ul_notls + 4))
    c += b"\x62\x04\x24\x06\x66" + u30_encode(ARR) + b"\x20\x20\x41\x01\x29"
    j_to_state_2 = len(c)
    c += b"\x10\x00\x00\x00"
    not_ul_lbl = len(c)
    c[j_not_ul + 1 : j_not_ul + 4] = s24_encode(not_ul_lbl - (j_not_ul + 4))

    # Branch 3: cmd == "jumpToLevel" (arg1 = 1..12, arg2 = 1|2)
    c += b"\xd1\x2c" + u30_encode(b.s("jumpToLevel"))
    j_not_jl = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\xd2\x73\x63\x07"  # lv = int(arg1)
    c += b"\xd3\x73\x63\x08"  # plrs = int(arg2)
    # Clamp lv 1..12, plrs 1..2
    c += b"\x62\x07\x24\x01\x18\x04\x00\x00\x24\x01\x63\x07"
    c += b"\x62\x07\x24\x0c\x16\x04\x00\x00\x24\x0c\x63\x07"
    c += b"\x62\x08\x24\x02\x13\x04\x00\x00\x24\x01\x63\x08"
    # Unlock all levels
    c += b"\x60" + u30_encode(b.qname("", "NitromeGame")) + b"\x24\x00\x4f" + u30_encode(prop("unlockAllLevels")) + b"\x01"
    c += b"\x62\x04\x24\x03\x26\x61" + u30_encode(ARR)
    # Stop active game if running
    c += b"\x62\x05\x66" + u30_encode(prop("myFightingGame")) + b"\x63\x06"
    j_jl_nofgm = len(c)
    c += b"\x62\x06\x12\x00\x00\x00"
    c += b"\x62\x06\x4f" + u30_encode(prop("stopGame")) + b"\x00"
    c += b"\x62\x05\x20\x61" + u30_encode(prop("myFightingGame"))
    jl_nofgm_lbl = len(c)
    c[j_jl_nofgm + 3 : j_jl_nofgm + 6] = s24_encode(jl_nofgm_lbl - (j_jl_nofgm + 6))
    # Initialize Controller if not yet inited (e.g. jumped directly from Nitrome logo before frame 20!)
    c += b"\x60" + u30_encode(b.qname("com.nitrome.beatemup", "Controller")) + b"\x66" + u30_encode(prop("inited"))
    j_ctrl_inited = len(c)
    c += b"\x11\x00\x00\x00"
    c += b"\x60" + u30_encode(b.qname("com.nitrome.beatemup", "Controller")) + b"\x62\x05\x26\x4f" + u30_encode(prop("init")) + b"\x02"
    ctrl_inited_lbl = len(c)
    c[j_ctrl_inited + 1 : j_ctrl_inited + 4] = s24_encode(ctrl_inited_lbl - (j_ctrl_inited + 4))
    # Ensure SoundManager exists on tl.sm AND is added to display list so NitromeGame.sound_manager is set!
    c += b"\x62\x05\x66" + u30_encode(prop("sm"))
    j_has_sm = len(c)
    c += b"\x11\x00\x00\x00"
    c += b"\x62\x05\x5d" + u30_encode(b.qname("com.nitrome.game", "SoundManager")) + b"\x4a" + u30_encode(b.qname("com.nitrome.game", "SoundManager")) + b"\x00\x61" + u30_encode(prop("sm"))
    c += b"\x62\x05\x66" + u30_encode(prop("sm")) + b"\x24\x9c\x61" + u30_encode(prop("x"))
    c += b"\x62\x05\x66" + u30_encode(prop("sm")) + b"\x24\x9c\x61" + u30_encode(prop("y"))
    c += b"\x62\x05\x62\x05\x66" + u30_encode(prop("sm")) + b"\x4f" + u30_encode(prop("addChild")) + b"\x01"
    has_sm_lbl = len(c)
    c[j_has_sm + 1 : j_has_sm + 4] = s24_encode(has_sm_lbl - (j_has_sm + 4))
    # Configure P1 / P2 keyboard control assignments cleanly:
    FGM_CLS = b.qname("com.nitrome.beatemup", "FightingGameMain")
    CTRL_CLS = b.qname("com.nitrome.beatemup", "Controller")
    JB_CLS = b.qname("com.nitrome.game", "JoinButton")
    SCORE_CLS = b.qname("com.nitrome.game", "Score")
    c += b"\x60" + u30_encode(FGM_CLS) + b"\x60" + u30_encode(FGM_CLS) + b"\x66" + u30_encode(prop("CONTROL_KEY1")) + b"\x61" + u30_encode(prop("p1ControlType"))
    c += b"\x60" + u30_encode(FGM_CLS) + b"\x26\x61" + u30_encode(prop("key1Assigned"))
    # if plrs == 2: p2ControlType = CONTROL_KEY2, key2Assigned = true; else CONTROL_NOT_SET, false
    c += b"\x62\x08\x24\x02"
    j_is_1p = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\x60" + u30_encode(FGM_CLS) + b"\x60" + u30_encode(FGM_CLS) + b"\x66" + u30_encode(prop("CONTROL_KEY2")) + b"\x61" + u30_encode(prop("p2ControlType"))
    c += b"\x60" + u30_encode(FGM_CLS) + b"\x26\x61" + u30_encode(prop("key2Assigned"))
    j_p2_done = len(c)
    c += b"\x10\x00\x00\x00"
    is_1p_lbl = len(c)
    c[j_is_1p + 1 : j_is_1p + 4] = s24_encode(is_1p_lbl - (j_is_1p + 4))
    c += b"\x60" + u30_encode(FGM_CLS) + b"\x60" + u30_encode(FGM_CLS) + b"\x66" + u30_encode(prop("CONTROL_NOT_SET")) + b"\x61" + u30_encode(prop("p2ControlType"))
    c += b"\x60" + u30_encode(FGM_CLS) + b"\x27\x61" + u30_encode(prop("key2Assigned"))
    p2_done_lbl = len(c)
    c[j_p2_done + 1 : j_p2_done + 4] = s24_encode(p2_done_lbl - (j_p2_done + 4))
    c += b"\x60" + u30_encode(FGM_CLS) + b"\x60" + u30_encode(FGM_CLS) + b"\x66" + u30_encode(prop("CONTROL_NOT_SET")) + b"\x61" + u30_encode(prop("p3ControlType"))
    c += b"\x60" + u30_encode(FGM_CLS) + b"\x60" + u30_encode(FGM_CLS) + b"\x66" + u30_encode(prop("CONTROL_NOT_SET")) + b"\x61" + u30_encode(prop("p4ControlType"))
    c += b"\x60" + u30_encode(JB_CLS) + b"\x62\x08\x61" + u30_encode(prop("numPlayersJoined"))
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x62\x08\x61" + u30_encode(prop("startPlayers"))
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x62\x07\x61" + u30_encode(prop("selectedLevel"))
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x27\x61" + u30_encode(prop("paused"))
    c += b"\x60" + u30_encode(SCORE_CLS) + b"\x24\x00\x61" + u30_encode(prop("value"))
    # Jump to "game" (step through frame 99 if already on frame 100 so frame100 script always fires)
    c += b"\x62\x05\x66" + u30_encode(prop("currentFrame")) + b"\x24\x64"
    j_not_100 = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\x62\x05\x24\x63\x4f" + u30_encode(prop("gotoAndStop")) + b"\x01"
    not_100_lbl = len(c)
    c[j_not_100 + 1 : j_not_100 + 4] = s24_encode(not_100_lbl - (j_not_100 + 4))
    c += b"\x62\x05\x2c" + u30_encode(b.s("game")) + b"\x4f" + u30_encode(prop("gotoAndStop")) + b"\x01"
    j_to_state_3 = len(c)
    c += b"\x10\x00\x00\x00"
    not_jl_lbl = len(c)
    c[j_not_jl + 1 : j_not_jl + 4] = s24_encode(not_jl_lbl - (j_not_jl + 4))

    # Branch 4: cmd == "togglePause"
    c += b"\xd1\x2c" + u30_encode(b.s("togglePause"))
    j_not_tp = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\x62\x05\x66" + u30_encode(prop("currentLabel")) + b"\x2c" + u30_encode(b.s("the_game"))
    j_tp_skip = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x66" + u30_encode(prop("paused"))
    j_tp_pause = len(c)
    c += b"\x12\x00\x00\x00"
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x4f" + u30_encode(prop("unpauseGame")) + b"\x00"
    j_tp_done = len(c)
    c += b"\x10\x00\x00\x00"
    tp_pause_lbl = len(c)
    c[j_tp_pause + 1 : j_tp_pause + 4] = s24_encode(tp_pause_lbl - (j_tp_pause + 4))
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x4f" + u30_encode(prop("pauseGame")) + b"\x00"
    tp_done_lbl = len(c)
    c[j_tp_done + 1 : j_tp_done + 4] = s24_encode(tp_done_lbl - (j_tp_done + 4))
    c[j_tp_skip + 1 : j_tp_skip + 4] = s24_encode(tp_done_lbl - (j_tp_skip + 4))
    j_to_state_4 = len(c)
    c += b"\x10\x00\x00\x00"
    not_tp_lbl = len(c)
    c[j_not_tp + 1 : j_not_tp + 4] = s24_encode(not_tp_lbl - (j_not_tp + 4))

    # Branch 5: cmd == "skipToTitle"
    c += b"\xd1\x2c" + u30_encode(b.s("skipToTitle"))
    j_not_st = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x66" + u30_encode(prop("inited"))
    j_st_in = len(c)
    c += b"\x11\x00\x00\x00"
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x62\x05\x26\x4f" + u30_encode(prop("init")) + b"\x02"
    st_in_lbl = len(c)
    c[j_st_in + 1 : j_st_in + 4] = s24_encode(st_in_lbl - (j_st_in + 4))
    c += b"\x62\x05\x66" + u30_encode(prop("sm"))
    j_st_sm = len(c)
    c += b"\x11\x00\x00\x00"
    c += b"\x62\x05\x5d" + u30_encode(b.qname("com.nitrome.game", "SoundManager")) + b"\x4a" + u30_encode(b.qname("com.nitrome.game", "SoundManager")) + b"\x00\x61" + u30_encode(prop("sm"))
    c += b"\x62\x05\x66" + u30_encode(prop("sm")) + b"\x24\x9c\x61" + u30_encode(prop("x"))
    c += b"\x62\x05\x66" + u30_encode(prop("sm")) + b"\x24\x9c\x61" + u30_encode(prop("y"))
    c += b"\x62\x05\x62\x05\x66" + u30_encode(prop("sm")) + b"\x4f" + u30_encode(prop("addChild")) + b"\x01"
    st_sm_lbl = len(c)
    c[j_st_sm + 1 : j_st_sm + 4] = s24_encode(st_sm_lbl - (j_st_sm + 4))
    c += b"\x62\x05\x2c" + u30_encode(b.s("title_screen")) + b"\x4f" + u30_encode(prop("gotoAndStop")) + b"\x01"
    j_to_state_5 = len(c)
    c += b"\x10\x00\x00\x00"
    not_st_lbl = len(c)
    c[j_not_st + 1 : j_not_st + 4] = s24_encode(not_st_lbl - (j_not_st + 4))

    # Branch 6: cmd == "gotoLevelSelect" (unlocks all 12 levels and opens Ancient Greece world map)
    c += b"\xd1\x2c" + u30_encode(b.s("gotoLevelSelect"))
    j_not_gls = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\x60" + u30_encode(b.qname("", "NitromeGame")) + b"\x24\x00\x4f" + u30_encode(prop("unlockAllLevels")) + b"\x01"
    c += b"\x62\x04\x24\x03\x26\x61" + u30_encode(ARR)
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x66" + u30_encode(prop("inited"))
    j_gls_in = len(c)
    c += b"\x11\x00\x00\x00"
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x62\x05\x26\x4f" + u30_encode(prop("init")) + b"\x02"
    gls_in_lbl = len(c)
    c[j_gls_in + 1 : j_gls_in + 4] = s24_encode(gls_in_lbl - (j_gls_in + 4))
    c += b"\x62\x05\x66" + u30_encode(prop("myFightingGame")) + b"\x63\x06"
    j_gls_nofgm = len(c)
    c += b"\x62\x06\x12\x00\x00\x00"
    c += b"\x62\x06\x4f" + u30_encode(prop("stopGame")) + b"\x00"
    c += b"\x62\x05\x20\x61" + u30_encode(prop("myFightingGame"))
    gls_nofgm_lbl = len(c)
    c[j_gls_nofgm + 3 : j_gls_nofgm + 6] = s24_encode(gls_nofgm_lbl - (j_gls_nofgm + 6))
    c += b"\x62\x05\x24\x31\x4f" + u30_encode(prop("gotoAndStop")) + b"\x01"
    c += b"\x62\x05\x2c" + u30_encode(b.s("level_select")) + b"\x4f" + u30_encode(prop("gotoAndStop")) + b"\x01"
    j_to_state_6 = len(c)
    c += b"\x10\x00\x00\x00"
    not_gls_lbl = len(c)
    c[j_not_gls + 1 : j_not_gls + 4] = s24_encode(not_gls_lbl - (j_not_gls + 4))

    # Branch 7: cmd == "warpToBoss" (advances scroll cleanly to final Boss arena for automated verification & snapshots)
    c += b"\xd1\x2c" + u30_encode(b.s("warpToBoss"))
    j_not_wtb = len(c)
    c += b"\x14\x00\x00\x00"
    c += b"\x62\x05\x66" + u30_encode(prop("myFightingGame")) + b"\x63\x06"
    j_wtb_nofgm = len(c)
    c += b"\x62\x06\x12\x00\x00\x00"
    # pausePointsArrayOffset = Math.max(0, pausePoints.length - (selectedLevel == 10 ? 2 : 1))
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x66" + u30_encode(prop("levelInfo")) + b"\x66" + u30_encode(prop("pausePoints")) + b"\x66" + u30_encode(prop("length"))
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x66" + u30_encode(prop("selectedLevel")) + b"\x24\x0a\x13\x06\x00\x00\x24\x01\x10\x02\x00\x00\x24\x02"
    c += b"\xa1\x63\x07"
    c += b"\x62\x07\x24\x00\x18\x04\x00\x00\x24\x00\x63\x07"
    c += b"\x62\x06\x62\x07\x61" + u30_encode(prop("pausePointsArrayOffset"))
    # baddieCount = baddiesKilled = Math.max(0, allBaddies.length - 5) so Boss + escort never get skipped
    c += b"\x60" + u30_encode(CTRL_CLS) + b"\x66" + u30_encode(prop("levelInfo")) + b"\x66" + u30_encode(prop("allBaddies")) + b"\x66" + u30_encode(prop("length")) + b"\x24\x05\xa1\x63\x07"
    c += b"\x62\x07\x24\x00\x18\x04\x00\x00\x24\x00\x63\x07"
    c += b"\x62\x06\x62\x07\x61" + u30_encode(prop("baddieCount"))
    c += b"\x62\x06\x62\x07\x61" + u30_encode(prop("baddiesKilled"))
    # Loop up to 320 steps of scrollBG(-30) + updateDisplayClips() + updateBaddies() until atPausePoint(-30)
    c += b"\x24\x00\x63\x08"  # step = 0
    j_wtb_cond = len(c)
    c += b"\x10\x00\x00\x00"
    wtb_loop = len(c)
    c += b"\x09"
    c += b"\x62\x06\x24\xe2\x46" + u30_encode(prop("atPausePoint")) + b"\x01"  # -30
    j_wtb_hit = len(c)
    c += b"\x11\x00\x00\x00"
    c += b"\x62\x06\x24\xe2\x4f" + u30_encode(prop("scrollBG")) + b"\x01"
    c += b"\x62\x06\x4f" + u30_encode(prop("updateDisplayClips")) + b"\x00"
    c += b"\x62\x06\x4f" + u30_encode(prop("updateBaddies")) + b"\x00"
    c += b"\xc2\x08"
    wtb_cond = len(c)
    c[j_wtb_cond + 1 : j_wtb_cond + 4] = s24_encode(wtb_cond - (j_wtb_cond + 4))
    c += b"\x62\x08\x25" + u30_encode(320)
    c += b"\x15" + s24_encode(wtb_loop - (len(c) + 4))
    wtb_done_scroll = len(c)
    c[j_wtb_hit + 1 : j_wtb_hit + 4] = s24_encode(wtb_done_scroll - (j_wtb_hit + 4))
    # Position P1 (and P2 if present) cleanly inside the Boss Arena (-midLayer.x + 150 / + 215)
    c += b"\x62\x06\x66" + u30_encode(prop("p1Character"))
    j_wtb_nop1 = len(c)
    c += b"\x12\x00\x00\x00"
    c += b"\x62\x06\x66" + u30_encode(prop("p1Character")) + b"\x24\x00\x62\x06\x66" + u30_encode(prop("midLayer")) + b"\x66" + u30_encode(prop("x")) + b"\xa1\x25" + u30_encode(150) + b"\xa0\x61" + u30_encode(prop("xPos"))
    wtb_nop1_lbl = len(c)
    c[j_wtb_nop1 + 1 : j_wtb_nop1 + 4] = s24_encode(wtb_nop1_lbl - (j_wtb_nop1 + 4))
    c += b"\x62\x06\x66" + u30_encode(prop("p2Character"))
    j_wtb_nop2 = len(c)
    c += b"\x12\x00\x00\x00"
    c += b"\x62\x06\x66" + u30_encode(prop("p2Character")) + b"\x24\x00\x62\x06\x66" + u30_encode(prop("midLayer")) + b"\x66" + u30_encode(prop("x")) + b"\xa1\x25" + u30_encode(215) + b"\xa0\x61" + u30_encode(prop("xPos"))
    wtb_nop2_lbl = len(c)
    c[j_wtb_nop2 + 1 : j_wtb_nop2 + 4] = s24_encode(wtb_nop2_lbl - (j_wtb_nop2 + 4))
    c += b"\x62\x06\x4f" + u30_encode(prop("updateBaddies")) + b"\x00"
    c[j_wtb_nofgm + 3 : j_wtb_nofgm + 6] = s24_encode(len(c) - (j_wtb_nofgm + 6))

    # Build state string:
    # label|frame|selectedLevel|startPlayers|paused|infH|infW|ohk|allUn|p1HP|p2HP|p1W|p2W|baddiesAlive|talosHP|cyclopsHP|p1X|p2X
    state_lbl = len(c)
    c[j_not_wtb + 1 : j_not_wtb + 4] = s24_encode(state_lbl - (j_not_wtb + 4))
    c[j_to_state_1 + 1 : j_to_state_1 + 4] = s24_encode(state_lbl - (j_to_state_1 + 4))
    c[j_to_state_2 + 1 : j_to_state_2 + 4] = s24_encode(state_lbl - (j_to_state_2 + 4))
    c[j_to_state_3 + 1 : j_to_state_3 + 4] = s24_encode(state_lbl - (j_to_state_3 + 4))
    c[j_to_state_4 + 1 : j_to_state_4 + 4] = s24_encode(state_lbl - (j_to_state_4 + 4))
    c[j_to_state_5 + 1 : j_to_state_5 + 4] = s24_encode(state_lbl - (j_to_state_5 + 4))
    c[j_to_state_6 + 1 : j_to_state_6 + 4] = s24_encode(state_lbl - (j_to_state_6 + 4))

    c += b"\x62\x05\x11" + s24_encode(2 + len(u30_encode(early_s))) + b"\x2c" + u30_encode(early_s) + b"\x48"
    SEP = b"\x2c" + u30_encode(b.s("|"))
    c += b"\x62\x05\x66" + u30_encode(prop("currentLabel")) + b"\x70"
    c += SEP + b"\xa0\x62\x05\x66" + u30_encode(prop("currentFrame")) + b"\xa0"
    c += SEP + b"\xa0\x60" + u30_encode(CTRL_CLS) + b"\x66" + u30_encode(prop("selectedLevel")) + b"\xa0"
    c += SEP + b"\xa0\x60" + u30_encode(CTRL_CLS) + b"\x66" + u30_encode(prop("startPlayers")) + b"\xa0"
    c += SEP + b"\xa0\x60" + u30_encode(CTRL_CLS) + b"\x66" + u30_encode(prop("paused")) + b"\x73\xa0"
    for idx in range(4):
        c += SEP + b"\xa0\x62\x04" + bytes((0x24, idx)) + b"\x66" + u30_encode(ARR) + b"\x73\xa0"
    c += b"\x63\x09"  # out

    c += b"\x62\x05\x66" + u30_encode(prop("myFightingGame")) + b"\x63\x06"
    j_st_nofgm = len(c)
    c += b"\x62\x06\x12\x00\x00\x00"
    # p1HP, p2HP, p1W, p2W, baddiesAlive, talosHP, cyclopsHP, p1X, p2X
    # Helper inline for (obj ? prop : -1)
    for char_prop, field in [
        ("p1Character", "health"),
        ("p2Character", "health"),
        ("p1Character", "weaponType"),
        ("p2Character", "weaponType"),
    ]:
        c += b"\x62\x09" + SEP + b"\xa0"
        c += b"\x62\x06\x66" + u30_encode(prop(char_prop)) + b"\x2a"
        j_n = len(c)
        c += b"\x12\x00\x00\x00"
        c += b"\x66" + u30_encode(prop(field))
        j_d = len(c)
        c += b"\x10\x00\x00\x00"
        nl = len(c)
        c[j_n + 1 : j_n + 4] = s24_encode(nl - (j_n + 4))
        c += b"\x29\x24\xff"  # pop; pushbyte -1
        dl = len(c)
        c[j_d + 1 : j_d + 4] = s24_encode(dl - (j_d + 4))
        c += b"\xa0\x63\x09"

    # Count alive AI baddies
    c += b"\x24\x00\x63\x07"  # count = 0
    c += b"\x24\x00\x63\x08"  # k = 0
    j_bc_cond = len(c)
    c += b"\x10\x00\x00\x00"
    bc_loop = len(c)
    c += b"\x09"
    c += b"\x62\x06\x66" + u30_encode(prop("activeBaddies")) + b"\x62\x08\x66" + u30_encode(ARR)
    c += b"\x2a"
    j_bc_null = len(c)
    c += b"\x12\x00\x00\x00"
    c += b"\x66" + u30_encode(prop("alive"))
    j_bc_dead = len(c)
    c += b"\x12\x00\x00\x00"
    c += b"\xc2\x07"
    j_bc_done = len(c)
    c += b"\x10\x00\x00\x00"
    bc_pop_lbl = len(c)
    c += b"\x29"
    bc_after_lbl = len(c)
    c[j_bc_null + 1 : j_bc_null + 4] = s24_encode(bc_pop_lbl - (j_bc_null + 4))
    c[j_bc_dead + 1 : j_bc_dead + 4] = s24_encode(bc_after_lbl - (j_bc_dead + 4))
    c[j_bc_done + 1 : j_bc_done + 4] = s24_encode(bc_after_lbl - (j_bc_done + 4))
    c += b"\xc2\x08"
    bc_cond = len(c)
    c[j_bc_cond + 1 : j_bc_cond + 4] = s24_encode(bc_cond - (j_bc_cond + 4))
    c += b"\x62\x08\x62\x06\x66" + u30_encode(prop("activeBaddies")) + b"\x66" + u30_encode(prop("length"))
    c += b"\x15" + s24_encode(bc_loop - (len(c) + 4))
    c += b"\x62\x09" + SEP + b"\xa0\x62\x07\xa0\x63\x09"

    # talosHP (leftHealth + rightHealth or -1), cyclopsHP (health or -1), p1X, p2X
    c += b"\x62\x09" + SEP + b"\xa0\x62\x06\x66" + u30_encode(prop("talos")) + b"\x2a"
    j_tn = len(c)
    c += b"\x12\x00\x00\x00"
    c += b"\x2a\x66" + u30_encode(prop("leftHealth")) + b"\x2b\x66" + u30_encode(prop("rightHealth")) + b"\xa0"
    j_td = len(c)
    c += b"\x10\x00\x00\x00"
    tn_lbl = len(c)
    c[j_tn + 1 : j_tn + 4] = s24_encode(tn_lbl - (j_tn + 4))
    c += b"\x29\x24\xff"
    td_lbl = len(c)
    c[j_td + 1 : j_td + 4] = s24_encode(td_lbl - (j_td + 4))
    c += b"\xa0\x63\x09"

    for char_prop, field in [
        ("cyclopse", "health"),
        ("p1Character", "xPos"),
        ("p2Character", "xPos"),
    ]:
        c += b"\x62\x09" + SEP + b"\xa0"
        c += b"\x62\x06\x66" + u30_encode(prop(char_prop)) + b"\x2a"
        j_n = len(c)
        c += b"\x12\x00\x00\x00"
        c += b"\x66" + u30_encode(prop(field)) + b"\x73"
        j_d = len(c)
        c += b"\x10\x00\x00\x00"
        nl = len(c)
        c[j_n + 1 : j_n + 4] = s24_encode(nl - (j_n + 4))
        c += b"\x29\x24\xff"
        dl = len(c)
        c[j_d + 1 : j_d + 4] = s24_encode(dl - (j_d + 4))
        c += b"\xa0\x63\x09"

    j_st_ret = len(c)
    c += b"\x10\x00\x00\x00"
    st_nofgm_lbl = len(c)
    c[j_st_nofgm + 3 : j_st_nofgm + 6] = s24_encode(st_nofgm_lbl - (j_st_nofgm + 6))
    c += b"\x62\x09\x2c" + u30_encode(b.s("|-1|-1|-1|-1|0|-1|-1|-1|-1")) + b"\xa0\x63\x09"
    st_ret_lbl = len(c)
    c[j_st_ret + 1 : j_st_ret + 4] = s24_encode(st_ret_lbl - (j_st_ret + 4))
    c += b"\x62\x09\x70\x48"  # getlocal 9; convert_s; returnvalue

    # Reserve method 0 for sinit first!
    sinit_placeholder = b.add_method([], T_VOID, b"\x47")
    mid_tick = b.add_method([T_ANY], T_VOID, bytes(t), max_stack=10, local_cnt=11, init_sd=1, max_sd=4)
    empty_s = b.s("")
    mid_cmd = b.add_method(
        [T_ANY, T_ANY, T_ANY],
        T_STR,
        bytes(c),
        max_stack=10,
        local_cnt=11,
        init_sd=1,
        max_sd=4,
        optionals=[(empty_s, 0x01), (empty_s, 0x01)],  # 0x01 = CONSTANT_Utf8
    )

    # --- Method 0: sinit() : void ---
    # Initializes NitromeGame.bonus = [false, false, false, false, 1, 1, tickFn, tickerSprite],
    # NitromeGame.global = new Dictionary(true),
    # attaches ENTER_FRAME listener to persistent Sprite, and registers ExternalInterface.addCallback("deBridge", fn)!
    si = bytearray()
    si += b"\xd0\x30"  # getlocal0; pushscope
    # local1 = newfunction mid_tick
    si += b"\x40" + u30_encode(mid_tick) + b"\xd5"
    # local2 = new Sprite(); local2.addEventListener(Event.ENTER_FRAME, local1)
    SPRITE = b.qname("flash.display", "Sprite")
    si += b"\x5d" + u30_encode(SPRITE) + b"\x4a" + u30_encode(SPRITE) + b"\x00\xd6"
    si += b"\xd2\x60" + u30_encode(b.qname("flash.events", "Event")) + b"\x66" + u30_encode(prop("ENTER_FRAME"))
    si += b"\xd1\x4f" + u30_encode(prop("addEventListener")) + b"\x02"
    # NitromeGame.bonus = [false, false, false, false, 1, 1, local1, local2]
    si += b"\x60" + u30_encode(b.qname("", "NitromeGame"))
    si += b"\x27\x27\x27\x27\x24\x01\x24\x01\xd1\xd2\x56\x08"
    si += b"\x61" + u30_encode(prop("bonus"))
    # NitromeGame.global = new Dictionary(true)
    si += b"\x60" + u30_encode(b.qname("", "NitromeGame"))
    si += b"\x5d" + u30_encode(b.qname("flash.utils", "Dictionary"))
    si += b"\x26\x4a" + u30_encode(b.qname("flash.utils", "Dictionary")) + b"\x01"
    si += b"\x61" + u30_encode(prop("global"))
    # if (ExternalInterface.available) ExternalInterface.addCallback("deBridge", newfunction mid_cmd)
    EI = b.qname("flash.external", "ExternalInterface")
    si += b"\x60" + u30_encode(EI) + b"\x66" + u30_encode(prop("available"))
    j_no_ei = len(si)
    si += b"\x12\x00\x00\x00"
    si += b"\x60" + u30_encode(EI) + b"\x2c" + u30_encode(b.s("deBridge")) + b"\x40" + u30_encode(mid_cmd)
    si += b"\x4f" + u30_encode(prop("addCallback")) + b"\x02"
    no_ei_lbl = len(si)
    si[j_no_ei + 1 : j_no_ei + 4] = s24_encode(no_ei_lbl - (j_no_ei + 4))
    si += b"\x47"

    b.bodies[sinit_placeholder] = (sinit_placeholder, 12, 4, 1, 3, bytes(si))
    return b.serialize_doabc("de_bridge", flags=0)


def make_tag(code: int, payload: bytes) -> bytes:
    if len(payload) < 63:
        return struct.pack("<H", (code << 6) | len(payload)) + payload
    return struct.pack("<HI", (code << 6) | 63, len(payload)) + payload


def build_controllable_swf(input_path: Path, output_path: Path) -> str:
    inner = unpack_if_wrapper(input_path.read_bytes())
    body = zlib.decompress(inner[8:])
    nbits = body[0] >> 3
    header_len = (5 + nbits * 4 + 7) // 8 + 4

    out_tags = bytearray(body[:header_len])
    pos = header_len
    frame_num = 1
    injected_bridge = False
    patched_doabc = False

    bridge_payload = build_de_bridge_doabc()

    while pos < len(body):
        tag_start = pos
        hdr = struct.unpack_from("<H", body, pos)[0]
        pos += 2
        tcode, tlen = hdr >> 6, hdr & 0x3F
        if tlen == 0x3F:
            tlen = struct.unpack_from("<I", body, pos)[0]
            pos += 4
        tdata = body[pos : pos + tlen]
        pos += tlen

        if tcode == 69 and len(tdata) >= 4:  # FileAttributes: keep AS3(0x8) | useNetwork(0x1) so ExternalInterface.available == true!
            flags = struct.unpack_from("<I", tdata, 0)[0] | 0x09
            out_tags += make_tag(69, struct.pack("<I", flags) + tdata[4:])
            continue

        if tcode == 82 and not patched_doabc:  # Primary DoABC
            out_tags += make_tag(82, patch_primary_doabc(tdata))
            patched_doabc = True
            continue

        if tcode == 1:  # ShowFrame
            if frame_num == 1 and not injected_bridge:
                # Inject eager DoABC #2 right at Frame 1 (after Primary DoABC & SymbolClass)!
                out_tags += make_tag(82, bridge_payload)
                injected_bridge = True
            frame_num += 1

        out_tags += body[tag_start:pos]

    if not patched_doabc or not injected_bridge:
        raise RuntimeError("Failed to apply primary DoABC patch or inject DEBridge")

    uncomp_size = len(out_tags) + 8
    swf_bytes = b"CWS\x0a" + struct.pack("<I", uncomp_size) + zlib.compress(bytes(out_tags), 9)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    tmp = output_path.with_suffix(".swf.tmp")
    tmp.write_bytes(swf_bytes)
    tmp.replace(output_path)
    return hashlib.sha256(swf_bytes).hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--in", dest="inp", type=Path, required=True, help="Input Nitrome SWF")
    parser.add_argument("--out", dest="out", type=Path, required=True, help="Output controllable SWF")
    args = parser.parse_args()
    digest = build_controllable_swf(args.inp, args.out)
    print(f"Built controllable SWF -> {args.out} ({args.out.stat().st_size} bytes, sha256={digest})")


if __name__ == "__main__":
    main()
