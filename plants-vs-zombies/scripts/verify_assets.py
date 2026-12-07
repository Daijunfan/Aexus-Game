#!/usr/bin/env python3
"""Static asset, Reanim, particle, LawnStrings, and MO3/OGG audio verifier for PvZ-Portable.

Zero third-party dependencies (Python 3.9+ stdlib only).
Mirrors the exact asset resolution rules of PvZ-Portable (engine/src/):
  - PakInterface.cpp (main.pak XOR 0xF7, magic 0xBAC04AC0, version 0)
  - ResourceManager.cpp + Resources.cpp (29 groups, 691 images, 20 fonts, 168 sounds)
  - ImageLib.cpp (.png/.jpg/.gif/.tga + alpha mask _name / name_)
  - SDLSoundManager.cpp (.wav/.mp3/.ogg/.au)
  - Music.cpp (sounds/mainmusic.mo3 + sounds/ZombiesOnYourLawn.ogg)
  - Reanimator.cpp (144 Reanim files), PvzpParticle.cpp (106 XMLs), Trail.cpp (1 trail)
  - PvzpStringFile.cpp + make-compat-overrides.py (LawnStrings.txt & pvz-portable.xml)

Usage:
  python3 scripts/verify_assets.py [asset_dir]
  python3 scripts/verify_assets.py assets_orig --json Discussion/audit/assets_report.json
  python3 scripts/verify_assets.py "/Applications/Plants vs. Zombies.app/Contents/Resources" --strict
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import struct
import sys
import xml.etree.ElementTree as ET
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Set, Tuple

PAK_XOR_KEY = 0xF7
PAK_MAGIC = 0xBAC04AC0
PAK_FLAG_END = 0x80

IMAGE_EXTS = (".png", ".jpg", ".gif", ".tga")
SOUND_EXTS = (".wav", ".mp3", ".ogg", ".au")

# Complete Laura Shigihara OST mapping from engine/src/Lawn/System/Music.cpp
MUSIC_TUNES = [
    ("MUSIC_TUNE_DAY_GRASSWALK", "Grasswalk (Day)", "sounds/mainmusic.mo3", 0x00, None),
    ("MUSIC_TUNE_NIGHT_MOONGRAINS", "Moongrains (Night)", "sounds/mainmusic.mo3", 0x30, 0x5C),
    ("MUSIC_TUNE_POOL_WATERYGRAVES", "Watery Graves (Pool)", "sounds/mainmusic.mo3", 0x5E, None),
    ("MUSIC_TUNE_CHOOSE_YOUR_SEEDS", "Choose Your Seeds", "sounds/mainmusic.mo3", 0x7A, None),
    ("MUSIC_TUNE_FOG_RIGORMORMIST", "Rigor Mormist (Fog)", "sounds/mainmusic.mo3", 0x7D, None),
    ("MUSIC_TUNE_TITLE_CRAZY_DAVE_MAIN_THEME", "Crazy Dave (Intro Theme)", "sounds/mainmusic.mo3", 0x98, None),
    ("MUSIC_TUNE_FINAL_BOSS_BRAINIAC_MANIAC", "Brainiac Maniac (Dr. Zomboss)", "sounds/mainmusic.mo3", 0x9E, None),
    ("MUSIC_TUNE_MINIGAME_LOONBOON", "Loonboon (Mini-Games)", "sounds/mainmusic.mo3", 0xA6, None),
    ("MUSIC_TUNE_PUZZLE_CEREBRAWL", "Cerebrawl (Puzzle)", "sounds/mainmusic.mo3", 0xB1, None),
    ("MUSIC_TUNE_ROOF_GRAZETHEROOF", "Graze the Roof (Roof)", "sounds/mainmusic.mo3", 0xB8, None),
    ("MUSIC_TUNE_CONVEYER", "Ultimate Battle (Conveyor)", "sounds/mainmusic.mo3", 0xD4, None),
    ("MUSIC_TUNE_ZEN_GARDEN", "Zen Garden", "sounds/mainmusic.mo3", 0xDD, None),
    ("MUSIC_TUNE_CREDITS_ZOMBIES_ON_YOUR_LAWN", "Zombies on Your Lawn (Credits)", "sounds/ZombiesOnYourLawn.ogg", 0x00, None),
]

# 49 Plants (0..48) -> expected Reanim files (from engine/src/Lawn/Plant.cpp & Reanimator.cpp)
PLANT_REANIMS: List[Tuple[str, str]] = [
    ("PEASHOOTER", "reanim/PeaShooterSingle.reanim"),
    ("SUNFLOWER", "reanim/SunFlower.reanim"),
    ("CHERRY_BOMB", "reanim/CherryBomb.reanim"),
    ("WALL_NUT", "reanim/Wallnut.reanim"),
    ("POTATO_MINE", "reanim/PotatoMine.reanim"),
    ("SNOW_PEA", "reanim/SnowPea.reanim"),
    ("CHOMPER", "reanim/Chomper.reanim"),
    ("REPEATER", "reanim/PeaShooter.reanim"),
    ("PUFF_SHROOM", "reanim/Puffshroom.reanim"),
    ("SUN_SHROOM", "reanim/SunShroom.reanim"),
    ("FUME_SHROOM", "reanim/Fumeshroom.reanim"),
    ("GRAVE_BUSTER", "reanim/Gravebuster.reanim"),
    ("HYPNO_SHROOM", "reanim/Hypnoshroom.reanim"),
    ("SCAREDY_SHROOM", "reanim/ScaredyShroom.reanim"),
    ("ICE_SHROOM", "reanim/IceShroom.reanim"),
    ("DOOM_SHROOM", "reanim/DoomShroom.reanim"),
    ("LILY_PAD", "reanim/Lilypad.reanim"),
    ("SQUASH", "reanim/Squash.reanim"),
    ("THREEPEATER", "reanim/ThreePeater.reanim"),
    ("TANGLE_KELP", "reanim/Tanglekelp.reanim"),
    ("JALAPENO", "reanim/Jalapeno.reanim"),
    ("SPIKEWEED", "reanim/Caltrop.reanim"),
    ("TORCHWOOD", "reanim/Torchwood.reanim"),
    ("TALL_NUT", "reanim/Tallnut.reanim"),
    ("SEA_SHROOM", "reanim/SeaShroom.reanim"),
    ("PLANTERN", "reanim/Plantern.reanim"),
    ("CACTUS", "reanim/Cactus.reanim"),
    ("BLOVER", "reanim/Blover.reanim"),
    ("SPLIT_PEA", "reanim/SplitPea.reanim"),
    ("STARFRUIT", "reanim/Starfruit.reanim"),
    ("PUMPKIN", "reanim/Pumpkin.reanim"),
    ("MAGNET_SHROOM", "reanim/Magnetshroom.reanim"),
    ("CABBAGE_PULT", "reanim/Cabbagepult.reanim"),
    ("FLOWER_POT", "reanim/Pot.reanim"),
    ("KERNEL_PULT", "reanim/Cornpult.reanim"),
    ("COFFEE_BEAN", "reanim/Coffeebean.reanim"),
    ("GARLIC", "reanim/Garlic.reanim"),
    ("UMBRELLA_LEAF", "reanim/Umbrellaleaf.reanim"),
    ("MARIGOLD", "reanim/Marigold.reanim"),
    ("MELON_PULT", "reanim/Melonpult.reanim"),
    ("GATLING_PEA", "reanim/GatlingPea.reanim"),
    ("TWIN_SUNFLOWER", "reanim/TwinSunflower.reanim"),
    ("GLOOM_SHROOM", "reanim/GloomShroom.reanim"),
    ("CATTAIL", "reanim/Cattail.reanim"),
    ("WINTER_MELON", "reanim/WinterMelon.reanim"),
    ("GOLD_MAGNET", "reanim/GoldMagnet.reanim"),
    ("SPIKEROCK", "reanim/SpikeRock.reanim"),
    ("COB_CANNON", "reanim/CobCannon.reanim"),
    ("IMITATER", "reanim/Imitater.reanim"),
]

# 26 Zombies (0..25) -> expected Reanim files (from engine/src/Lawn/Zombie.cpp & Reanimator.cpp)
ZOMBIE_REANIMS: List[Tuple[str, str]] = [
    ("ZOMBIE", "reanim/Zombie.reanim"),
    ("FLAG_ZOMBIE", "reanim/Zombie.reanim"),
    ("CONEHEAD_ZOMBIE", "reanim/Zombie.reanim"),
    ("POLE_VAULTING_ZOMBIE", "reanim/Zombie_polevaulter.reanim"),
    ("BUCKETHEAD_ZOMBIE", "reanim/Zombie.reanim"),
    ("NEWSPAPER_ZOMBIE", "reanim/Zombie_paper.reanim"),
    ("SCREEN_DOOR_ZOMBIE", "reanim/Zombie.reanim"),
    ("FOOTBALL_ZOMBIE", "reanim/Zombie_football.reanim"),
    ("DANCING_ZOMBIE", "reanim/Zombie_disco.reanim"),
    ("BACKUP_DANCER", "reanim/Zombie_backup.reanim"),
    ("DUCKY_TUBE_ZOMBIE", "reanim/Zombie.reanim"),
    ("SNORKEL_ZOMBIE", "reanim/Zombie_snorkle.reanim"),
    ("ZOMBONI", "reanim/Zombie_zamboni.reanim"),
    ("ZOMBIE_BOBSLED_TEAM", "reanim/Zombie_bobsled.reanim"),
    ("DOLPHIN_RIDER_ZOMBIE", "reanim/Zombie_dolphinrider.reanim"),
    ("JACK_IN_THE_BOX_ZOMBIE", "reanim/Zombie_jackbox.reanim"),
    ("BALLOON_ZOMBIE", "reanim/Zombie_balloon.reanim"),
    ("DIGGER_ZOMBIE", "reanim/Zombie_digger.reanim"),
    ("POGO_ZOMBIE", "reanim/Zombie_pogo.reanim"),
    ("ZOMBIE_YETI", "reanim/Zombie_yeti.reanim"),
    ("BUNGEE_ZOMBIE", "reanim/Zombie_bungi.reanim"),
    ("LADDER_ZOMBIE", "reanim/Zombie_ladder.reanim"),
    ("CATAPULT_ZOMBIE", "reanim/Zombie_catapult.reanim"),
    ("GARGANTUAR", "reanim/Zombie_gargantuar.reanim"),
    ("IMP", "reanim/Zombie_imp.reanim"),
    ("BOSS", "reanim/Zombie_boss.reanim"),
]

# Critical LawnStrings.txt keys verified present in 1.2.0.1073 & 1.2.0.1096 GOTY
CRITICAL_STRING_KEYS = (
    "ZEN_GARDEN",
    "PEASHOOTER",
    "SUNFLOWER",
    "CHERRY_BOMB",
    "COB_CANNON",
    "IMITATER",
    "ZOMBIE",
    "GARGANTUAR",
    "BOSS",
    "CRAZY_DAVE_1700",
    "SURVIVAL_POOL_ENDLESS",
    "SCARY_POTTER_ENDLESS",
    "I_ZOMBIE_ENDLESS",
)


@dataclass
class PakEntry:
    original_name: str
    norm_path: str
    data_offset: int
    size: int
    filetime: int


@dataclass
class VerificationReport:
    asset_dir: str
    pak_present: bool = False
    pak_size: int = 0
    pak_sha256: str = ""
    pak_entry_count: int = 0
    loose_file_count: int = 0
    edition_guess: str = "UNKNOWN"
    needs_compat_override: bool = False
    compat_override_present: bool = False
    compat_override_valid: bool = False
    errors: List[str] = field(default_factory=list)
    warnings: List[str] = field(default_factory=list)
    stats: Dict[str, object] = field(default_factory=dict)

    def ok(self, strict: bool = False) -> bool:
        if self.errors:
            return False
        if strict and self.warnings:
            return False
        return True


def normalize_path(path: str) -> str:
    p = path.replace("\\", "/").strip()
    while p.startswith("./"):
        p = p[2:]
    while "//" in p:
        p = p.replace("//", "/")
    return p.lstrip("/").lower()


def xor_bytes(data: bytes) -> bytes:
    return bytes(b ^ PAK_XOR_KEY for b in data)


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


class AssetVFS:
    """Read-only virtual filesystem matching PakInterface + loose resource fallback."""

    def __init__(self, root_dir: Path) -> None:
        self.root_dir = root_dir
        self.pak_path = root_dir / "main.pak"
        self.pak_entries: Dict[str, PakEntry] = {}
        self.pak_data_start: int = 0
        self.loose_files: Dict[str, Path] = {}
        self._scan_loose()

    def _scan_loose(self) -> None:
        if not self.root_dir.is_dir():
            return
        for p in self.root_dir.rglob("*"):
            if p.is_file():
                rel = p.relative_to(self.root_dir).as_posix()
                self.loose_files[normalize_path(rel)] = p

    def mount_pak(self, report: VerificationReport) -> None:
        if not self.pak_path.is_file():
            report.pak_present = False
            report.warnings.append(
                f"main.pak not found at {self.pak_path}; falling back to loose unpacked files only."
            )
            return

        report.pak_present = True
        file_size = self.pak_path.stat().st_size
        report.pak_size = file_size
        report.pak_sha256 = sha256_file(self.pak_path)

        if file_size < 16:
            report.errors.append(f"main.pak is too small ({file_size} bytes).")
            return

        with self.pak_path.open("rb") as fh:
            header = xor_bytes(fh.read(8))
            magic, version = struct.unpack("<II", header)
            if magic != PAK_MAGIC:
                report.errors.append(
                    f"main.pak invalid magic: 0x{magic:08X} (expected 0x{PAK_MAGIC:08X})."
                )
                return
            if version != 0:
                report.errors.append(
                    f"main.pak unsupported version: {version} (expected 0)."
                )
                return

            entries: List[PakEntry] = []
            rel_offset = 0
            while True:
                flag_raw = fh.read(1)
                if len(flag_raw) != 1:
                    report.errors.append("main.pak truncated while reading directory flags.")
                    return
                flags = flag_raw[0] ^ PAK_XOR_KEY
                if flags & PAK_FLAG_END:
                    break

                name_len_raw = fh.read(1)
                if len(name_len_raw) != 1:
                    report.errors.append("main.pak truncated while reading entry name length.")
                    return
                name_len = name_len_raw[0] ^ PAK_XOR_KEY

                raw_meta = fh.read(name_len + 12)
                if len(raw_meta) != name_len + 12:
                    report.errors.append("main.pak truncated while reading entry metadata.")
                    return
                dec_meta = xor_bytes(raw_meta)
                try:
                    orig_name = dec_meta[:name_len].decode("utf-8")
                except UnicodeDecodeError:
                    orig_name = dec_meta[:name_len].decode("cp1252", errors="replace")
                size, filetime = struct.unpack("<IQ", dec_meta[name_len:])
                norm = normalize_path(orig_name)
                entries.append(
                    PakEntry(
                        original_name=orig_name,
                        norm_path=norm,
                        data_offset=rel_offset,
                        size=size,
                        filetime=filetime,
                    )
                )
                rel_offset += size

            self.pak_data_start = fh.tell()

        if self.pak_data_start + rel_offset > file_size:
            report.errors.append(
                f"main.pak payload overflows file size: header_end({self.pak_data_start}) "
                f"+ payload({rel_offset}) > file_size({file_size})."
            )
            return

        if self.pak_data_start + rel_offset < file_size:
            trailing = file_size - (self.pak_data_start + rel_offset)
            report.warnings.append(f"main.pak has {trailing} trailing bytes after payload.")

        for e in entries:
            self.pak_entries[e.norm_path] = e
        report.pak_entry_count = len(self.pak_entries)

    def exists(self, rel_path: str) -> bool:
        key = normalize_path(rel_path)
        return key in self.loose_files or key in self.pak_entries

    def size_of(self, rel_path: str) -> Optional[int]:
        key = normalize_path(rel_path)
        if key in self.loose_files:
            return self.loose_files[key].stat().st_size
        if key in self.pak_entries:
            return self.pak_entries[key].size
        return None

    def read_bytes(self, rel_path: str, max_bytes: Optional[int] = None) -> Optional[bytes]:
        key = normalize_path(rel_path)
        if key in self.loose_files:
            with self.loose_files[key].open("rb") as fh:
                return fh.read() if max_bytes is None else fh.read(max_bytes)
        if key in self.pak_entries:
            entry = self.pak_entries[key]
            read_len = entry.size if max_bytes is None else min(entry.size, max_bytes)
            with self.pak_path.open("rb") as fh:
                fh.seek(self.pak_data_start + entry.data_offset)
                return xor_bytes(fh.read(read_len))
        return None


def parse_engine_contracts(engine_src: Optional[Path]) -> Dict[str, List[str]]:
    """Extract canonical resource lists from engine/src/ when available."""
    contracts: Dict[str, List[str]] = {
        "reanims": [],
        "particles": [],
        "trails": [],
        "images": [],
        "fonts": [],
        "sounds": [],
        "groups": [],
    }
    if not engine_src or not engine_src.is_dir():
        return contracts

    reanim_cpp = engine_src / "PvzpLib" / "Reanimator.cpp"
    if reanim_cpp.is_file():
        text = reanim_cpp.read_text(encoding="utf-8", errors="replace")
        contracts["reanims"] = re.findall(r'\.mReanimFileName\s*=\s*"([^"]+)"', text)

    particle_cpp = engine_src / "PvzpLib" / "PvzpParticle.cpp"
    if particle_cpp.is_file():
        text = particle_cpp.read_text(encoding="utf-8", errors="replace")
        contracts["particles"] = re.findall(r'\.mParticleFileName\s*=\s*"([^"]+)"', text)

    trail_cpp = engine_src / "PvzpLib" / "Trail.cpp"
    if trail_cpp.is_file():
        text = trail_cpp.read_text(encoding="utf-8", errors="replace")
        contracts["trails"] = re.findall(r'"(particles/[^"]+\.trail)"', text)

    resources_cpp = engine_src / "Resources.cpp"
    if resources_cpp.is_file():
        text = resources_cpp.read_text(encoding="utf-8", errors="replace")
        contracts["images"] = re.findall(r'GetImageThrow\("([^"]+)"\)', text)
        contracts["fonts"] = re.findall(r'GetFontThrow\("([^"]+)"\)', text)
        contracts["sounds"] = re.findall(r'GetSoundThrow\("([^"]+)"\)', text)
        contracts["groups"] = re.findall(r'if \(!strcmp\(theName, "([^"]+)"\)\)', text)

    return contracts


def image_exists_in_vfs(vfs: AssetVFS, raw_path: str) -> bool:
    """Mirror ImageLib.cpp: exact path, or base + (.png/.jpg/.gif/.tga), or alpha mask _."""
    norm = normalize_path(raw_path)
    if vfs.exists(norm):
        return True

    # Strip known extension if present
    base = norm
    for ext in IMAGE_EXTS:
        if norm.endswith(ext):
            base = norm[: -len(ext)]
            break

    candidates: List[str] = []
    for ext in IMAGE_EXTS:
        candidates.append(base + ext)

    # Alpha-only images (_name or name_)
    slash = base.rfind("/")
    prefix_dir = base[: slash + 1] if slash != -1 else ""
    stem = base[slash + 1 :] if slash != -1 else base
    for alpha_base in (f"{prefix_dir}_{stem}", f"{base}_"):
        candidates.append(alpha_base)
        for ext in IMAGE_EXTS:
            candidates.append(alpha_base + ext)

    return any(vfs.exists(c) for c in candidates)


def sound_resolve_in_vfs(vfs: AssetVFS, raw_path: str) -> Optional[str]:
    """Mirror SDLSoundManager.cpp: try .wav, .mp3, .ogg, .au."""
    norm = normalize_path(raw_path)
    if vfs.exists(norm):
        return norm
    for ext in SOUND_EXTS:
        cand = norm + ext
        if vfs.exists(cand):
            return cand
    return None


def is_plausible_audio_header(header: bytes, path: str) -> bool:
    if len(header) < 4:
        return False
    if path.endswith(".ogg"):
        return header.startswith(b"OggS")
    if path.endswith(".wav"):
        return header.startswith(b"RIFF")
    if path.endswith(".au"):
        return header.startswith(b".snd")
    if path.endswith(".mp3"):
        return header.startswith(b"ID3") or (header[0] == 0xFF and (header[1] & 0xE0) == 0xE0)
    return True


def decode_lawn_strings(raw: bytes) -> Tuple[str, str]:
    if raw.startswith((b"\xff\xfe", b"\xfe\xff")):
        return raw.decode("utf-16"), "utf-16"
    try:
        return raw.decode("utf-8-sig"), "utf-8"
    except UnicodeDecodeError:
        return raw.decode("cp1252"), "cp1252"


def parse_lawn_strings(text: str) -> Dict[str, str]:
    strings: Dict[str, str] = {}
    matches = list(re.finditer(r"\[([^\]]+)\]", text))
    for i, m in enumerate(matches):
        end = matches[i + 1].start() if i + 1 < len(matches) else len(text)
        key = m.group(1).strip().upper()
        strings[key] = text[m.end() : end].strip().replace("\r", "")
    return strings


def parse_resources_xml(xml_bytes: bytes) -> Tuple[Set[str], Dict[str, Tuple[str, str]]]:
    """Return (group_names, {resource_id: (type_tag, resolved_path)}).

    Mirrors ResourceManager::ParseCommonResource:
      - If path starts with '!', keep verbatim (e.g. '!program', '!ref:FONT_...').
      - If id attribute is omitted, derive id = idprefix + filename_without_ext.
    """
    root = ET.fromstring(xml_bytes)
    groups: Set[str] = set()
    res_map: Dict[str, Tuple[str, str]] = {}

    for group_el in root.findall("Resources"):
        gname = group_el.attrib.get("id", "")
        if gname:
            groups.add(gname)
        cur_path = ""
        cur_prefix = ""
        for child in group_el:
            tag = child.tag
            if tag == "SetDefaults":
                if "path" in child.attrib:
                    cur_path = child.attrib["path"].replace("\\", "/").strip("/")
                if "idprefix" in child.attrib:
                    cur_prefix = child.attrib["idprefix"]
            elif tag in ("Image", "Sound", "Font"):
                rpath = child.attrib.get("path", "").replace("\\", "/").lstrip("/")
                if not rpath:
                    continue
                if rpath.startswith("!"):
                    full_path = rpath
                else:
                    full_path = f"{cur_path}/{rpath}" if cur_path else rpath
                rid = child.attrib.get("id", "")
                if not rid:
                    rid = Path(full_path).stem
                full_id = cur_prefix + rid
                res_map[full_id] = (tag, full_path)

    return groups, res_map


def resolve_definition_in_vfs(vfs: AssetVFS, rel_path: str) -> Optional[Tuple[str, bool]]:
    """Mirror Definition.cpp: check raw XML path or compiled/<path>.compiled.

    Returns (resolved_path, is_compiled) or None.
    """
    if vfs.exists(rel_path):
        return (rel_path, False)
    compiled_path = f"compiled/{rel_path}.compiled"
    if vfs.exists(compiled_path):
        return (compiled_path, True)
    return None


def verify_assets(
    asset_dir: Path,
    engine_src: Optional[Path] = None,
) -> VerificationReport:
    report = VerificationReport(asset_dir=str(asset_dir))
    if not asset_dir.is_dir():
        report.errors.append(f"Asset directory does not exist: {asset_dir}")
        return report

    vfs = AssetVFS(asset_dir)
    report.loose_file_count = len(vfs.loose_files)
    vfs.mount_pak(report)
    if report.errors:
        return report

    contracts = parse_engine_contracts(engine_src)

    # 1. Edition & GOTY marker check (supports both raw .reanim and compiled/*.reanim.compiled)
    has_disco = resolve_definition_in_vfs(vfs, "reanim/Zombie_disco.reanim") is not None
    has_backup = resolve_definition_in_vfs(vfs, "reanim/Zombie_backup.reanim") is not None
    has_zombatar = resolve_definition_in_vfs(vfs, "reanim/zombatar_zombie_head.reanim") is not None
    has_old_dancer = resolve_definition_in_vfs(vfs, "reanim/Zombie_dancer.reanim") is not None

    if not (has_disco and has_backup and has_zombatar):
        if has_old_dancer:
            report.errors.append(
                "Detected pre-GOTY 1.0 asset set (Zombie_dancer.reanim found, GOTY Zombie_disco/Zombie_backup/zombatar missing). "
                "PvZ-Portable requires Plants vs. Zombies GOTY Edition (1.2.0.1073 recommended)."
            )
        else:
            report.errors.append(
                "Missing GOTY markers (reanim/Zombie_disco.reanim, reanim/Zombie_backup.reanim, reanim/zombatar_zombie_head.reanim)."
            )

    # 2. properties/LawnStrings.txt & edition fingerprinting
    strings_raw = vfs.read_bytes("properties/LawnStrings.txt")
    if strings_raw is None:
        report.errors.append("Missing required file: properties/LawnStrings.txt")
        strings_dict: Dict[str, str] = {}
    else:
        text, enc = decode_lawn_strings(strings_raw)
        strings_dict = parse_lawn_strings(text)
        report.stats["lawn_strings_encoding"] = enc
        report.stats["lawn_strings_key_count"] = len(strings_dict)
        if len(strings_dict) < 800:
            report.warnings.append(
                f"properties/LawnStrings.txt has unexpectedly few keys ({len(strings_dict)} < 800)."
            )
        missing_keys = [k for k in CRITICAL_STRING_KEYS if k not in strings_dict]
        if missing_keys:
            report.errors.append(
                f"properties/LawnStrings.txt missing critical keys: {', '.join(missing_keys)}"
            )

        # Distinguish 1.2.0.1073 EN vs 1.2.0.1096 / non-EN
        has_header_split = any(k.endswith("_DESCRIPTION_HEADER") for k in strings_dict)
        has_restart_btn = "RESTART_LEVEL_BUTTON" in strings_dict
        dave_1700 = strings_dict.get("CRAZY_DAVE_1700", "")
        has_trailing_zero = "{SELL_PRICE}0" in dave_1700

        if has_header_split or has_restart_btn or not has_trailing_zero:
            report.edition_guess = "GOTY_1.2.0.1096_OR_LOCALIZED"
            report.needs_compat_override = True
        else:
            report.edition_guess = "GOTY_1.2.0.1073_EN"
            report.needs_compat_override = False

    # Check properties/pvz-portable.xml if present or needed
    compat_raw = vfs.read_bytes("properties/pvz-portable.xml")
    if compat_raw is not None:
        report.compat_override_present = True
        try:
            compat_root = ET.fromstring(compat_raw)
            override_ids = {el.attrib.get("id", "") for el in compat_root.findall("String")}
            report.stats["compat_override_keys"] = len(override_ids)
            needed_ids = {"RESTART_LEVEL", "NOT_ENCOUNTERED_YET", "CRAZY_DAVE_1700"}
            if needed_ids.issubset(override_ids):
                report.compat_override_valid = True
            else:
                report.warnings.append(
                    f"properties/pvz-portable.xml is missing expected override keys: "
                    f"{sorted(needed_ids - override_ids)}"
                )
        except ET.ParseError as exc:
            report.errors.append(f"properties/pvz-portable.xml is invalid XML: {exc}")
    elif report.needs_compat_override:
        report.warnings.append(
            "Detected non-1.2.0.1073-EN LawnStrings layout without properties/pvz-portable.xml. "
            "Run: python3 engine/scripts/make-compat-overrides.py <asset_dir>/main.pak"
        )

    # 3. properties/resources.xml & full 879-resource cross-check
    res_xml_raw = vfs.read_bytes("properties/resources.xml")
    if res_xml_raw is None:
        report.errors.append("Missing required file: properties/resources.xml")
    else:
        try:
            xml_groups, xml_res_map = parse_resources_xml(res_xml_raw)
        except ET.ParseError as exc:
            report.errors.append(f"properties/resources.xml XML parse error: {exc}")
            xml_groups, xml_res_map = set(), {}

        report.stats["resources_xml_groups"] = len(xml_groups)
        report.stats["resources_xml_entries"] = len(xml_res_map)

        # Check all 29 engine resource groups
        if contracts["groups"]:
            missing_groups = [g for g in contracts["groups"] if g not in xml_groups]
            if missing_groups:
                report.errors.append(
                    f"properties/resources.xml missing {len(missing_groups)} engine groups: {missing_groups[:10]}"
                )

        # Cross-check engine-required images, fonts, sounds
        missing_ids: List[str] = []
        missing_files: List[str] = []
        bad_audio_headers: List[str] = []

        for rid in contracts["images"]:
            if rid not in xml_res_map:
                missing_ids.append(rid)
            else:
                _, rpath = xml_res_map[rid]
                if not rpath.startswith("!") and not image_exists_in_vfs(vfs, rpath):
                    missing_files.append(f"{rid} -> {rpath}")

        for rid in contracts["fonts"]:
            if rid not in xml_res_map:
                missing_ids.append(rid)
            else:
                _, rpath = xml_res_map[rid]
                if rpath.startswith("!ref:"):
                    ref_id = rpath[5:]
                    if ref_id not in xml_res_map:
                        missing_files.append(f"{rid} -> {rpath} (ref not in resources.xml)")
                elif rpath.startswith("!"):
                    continue
                elif not (vfs.exists(rpath) or vfs.exists(rpath + ".txt")):
                    missing_files.append(f"{rid} -> {rpath}")

        sound_resolved_count = 0
        for rid in contracts["sounds"]:
            if rid not in xml_res_map:
                missing_ids.append(rid)
            else:
                _, rpath = xml_res_map[rid]
                resolved = sound_resolve_in_vfs(vfs, rpath)
                if resolved is None:
                    missing_files.append(f"{rid} -> {rpath}{SOUND_EXTS}")
                else:
                    sound_resolved_count += 1
                    hdr = vfs.read_bytes(resolved, max_bytes=16) or b""
                    if not is_plausible_audio_header(hdr, resolved):
                        bad_audio_headers.append(f"{rid} ({resolved})")

        report.stats["engine_images_expected"] = len(contracts["images"])
        report.stats["engine_fonts_expected"] = len(contracts["fonts"])
        report.stats["engine_sounds_expected"] = len(contracts["sounds"])
        report.stats["engine_sounds_verified"] = sound_resolved_count

        if missing_ids:
            report.errors.append(
                f"{len(missing_ids)} engine resource IDs missing from resources.xml (first 10: {missing_ids[:10]})"
            )
        if missing_files:
            report.errors.append(
                f"{len(missing_files)} resource files missing from VFS (first 10: {missing_files[:10]})"
            )
        if bad_audio_headers:
            report.warnings.append(
                f"{len(bad_audio_headers)} sound files have unexpected header magic (first 5: {bad_audio_headers[:5]})"
            )

    # 4. Reanim skeletal animations (all 144 + 49 plants + 26 zombies; raw or compiled/*.compiled)
    reanim_list = contracts["reanims"] or sorted(
        {p for _, p in PLANT_REANIMS} | {p for _, p in ZOMBIE_REANIMS}
    )
    missing_reanims: List[str] = []
    invalid_reanims: List[str] = []
    for rpath in reanim_list:
        resolved = resolve_definition_in_vfs(vfs, rpath)
        if resolved is None:
            missing_reanims.append(rpath)
        else:
            actual_path, is_compiled = resolved
            sz = vfs.size_of(actual_path) or 0
            if sz == 0:
                invalid_reanims.append(f"{actual_path} (empty)")
            elif is_compiled:
                head = vfs.read_bytes(actual_path, max_bytes=8) or b""
                if len(head) < 8 or struct.unpack("<I", head[:4])[0] != 0xDEADFED4:
                    invalid_reanims.append(f"{actual_path} (invalid compiled cookie)")
            else:
                head = vfs.read_bytes(actual_path, max_bytes=512) or b""
                if b"<fps>" not in head and b"<track>" not in head:
                    invalid_reanims.append(f"{actual_path} (missing <fps>/<track>)")

    missing_plant_reanims = [
        f"{name}:{path}" for name, path in PLANT_REANIMS if resolve_definition_in_vfs(vfs, path) is None
    ]
    missing_zombie_reanims = [
        f"{name}:{path}" for name, path in ZOMBIE_REANIMS if resolve_definition_in_vfs(vfs, path) is None
    ]

    report.stats["reanims_expected"] = len(reanim_list)
    report.stats["reanims_verified"] = len(reanim_list) - len(missing_reanims)
    report.stats["plants_49_reanims_ok"] = 49 - len(missing_plant_reanims)
    report.stats["zombies_26_reanims_ok"] = 26 - len(missing_zombie_reanims)

    if missing_reanims:
        report.errors.append(
            f"Missing {len(missing_reanims)}/{len(reanim_list)} .reanim files (first 10: {missing_reanims[:10]})"
        )
    if invalid_reanims:
        report.warnings.append(
            f"{len(invalid_reanims)} .reanim files failed header sanity check (first 5: {invalid_reanims[:5]})"
        )

    # 5. Particle XMLs (106) & Trail (1) (raw or compiled/*.compiled)
    particle_list = contracts["particles"]
    missing_particles: List[str] = []
    for p in particle_list:
        res_p = resolve_definition_in_vfs(vfs, p)
        if res_p is None or (vfs.size_of(res_p[0]) or 0) == 0:
            missing_particles.append(p)

    trail_list = contracts["trails"] or ["particles/IceTrail.trail"]
    missing_trails: List[str] = []
    for t in trail_list:
        res_t = resolve_definition_in_vfs(vfs, t)
        if res_t is None or (vfs.size_of(res_t[0]) or 0) == 0:
            missing_trails.append(t)

    report.stats["particles_expected"] = len(particle_list)
    report.stats["particles_verified"] = len(particle_list) - len(missing_particles)
    report.stats["trails_expected"] = len(trail_list)
    report.stats["trails_verified"] = len(trail_list) - len(missing_trails)

    if missing_particles:
        report.errors.append(
            f"Missing {len(missing_particles)}/{len(particle_list)} particle XMLs (first 10: {missing_particles[:10]})"
        )
    if missing_trails:
        report.errors.append(f"Missing trail files: {missing_trails}")

    # 6. Laura Shigihara OST (.mo3 + Credits .ogg)
    mo3_path = "sounds/mainmusic.mo3"
    mo3_bytes = vfs.read_bytes(mo3_path)
    if mo3_bytes is None:
        report.errors.append(f"Missing required OST module: {mo3_path}")
    else:
        report.stats["mainmusic_mo3_bytes"] = len(mo3_bytes)
        report.stats["mainmusic_mo3_sha256"] = hashlib.sha256(mo3_bytes).hexdigest()
        if not mo3_bytes.startswith(b"MO3"):
            report.errors.append(
                f"{mo3_path} does not start with MO3 magic (got {mo3_bytes[:4]!r})."
            )
        elif len(mo3_bytes) < 500_000:
            report.warnings.append(
                f"{mo3_path} is unusually small ({len(mo3_bytes)} bytes); expected ~3-6 MB full OST."
            )

    ogg_path = "sounds/ZombiesOnYourLawn.ogg"
    ogg_bytes = vfs.read_bytes(ogg_path)
    if ogg_bytes is None:
        report.errors.append(f"Missing required credits song: {ogg_path}")
    else:
        report.stats["credits_ogg_bytes"] = len(ogg_bytes)
        report.stats["credits_ogg_sha256"] = hashlib.sha256(ogg_bytes).hexdigest()
        if not ogg_bytes.startswith(b"OggS"):
            report.errors.append(
                f"{ogg_path} does not start with OggS magic (got {ogg_bytes[:4]!r})."
            )

    report.stats["music_tunes_mapped"] = len(MUSIC_TUNES)
    return report


def print_human_summary(report: VerificationReport, strict: bool) -> None:
    status = "PASS" if report.ok(strict=strict) else "FAIL"
    print(f"=== PvZ-Portable Asset Verification: {status} ===")
    print(f"Asset Dir       : {report.asset_dir}")
    print(f"Edition Detected: {report.edition_guess}")
    if report.pak_present:
        print(
            f"main.pak        : {report.pak_size:,} bytes | {report.pak_entry_count} entries | "
            f"sha256={report.pak_sha256[:16]}..."
        )
    else:
        print("main.pak        : NOT PRESENT (loose files mode)")
    print(f"Loose Files     : {report.loose_file_count}")
    print(
        f"Compat Override : needed={report.needs_compat_override}, "
        f"present={report.compat_override_present}, valid={report.compat_override_valid}"
    )

    s = report.stats
    if s:
        print("--- Coverage ---")
        if "engine_images_expected" in s:
            print(
                f"Resources.xml   : {s.get('resources_xml_groups', 0)} groups, "
                f"{s.get('resources_xml_entries', 0)} entries "
                f"(engine expects {s.get('engine_images_expected')} images, "
                f"{s.get('engine_fonts_expected')} fonts, "
                f"{s.get('engine_sounds_expected')} sounds; "
                f"{s.get('engine_sounds_verified')} sounds verified)"
            )
        print(
            f"Reanim          : {s.get('reanims_verified', 0)}/{s.get('reanims_expected', 0)} "
            f"(49 plants: {s.get('plants_49_reanims_ok', 0)}/49, "
            f"26 zombies: {s.get('zombies_26_reanims_ok', 0)}/26)"
        )
        print(
            f"Particles/Trail : {s.get('particles_verified', 0)}/{s.get('particles_expected', 0)} particles, "
            f"{s.get('trails_verified', 0)}/{s.get('trails_expected', 0)} trails"
        )
        print(
            f"OST Audio       : mainmusic.mo3={s.get('mainmusic_mo3_bytes', 0):,} B, "
            f"ZombiesOnYourLawn.ogg={s.get('credits_ogg_bytes', 0):,} B, "
            f"{s.get('music_tunes_mapped', 0)} tunes mapped"
        )
        print(
            f"LawnStrings.txt : {s.get('lawn_strings_key_count', 0)} keys "
            f"(encoding={s.get('lawn_strings_encoding', 'unknown')})"
        )

    if report.warnings:
        print(f"--- Warnings ({len(report.warnings)}) ---")
        for w in report.warnings:
            print(f"  [WARN] {w}")
    if report.errors:
        print(f"--- Errors ({len(report.errors)}) ---")
        for e in report.errors:
            print(f"  [ERR]  {e}")


def main(argv: Optional[Iterable[str]] = None) -> int:
    repo_root = Path(__file__).resolve().parent.parent
    default_asset_dir = repo_root / "assets_orig"
    default_engine_src = repo_root / "engine" / "src"

    parser = argparse.ArgumentParser(
        description="Verify 100% original PopCap PvZ GOTY assets (main.pak, properties/, Reanim, particles, MO3/OGG audio)."
    )
    parser.add_argument(
        "asset_dir",
        nargs="?",
        type=Path,
        default=default_asset_dir,
        help="Path to asset directory containing main.pak and properties/ (default: assets_orig)",
    )
    parser.add_argument(
        "--engine-src",
        type=Path,
        default=default_engine_src if default_engine_src.is_dir() else None,
        help="Path to PvZ-Portable engine/src for dynamic contract extraction",
    )
    parser.add_argument(
        "--json",
        type=Path,
        default=None,
        help="Optional path to write machine-readable JSON verification report",
    )
    parser.add_argument(
        "--strict",
        action="store_true",
        help="Treat warnings as failures (exit non-zero on any warning)",
    )
    args = parser.parse_args(list(argv) if argv is not None else None)

    report = verify_assets(args.asset_dir, engine_src=args.engine_src)
    print_human_summary(report, strict=args.strict)

    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        payload = {
            "status": "PASS" if report.ok(strict=args.strict) else "FAIL",
            "asset_dir": report.asset_dir,
            "pak_present": report.pak_present,
            "pak_size": report.pak_size,
            "pak_sha256": report.pak_sha256,
            "pak_entry_count": report.pak_entry_count,
            "loose_file_count": report.loose_file_count,
            "edition_guess": report.edition_guess,
            "needs_compat_override": report.needs_compat_override,
            "compat_override_present": report.compat_override_present,
            "compat_override_valid": report.compat_override_valid,
            "stats": report.stats,
            "warnings": report.warnings,
            "errors": report.errors,
        }
        args.json.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    return 0 if report.ok(strict=args.strict) else 1


if __name__ == "__main__":
    sys.exit(main())
