#!/usr/bin/env python3
"""
Plants vs. Zombies (2009 / GOTY 1:1 macOS Native) — Full Automated Verification Harness.

Orchestrates headless CLI verification across:
  1. Silent --self-test health check
  2. Audio decoding verification (audio-check: Laura Shigihara .mo3 + .ogg SFX)
  3. Full mode entry & zero-crash verification (verify-modes: Adventure 5 scenes + 5-10 Zomboss,
     20 Mini-Games, 20 Puzzle levels [Vasebreaker 1-9+Endless, I, Zombie 1-9+Endless],
     11 Survival levels [Normal 5 + Hard 5 + Pool Endless], Zen Garden, Tree of Wisdom,
     Suburban Almanac, Crazy Dave's Twiddydinkies Shop)
  4. Automated combat/gameplay simulation (simulate)
  5. Performance benchmark (bench)
  6. 14-scene @2x (1600x1200) offscreen PNG snapshot export + pure-stdlib PNG pixel-sanity
     & duplicate-frame audit + 1024x1024 AppIcon render check
  7. macOS arm64 .app bundle, dylib relocation, old-game.json & Old Games Hub asset checks

Zero third-party Python dependencies (Python 3.9+ stdlib only).
100% background-silent: never opens GUI windows or plays audio.
"""

from __future__ import annotations

import argparse
import dataclasses
import datetime as dt
import hashlib
import json
import math
import os
import plistlib
import shutil
import signal
import struct
import subprocess
import sys
import time
import zlib
from pathlib import Path
from typing import Any, Dict, List, Optional, Sequence, Tuple


# ---------------------------------------------------------------------------
# Canonical Project & Mode Metadata (grounded in engine/src/ConstEnums.h)
# ---------------------------------------------------------------------------

SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent
DEFAULT_SNAPSHOTS_DIR = PROJECT_ROOT / "Discussion" / "snapshots"
DEFAULT_REPORT_MD = PROJECT_ROOT / "Discussion" / "audit" / "full_verification_report.md"
DEFAULT_REPORT_JSON = PROJECT_ROOT / "Discussion" / "audit" / "full_verification_report.json"
DEFAULT_APP_BUNDLE = Path("/Applications/Plants vs. Zombies.app")
DEFAULT_CLI_PATH = Path.home() / ".local" / "bin" / "plants-vs-zombies"

# Official 2009 / GOTY mode catalog (mirrors engine/src/Lawn/Widget/ChallengeScreen.cpp)
MODE_CATALOG: Dict[str, List[str]] = {
    "adventure_stages": [
        "adventure_day_1_1",
        "adventure_night_2_1",
        "adventure_pool_3_1",
        "adventure_fog_4_1",
        "adventure_roof_5_1",
        "adventure_boss_5_10",
    ],
    "minigames_20": [
        "GAMEMODE_CHALLENGE_WAR_AND_PEAS",
        "GAMEMODE_CHALLENGE_WALLNUT_BOWLING",
        "GAMEMODE_CHALLENGE_SLOT_MACHINE",
        "GAMEMODE_CHALLENGE_RAINING_SEEDS",
        "GAMEMODE_CHALLENGE_BEGHOULED",
        "GAMEMODE_CHALLENGE_INVISIGHOUL",
        "GAMEMODE_CHALLENGE_SEEING_STARS",
        "GAMEMODE_CHALLENGE_ZOMBIQUARIUM",
        "GAMEMODE_CHALLENGE_BEGHOULED_TWIST",
        "GAMEMODE_CHALLENGE_LITTLE_TROUBLE",
        "GAMEMODE_CHALLENGE_PORTAL_COMBAT",
        "GAMEMODE_CHALLENGE_COLUMN",
        "GAMEMODE_CHALLENGE_BOBSLED_BONANZA",
        "GAMEMODE_CHALLENGE_SPEED",
        "GAMEMODE_CHALLENGE_WHACK_A_ZOMBIE",
        "GAMEMODE_CHALLENGE_LAST_STAND",
        "GAMEMODE_CHALLENGE_WAR_AND_PEAS_2",
        "GAMEMODE_CHALLENGE_WALLNUT_BOWLING_2",
        "GAMEMODE_CHALLENGE_POGO_PARTY",
        "GAMEMODE_CHALLENGE_FINAL_BOSS",
    ],
    "puzzle_vasebreaker_10": [
        "GAMEMODE_SCARY_POTTER_1",
        "GAMEMODE_SCARY_POTTER_2",
        "GAMEMODE_SCARY_POTTER_3",
        "GAMEMODE_SCARY_POTTER_4",
        "GAMEMODE_SCARY_POTTER_5",
        "GAMEMODE_SCARY_POTTER_6",
        "GAMEMODE_SCARY_POTTER_7",
        "GAMEMODE_SCARY_POTTER_8",
        "GAMEMODE_SCARY_POTTER_9",
        "GAMEMODE_SCARY_POTTER_ENDLESS",
    ],
    "puzzle_izombie_10": [
        "GAMEMODE_PUZZLE_I_ZOMBIE_1",
        "GAMEMODE_PUZZLE_I_ZOMBIE_2",
        "GAMEMODE_PUZZLE_I_ZOMBIE_3",
        "GAMEMODE_PUZZLE_I_ZOMBIE_4",
        "GAMEMODE_PUZZLE_I_ZOMBIE_5",
        "GAMEMODE_PUZZLE_I_ZOMBIE_6",
        "GAMEMODE_PUZZLE_I_ZOMBIE_7",
        "GAMEMODE_PUZZLE_I_ZOMBIE_8",
        "GAMEMODE_PUZZLE_I_ZOMBIE_9",
        "GAMEMODE_PUZZLE_I_ZOMBIE_ENDLESS",
    ],
    "survival_11": [
        "GAMEMODE_SURVIVAL_NORMAL_STAGE_1",
        "GAMEMODE_SURVIVAL_NORMAL_STAGE_2",
        "GAMEMODE_SURVIVAL_NORMAL_STAGE_3",
        "GAMEMODE_SURVIVAL_NORMAL_STAGE_4",
        "GAMEMODE_SURVIVAL_NORMAL_STAGE_5",
        "GAMEMODE_SURVIVAL_HARD_STAGE_1",
        "GAMEMODE_SURVIVAL_HARD_STAGE_2",
        "GAMEMODE_SURVIVAL_HARD_STAGE_3",
        "GAMEMODE_SURVIVAL_HARD_STAGE_4",
        "GAMEMODE_SURVIVAL_HARD_STAGE_5",
        "GAMEMODE_SURVIVAL_ENDLESS_STAGE_3",
    ],
    "extras_4": [
        "GAMEMODE_CHALLENGE_ZEN_GARDEN",
        "GAMEMODE_TREE_OF_WISDOM",
        "DIALOG_ALMANAC",
        "DIALOG_STORE",
    ],
}


@dataclasses.dataclass(frozen=True)
class SnapshotSpec:
    """Definition of one offscreen @2x visual parity screenshot."""

    index: int
    key: str
    label: str
    filename: str
    scene_aliases: Tuple[str, ...]
    expected_width: int = 1600
    expected_height: int = 1200


SNAPSHOT_SPECS: Tuple[SnapshotSpec, ...] = (
    SnapshotSpec(1, "main_menu", "Classic Tombstone Main Menu", "01_main_menu.png", ("main_menu", "menu", "title", "selector")),
    SnapshotSpec(2, "adventure_day", "Adventure Day Lawn (1-1)", "02_adventure_day.png", ("day", "adventure_day", "adventure", "1-1")),
    SnapshotSpec(3, "adventure_night", "Adventure Night Lawn (2-1)", "03_adventure_night.png", ("night", "adventure_night", "2-1")),
    SnapshotSpec(4, "adventure_pool", "Adventure Pool Lawn (3-1)", "04_adventure_pool.png", ("pool", "adventure_pool", "3-1")),
    SnapshotSpec(5, "adventure_fog", "Adventure Fog Pool (4-1)", "05_adventure_fog.png", ("fog", "adventure_fog", "4-1")),
    SnapshotSpec(6, "adventure_roof", "Adventure Roof Sloped (5-1)", "06_adventure_roof.png", ("roof", "adventure_roof", "5-1")),
    SnapshotSpec(7, "adventure_boss", "Adventure 5-10 Dr. Zomboss", "07_adventure_boss_5_10.png", ("boss", "zomboss", "adventure_boss", "5-10")),
    SnapshotSpec(8, "minigames", "Mini-Games (20 Modes / Bowling)", "08_minigames.png", ("minigames", "minigame", "bowling", "wallnut_bowling")),
    SnapshotSpec(9, "vasebreaker", "Puzzle: Vasebreaker", "09_puzzle_vasebreaker.png", ("vasebreaker", "scary_potter", "puzzle_vasebreaker", "puzzle")),
    SnapshotSpec(10, "izombie", "Puzzle: I, Zombie", "10_puzzle_izombie.png", ("izombie", "i_zombie", "puzzle_izombie")),
    SnapshotSpec(11, "survival_endless", "Survival: Pool Endless", "11_survival_pool_endless.png", ("endless", "survival_endless", "pool_endless", "survival")),
    SnapshotSpec(12, "zengarden", "Zen Garden Greenhouse", "12_zen_garden.png", ("zengarden", "zen_garden", "zen")),
    SnapshotSpec(13, "almanac", "Suburban Almanac", "13_almanac.png", ("almanac", "almanac_plants")),
    SnapshotSpec(14, "shop", "Crazy Dave's Twiddydinkies Shop", "14_dave_shop.png", ("shop", "store", "dave_shop")),
)

# Mapping from verified @2x snapshots to Old Games Hub showcase assets (per T07_hub_metadata.md)
HUB_ASSET_EXPORT_MAP: Tuple[Tuple[str, str], ...] = (
    ("01_main_menu.png", "assets/cover.png"),
    ("11_survival_pool_endless.png", "assets/hero.png"),
    ("01_main_menu.png", "assets/shot1.png"),
    ("02_adventure_day.png", "assets/shot2.png"),
    ("07_adventure_boss_5_10.png", "assets/shot3.png"),
    ("12_zen_garden.png", "assets/shot4.png"),
)


# ---------------------------------------------------------------------------
# Pure-Stdlib PNG Decoder & Visual Sanity Checker
# ---------------------------------------------------------------------------

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


@dataclasses.dataclass
class PngAuditResult:
    ok: bool
    path: str
    size_bytes: int = 0
    width: int = 0
    height: int = 0
    bit_depth: int = 0
    color_type: int = 0
    sha256: str = ""
    luma_stddev: float = 0.0
    unique_quantized_colors: int = 0
    non_black_ratio: float = 0.0
    non_white_ratio: float = 0.0
    error: str = ""


def _paeth_predictor(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa = abs(p - a)
    pb = abs(p - b)
    pc = abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def _unfilter_scanline(
    filter_type: int,
    raw: memoryview,
    prev: Optional[bytearray],
    bpp: int,
) -> bytearray:
    n = len(raw)
    out = bytearray(n)
    if filter_type == 0:  # None
        out[:] = raw
    elif filter_type == 1:  # Sub
        for i in range(n):
            left = out[i - bpp] if i >= bpp else 0
            out[i] = (raw[i] + left) & 0xFF
    elif filter_type == 2:  # Up
        if prev is None:
            out[:] = raw
        else:
            for i in range(n):
                out[i] = (raw[i] + prev[i]) & 0xFF
    elif filter_type == 3:  # Average
        for i in range(n):
            left = out[i - bpp] if i >= bpp else 0
            up = prev[i] if prev is not None else 0
            out[i] = (raw[i] + ((left + up) >> 1)) & 0xFF
    elif filter_type == 4:  # Paeth
        for i in range(n):
            left = out[i - bpp] if i >= bpp else 0
            up = prev[i] if prev is not None else 0
            up_left = prev[i - bpp] if (prev is not None and i >= bpp) else 0
            out[i] = (raw[i] + _paeth_predictor(left, up, up_left)) & 0xFF
    else:
        raise ValueError(f"Unsupported PNG scanline filter type: {filter_type}")
    return out


def audit_png(
    path: Path,
    expected_width: Optional[int] = None,
    expected_height: Optional[int] = None,
    min_bytes: int = 8192,
) -> PngAuditResult:
    """Validate PNG header, dimensions, decompression, and non-blank visual content."""
    res = PngAuditResult(ok=False, path=str(path))
    if not path.is_file():
        res.error = "File does not exist"
        return res

    data = path.read_bytes()
    res.size_bytes = len(data)
    res.sha256 = hashlib.sha256(data).hexdigest()

    if res.size_bytes < min_bytes:
        res.error = f"PNG file too small ({res.size_bytes} bytes < {min_bytes} bytes)"
        return res
    if len(data) < 33 or data[:8] != PNG_SIGNATURE:
        res.error = "Invalid PNG magic signature"
        return res

    pos = 8
    idat_chunks: List[bytes] = []
    ihdr_found = False
    iend_found = False
    interlace = 0

    try:
        while pos + 8 <= len(data):
            chunk_len, chunk_type = struct.unpack(">I4s", data[pos : pos + 8])
            pos += 8
            if pos + chunk_len + 4 > len(data):
                res.error = f"Truncated PNG chunk {chunk_type!r}"
                return res
            chunk_data = data[pos : pos + chunk_len]
            pos += chunk_len + 4  # skip CRC

            if chunk_type == b"IHDR":
                if chunk_len != 13:
                    res.error = f"Invalid IHDR length {chunk_len}"
                    return res
                (
                    res.width,
                    res.height,
                    res.bit_depth,
                    res.color_type,
                    compression,
                    filter_method,
                    interlace,
                ) = struct.unpack(">IIBBBBB", chunk_data)
                if compression != 0 or filter_method != 0:
                    res.error = "Unsupported PNG compression/filter method"
                    return res
                ihdr_found = True
            elif chunk_type == b"IDAT":
                idat_chunks.append(chunk_data)
            elif chunk_type == b"IEND":
                iend_found = True
                break
    except Exception as exc:  # noqa: BLE001
        res.error = f"PNG chunk parse error: {exc}"
        return res

    if not ihdr_found or not iend_found or not idat_chunks:
        res.error = "Missing required IHDR/IDAT/IEND PNG chunks"
        return res

    if expected_width is not None and res.width != expected_width:
        res.error = f"Unexpected width {res.width} (expected {expected_width})"
        return res
    if expected_height is not None and res.height != expected_height:
        res.error = f"Unexpected height {res.height} (expected {expected_height})"
        return res

    # Decompress and sample pixels if standard 8-bit non-interlaced truecolor/grayscale
    channels_by_type = {0: 1, 2: 3, 4: 2, 6: 4}
    if interlace == 0 and res.bit_depth == 8 and res.color_type in channels_by_type:
        channels = channels_by_type[res.color_type]
        stride = res.width * channels
        try:
            raw_pixels = zlib.decompress(b"".join(idat_chunks))
        except zlib.error as exc:
            res.error = f"zlib decompression failed: {exc}"
            return res

        expected_raw_len = res.height * (1 + stride)
        if len(raw_pixels) < expected_raw_len:
            res.error = f"Decompressed pixel buffer too short ({len(raw_pixels)} < {expected_raw_len})"
            return res

        mv = memoryview(raw_pixels)
        prev_row: Optional[bytearray] = None
        row_step = max(1, res.height // 80)
        col_step = max(1, res.width // 80)

        luma_sum = 0.0
        luma_sq_sum = 0.0
        sample_count = 0
        non_black = 0
        non_white = 0
        quantized_palette = set()

        for y in range(res.height):
            row_start = y * (1 + stride)
            ftype = mv[row_start]
            scanline = _unfilter_scanline(
                ftype, mv[row_start + 1 : row_start + 1 + stride], prev_row, channels
            )
            prev_row = scanline

            if y % row_step != 0:
                continue

            for x in range(0, res.width, col_step):
                idx = x * channels
                if channels == 1 or channels == 2:
                    r = g = b = scanline[idx]
                else:
                    r = scanline[idx]
                    g = scanline[idx + 1]
                    b = scanline[idx + 2]
                luma = 0.299 * r + 0.587 * g + 0.114 * b
                luma_sum += luma
                luma_sq_sum += luma * luma
                sample_count += 1
                if r > 10 or g > 10 or b > 10:
                    non_black += 1
                if r < 245 or g < 245 or b < 245:
                    non_white += 1
                quantized_palette.add((r >> 4, g >> 4, b >> 4))

        if sample_count > 0:
            mean = luma_sum / sample_count
            variance = max(0.0, (luma_sq_sum / sample_count) - (mean * mean))
            res.luma_stddev = round(math.sqrt(variance), 2)
            res.unique_quantized_colors = len(quantized_palette)
            res.non_black_ratio = round(non_black / sample_count, 4)
            res.non_white_ratio = round(non_white / sample_count, 4)

            if res.non_black_ratio < 0.02:
                res.error = f"Image appears all-black (non_black_ratio={res.non_black_ratio})"
                return res
            if res.non_white_ratio < 0.02:
                res.error = f"Image appears all-white (non_white_ratio={res.non_white_ratio})"
                return res
            if res.luma_stddev < 2.0 and res.unique_quantized_colors < 4:
                res.error = (
                    f"Image appears flat/solid color (luma_stddev={res.luma_stddev}, "
                    f"unique_colors={res.unique_quantized_colors})"
                )
                return res

    res.ok = True
    return res


# ---------------------------------------------------------------------------
# Subprocess Execution (Strict Headless & Process-Group Timeout)
# ---------------------------------------------------------------------------

@dataclasses.dataclass
class CommandResult:
    argv: List[str]
    returncode: int
    duration_sec: float
    stdout: str
    stderr: str
    timed_out: bool = False


def build_headless_env() -> Dict[str, str]:
    """Return environment enforcing 100% silent headless background execution."""
    env = os.environ.copy()
    env["SDL_AUDIODRIVER"] = "dummy"
    env["SDL_HINT_MAC_BACKGROUND_APP"] = "1"
    env["PVZ_HEADLESS"] = "1"
    env["PVZ_MUTE"] = "1"
    env.setdefault("PVZ_PROJECT_ROOT", str(PROJECT_ROOT))
    env.setdefault("LC_ALL", "C.UTF-8")
    return env


def run_silent_command(
    argv: Sequence[str],
    timeout_sec: float,
    cwd: Optional[Path] = None,
    env: Optional[Dict[str, str]] = None,
    dry_run: bool = False,
) -> CommandResult:
    """Execute a subprocess silently with strict process-group timeout cleanup."""
    cmd_list = [str(a) for a in argv]
    if dry_run:
        return CommandResult(
            argv=cmd_list,
            returncode=0,
            duration_sec=0.0,
            stdout=f"[DRY-RUN] {' '.join(cmd_list)}",
            stderr="",
            timed_out=False,
        )

    t0 = time.monotonic()
    proc = subprocess.Popen(
        cmd_list,
        cwd=str(cwd) if cwd else None,
        env=env or build_headless_env(),
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        errors="replace",
        start_new_session=True,
    )
    try:
        stdout, stderr = proc.communicate(timeout=timeout_sec)
        return CommandResult(
            argv=cmd_list,
            returncode=proc.returncode,
            duration_sec=round(time.monotonic() - t0, 3),
            stdout=stdout,
            stderr=stderr,
            timed_out=False,
        )
    except subprocess.TimeoutExpired:
        try:
            os.killpg(proc.pid, signal.SIGTERM)
            time.sleep(0.5)
            os.killpg(proc.pid, signal.SIGKILL)
        except OSError:
            pass
        stdout, stderr = proc.communicate()
        return CommandResult(
            argv=cmd_list,
            returncode=-1,
            duration_sec=round(time.monotonic() - t0, 3),
            stdout=stdout or "",
            stderr=(stderr or "") + f"\n[TIMEOUT after {timeout_sec}s]",
            timed_out=True,
        )


# ---------------------------------------------------------------------------
# CLI & App Binary Discovery
# ---------------------------------------------------------------------------

@dataclasses.dataclass
class ResolvedTarget:
    cli_path: Optional[Path]
    app_bundle: Path
    app_executable: Optional[Path]
    invoke_style: str  # "wrapper" or "binary"


def find_app_executable(app_bundle: Path) -> Optional[Path]:
    """Locate the main executable inside Plants vs. Zombies.app."""
    plist_path = app_bundle / "Contents" / "Info.plist"
    if plist_path.is_file():
        try:
            with plist_path.open("rb") as f:
                info = plistlib.load(f)
            exe_name = info.get("CFBundleExecutable")
            if exe_name:
                candidate = app_bundle / "Contents" / "MacOS" / str(exe_name)
                if candidate.is_file() and os.access(candidate, os.X_OK):
                    return candidate
        except Exception:  # noqa: BLE001
            pass

    macos_dir = app_bundle / "Contents" / "MacOS"
    if macos_dir.is_dir():
        for name in ("PlantsVsZombies", "Plants vs. Zombies", "pvz-portable", "PvZ-Portable", "plants-vs-zombies"):
            candidate = macos_dir / name
            if candidate.is_file() and os.access(candidate, os.X_OK):
                return candidate
        for child in sorted(macos_dir.iterdir()):
            if child.is_file() and os.access(child, os.X_OK):
                return child
    return None


def resolve_target(
    cli_arg: Optional[str],
    app_bundle_arg: Optional[str],
    app_binary_arg: Optional[str],
    invoke_style_arg: str,
) -> ResolvedTarget:
    app_bundle = Path(app_bundle_arg).expanduser() if app_bundle_arg else DEFAULT_APP_BUNDLE
    app_exe = Path(app_binary_arg).expanduser() if app_binary_arg else find_app_executable(app_bundle)

    cli_path: Optional[Path] = None
    if cli_arg:
        cli_path = Path(cli_arg).expanduser()
    elif DEFAULT_CLI_PATH.is_file() and os.access(DEFAULT_CLI_PATH, os.X_OK):
        cli_path = DEFAULT_CLI_PATH
    elif (PROJECT_ROOT / "scripts" / "cli_wrapper.sh").is_file():
        cli_path = PROJECT_ROOT / "scripts" / "cli_wrapper.sh"

    if invoke_style_arg != "auto":
        style = invoke_style_arg
    elif cli_path is not None:
        style = "wrapper"
    else:
        style = "binary"

    return ResolvedTarget(
        cli_path=cli_path,
        app_bundle=app_bundle,
        app_executable=app_exe,
        invoke_style=style,
    )


def build_subcommand(target: ResolvedTarget, action: str, *args: str) -> List[str]:
    """Build exact argv for either wrapper CLI or direct app executable."""
    if target.invoke_style == "wrapper" and target.cli_path is not None:
        if target.cli_path.suffix == ".sh" and not os.access(target.cli_path, os.X_OK):
            base = ["/bin/zsh", str(target.cli_path)]
        else:
            base = [str(target.cli_path)]
        if action == "self-test":
            return base + ["--self-test"]
        if action == "snapshot":
            scene, out_path, scale = args
            return base + ["snapshot", "--scene", scene, "--out", out_path, "--scale", scale]
        if action == "render-icon":
            out_path, size = args
            return base + ["render-icon", "--out", out_path, "--size", size]
        if action == "snapshot-panel":
            out_dir, scale = args
            return base + ["snapshot-panel", "--tab", "all", "--out", out_dir, "--scale", scale]
        return base + [action, *args]

    exe = target.app_executable or target.cli_path
    if exe is None:
        raise RuntimeError("No executable CLI or App binary found")
    base = [str(exe)]
    if action == "self-test":
        return base + ["--self-test"]
    if action == "snapshot":
        scene, out_path, scale = args
        return base + ["--snapshot", scene, out_path, scale]
    if action == "render-icon":
        out_path, size = args
        return base + ["--render-icon", out_path, size]
    if action == "snapshot-panel":
        out_dir, scale = args
        return base + ["--snapshot-panel", "--tab", "all", "--out", out_dir, "--scale", scale]
    return base + [f"--{action}", *args]


# ---------------------------------------------------------------------------
# Verification Stages
# ---------------------------------------------------------------------------

@dataclasses.dataclass
class CheckItem:
    stage: str
    name: str
    status: str  # "PASS", "FAIL", "WARN", "SKIP"
    duration_sec: float = 0.0
    summary: str = ""
    details: Dict[str, Any] = dataclasses.field(default_factory=dict)


def run_stage_self_test(target: ResolvedTarget, timeout: float, dry_run: bool) -> CheckItem:
    # Prefer direct app executable --self-test per OLD_GAMES_SPEC.md, fallback to CLI wrapper
    if target.app_executable is not None:
        argv = [str(target.app_executable), "--self-test"]
    else:
        argv = build_subcommand(target, "self-test")
    res = run_silent_command(argv, timeout_sec=timeout, cwd=PROJECT_ROOT, dry_run=dry_run)
    ok = res.returncode == 0 and not res.timed_out
    return CheckItem(
        stage="self-test",
        name="Silent Headless --self-test",
        status="PASS" if ok else "FAIL",
        duration_sec=res.duration_sec,
        summary="Exit 0 (silent headless OK)" if ok else f"Exit {res.returncode} (timeout={res.timed_out})",
        details={
            "argv": res.argv,
            "returncode": res.returncode,
            "stdout_tail": res.stdout[-800:],
            "stderr_tail": res.stderr[-800:],
        },
    )


def run_stage_simple_cli(
    stage_key: str,
    title: str,
    action: str,
    target: ResolvedTarget,
    timeout: float,
    dry_run: bool,
) -> CheckItem:
    argv = build_subcommand(target, action)
    res = run_silent_command(argv, timeout_sec=timeout, cwd=PROJECT_ROOT, dry_run=dry_run)
    ok = res.returncode == 0 and not res.timed_out
    summary = "Passed" if ok else f"Failed (exit={res.returncode}, timeout={res.timed_out})"
    if ok and res.stdout.strip():
        last_line = res.stdout.strip().splitlines()[-1][:140]
        summary = f"Passed — {last_line}"
    return CheckItem(
        stage=stage_key,
        name=title,
        status="PASS" if ok else "FAIL",
        duration_sec=res.duration_sec,
        summary=summary,
        details={
            "argv": res.argv,
            "returncode": res.returncode,
            "stdout_tail": res.stdout[-1500:],
            "stderr_tail": res.stderr[-1000:],
        },
    )


def run_stage_snapshots(
    target: ResolvedTarget,
    snapshots_dir: Path,
    scale: int,
    timeout: float,
    dry_run: bool,
) -> List[CheckItem]:
    snapshots_dir.mkdir(parents=True, exist_ok=True)
    checks: List[CheckItem] = []
    seen_hashes: Dict[str, str] = {}

    for spec in SNAPSHOT_SPECS:
        out_path = snapshots_dir / spec.filename
        if out_path.exists() and not dry_run:
            out_path.unlink()

        exp_w = 800 * scale
        exp_h = 600 * scale
        matched_alias: Optional[str] = None
        last_cmd: Optional[CommandResult] = None
        total_dur = 0.0

        for alias in spec.scene_aliases:
            argv = build_subcommand(target, "snapshot", alias, str(out_path), str(scale))
            cmd = run_silent_command(argv, timeout_sec=timeout, cwd=PROJECT_ROOT, dry_run=dry_run)
            total_dur += cmd.duration_sec
            last_cmd = cmd
            if dry_run or (cmd.returncode == 0 and out_path.is_file() and out_path.stat().st_size > 0):
                matched_alias = alias
                break

        if dry_run:
            checks.append(
                CheckItem(
                    stage="snapshots",
                    name=f"[{spec.index:02d}] {spec.label}",
                    status="PASS",
                    duration_sec=round(total_dur, 3),
                    summary=f"[DRY-RUN] scene={matched_alias} -> {spec.filename}",
                    details={"scene": matched_alias, "out": str(out_path)},
                )
            )
            continue

        if matched_alias is None:
            checks.append(
                CheckItem(
                    stage="snapshots",
                    name=f"[{spec.index:02d}] {spec.label}",
                    status="FAIL",
                    duration_sec=round(total_dur, 3),
                    summary=f"All scene aliases failed: {', '.join(spec.scene_aliases)}",
                    details={
                        "aliases_tried": list(spec.scene_aliases),
                        "last_returncode": last_cmd.returncode if last_cmd else -1,
                        "last_stderr": (last_cmd.stderr[-600:] if last_cmd else ""),
                    },
                )
            )
            continue

        png_res = audit_png(out_path, expected_width=exp_w, expected_height=exp_h)
        if not png_res.ok:
            checks.append(
                CheckItem(
                    stage="snapshots",
                    name=f"[{spec.index:02d}] {spec.label}",
                    status="FAIL",
                    duration_sec=round(total_dur, 3),
                    summary=f"PNG audit failed: {png_res.error}",
                    details=dataclasses.asdict(png_res),
                )
            )
            continue

        duplicate_of = seen_hashes.get(png_res.sha256)
        if duplicate_of is not None:
            checks.append(
                CheckItem(
                    stage="snapshots",
                    name=f"[{spec.index:02d}] {spec.label}",
                    status="FAIL",
                    duration_sec=round(total_dur, 3),
                    summary=f"Duplicate frame SHA-256 identical to {duplicate_of} (scene switch failed?)",
                    details=dataclasses.asdict(png_res),
                )
            )
        else:
            seen_hashes[png_res.sha256] = spec.filename
            checks.append(
                CheckItem(
                    stage="snapshots",
                    name=f"[{spec.index:02d}] {spec.label}",
                    status="PASS",
                    duration_sec=round(total_dur, 3),
                    summary=(
                        f"scene={matched_alias} | {png_res.width}x{png_res.height} | "
                        f"{png_res.size_bytes // 1024} KB | std={png_res.luma_stddev} | "
                        f"colors={png_res.unique_quantized_colors}"
                    ),
                    details={"scene": matched_alias, **dataclasses.asdict(png_res)},
                )
            )

    # Render 1024px master AppIcon via CLI
    icon_out = snapshots_dir / "icon_1024.png"
    if icon_out.exists() and not dry_run:
        icon_out.unlink()
    icon_argv = build_subcommand(target, "render-icon", str(icon_out), "1024")
    icon_cmd = run_silent_command(icon_argv, timeout_sec=timeout, cwd=PROJECT_ROOT, dry_run=dry_run)
    if dry_run:
        checks.append(
            CheckItem(
                stage="snapshots",
                name="[ICON] render-icon 1024x1024",
                status="PASS",
                duration_sec=icon_cmd.duration_sec,
                summary="[DRY-RUN] render-icon -> icon_1024.png",
            )
        )
    elif icon_cmd.returncode != 0:
        checks.append(
            CheckItem(
                stage="snapshots",
                name="[ICON] render-icon 1024x1024",
                status="FAIL",
                duration_sec=icon_cmd.duration_sec,
                summary=f"render-icon exited {icon_cmd.returncode}",
                details={"argv": icon_cmd.argv, "stderr": icon_cmd.stderr[-600:]},
            )
        )
    else:
        icon_png = audit_png(icon_out, expected_width=1024, expected_height=1024)
        checks.append(
            CheckItem(
                stage="snapshots",
                name="[ICON] render-icon 1024x1024",
                status="PASS" if icon_png.ok else "FAIL",
                duration_sec=icon_cmd.duration_sec,
                summary=(
                    f"1024x1024 OK ({icon_png.size_bytes // 1024} KB)"
                    if icon_png.ok
                    else f"Icon PNG audit failed: {icon_png.error}"
                ),
                details=dataclasses.asdict(icon_png),
            )
        )

    return checks


def run_stage_bundle_and_hub(target: ResolvedTarget, dry_run: bool) -> List[CheckItem]:
    checks: List[CheckItem] = []
    app = target.app_bundle

    # 1. App bundle Info.plist & AppIcon.icns
    plist_path = app / "Contents" / "Info.plist"
    if not app.is_dir() or not plist_path.is_file():
        checks.append(
            CheckItem(
                stage="bundle",
                name="Installed .app Bundle & Info.plist",
                status="FAIL",
                summary=f"Missing bundle or Info.plist at {app}",
            )
        )
    else:
        try:
            with plist_path.open("rb") as f:
                plist = plistlib.load(f)
            bid = plist.get("CFBundleIdentifier", "")
            exe = plist.get("CFBundleExecutable", "")
            icon_file = plist.get("CFBundleIconFile", "AppIcon.icns")
            if not str(icon_file).endswith(".icns"):
                icon_file = f"{icon_file}.icns"
            icns_path = app / "Contents" / "Resources" / str(icon_file)
            ok = bool(bid) and bool(exe) and icns_path.is_file() and icns_path.stat().st_size > 4096
            checks.append(
                CheckItem(
                    stage="bundle",
                    name="Installed .app Bundle & Info.plist",
                    status="PASS" if ok else "FAIL",
                    summary=f"id={bid}, exe={exe}, icns={icns_path.stat().st_size if icns_path.is_file() else 0}B",
                    details={"bundle_id": bid, "executable": exe, "icns_path": str(icns_path)},
                )
            )
        except Exception as exc:  # noqa: BLE001
            checks.append(
                CheckItem(
                    stage="bundle",
                    name="Installed .app Bundle & Info.plist",
                    status="FAIL",
                    summary=f"Failed reading Info.plist: {exc}",
                )
            )

    # 2. Native arm64 Mach-O & dylib self-containment check
    if target.app_executable is not None and target.app_executable.is_file():
        file_res = run_silent_command(["file", str(target.app_executable)], timeout_sec=10, dry_run=dry_run)
        is_arm64 = dry_run or ("arm64" in file_res.stdout)
        checks.append(
            CheckItem(
                stage="bundle",
                name="Native Apple Silicon arm64 Binary",
                status="PASS" if is_arm64 else "FAIL",
                duration_sec=file_res.duration_sec,
                summary=file_res.stdout.strip()[:160],
            )
        )

        otool_res = run_silent_command(["otool", "-L", str(target.app_executable)], timeout_sec=10, dry_run=dry_run)
        leaked_libs = []
        if not dry_run:
            for line in otool_res.stdout.splitlines()[1:]:
                lib_path = line.strip().split(" ", 1)[0]
                if lib_path.startswith(("/opt/homebrew/", "/usr/local/", str(PROJECT_ROOT))):
                    leaked_libs.append(lib_path)
        checks.append(
            CheckItem(
                stage="bundle",
                name="Self-Contained Dylib Relocation (otool -L)",
                status="PASS" if not leaked_libs else "FAIL",
                duration_sec=otool_res.duration_sec,
                summary="All non-system dylibs relocated (@executable_path/@rpath)"
                if not leaked_libs
                else f"External dylib leaks: {', '.join(leaked_libs[:5])}",
                details={"leaked_libs": leaked_libs},
            )
        )
    else:
        checks.append(
            CheckItem(
                stage="bundle",
                name="Native Apple Silicon arm64 Binary",
                status="FAIL",
                summary=f"Executable not found inside {app}",
            )
        )

    # 3. old-game.json & Old Games Hub assets check
    manifest_path = PROJECT_ROOT / "old-game.json"
    if not manifest_path.is_file():
        checks.append(
            CheckItem(
                stage="hub",
                name="old-game.json Manifest & Hub Assets",
                status="FAIL",
                summary="old-game.json missing at project root",
            )
        )
    else:
        try:
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
            required_keys = ["id", "title", "appBundleName", "bundleIdentifier", "cliExecutableName"]
            missing_keys = [k for k in required_keys if not manifest.get(k)]
            asset_rel_paths: List[str] = []
            for k in ("coverImage", "heroImage"):
                if manifest.get(k):
                    asset_rel_paths.append(str(manifest[k]))
            for s in manifest.get("screenshots", []):
                asset_rel_paths.append(str(s))

            bad_assets: List[str] = []
            for rel in asset_rel_paths:
                ap = PROJECT_ROOT / rel
                if not ap.is_file():
                    bad_assets.append(f"{rel} (missing)")
                elif ap.suffix.lower() == ".png":
                    pa = audit_png(ap, min_bytes=4096)
                    if not pa.ok:
                        bad_assets.append(f"{rel} ({pa.error})")

            ok = not missing_keys and not bad_assets
            checks.append(
                CheckItem(
                    stage="hub",
                    name="old-game.json Manifest & Hub Assets",
                    status="PASS" if ok else "FAIL",
                    summary=(
                        f"Manifest valid + {len(asset_rel_paths)} Hub images verified"
                        if ok
                        else f"missing_keys={missing_keys}, bad_assets={bad_assets}"
                    ),
                    details={"missing_keys": missing_keys, "bad_assets": bad_assets, "assets": asset_rel_paths},
                )
            )
        except Exception as exc:  # noqa: BLE001
            checks.append(
                CheckItem(
                    stage="hub",
                    name="old-game.json Manifest & Hub Assets",
                    status="FAIL",
                    summary=f"Invalid JSON in old-game.json: {exc}",
                )
            )

    return checks


# ---------------------------------------------------------------------------
# Report Generation (Markdown + JSON)
# ---------------------------------------------------------------------------

def run_stage_panel_snapshots(
    target: ResolvedTarget,
    snapshots_dir: Path,
    scale: int,
    timeout: float,
    dry_run: bool,
) -> List[CheckItem]:
    panel_dir = snapshots_dir / "trainer_panel"
    panel_dir.mkdir(parents=True, exist_ok=True)
    argv = build_subcommand(target, "snapshot-panel", str(panel_dir), str(scale))
    cmd = run_silent_command(argv, timeout_sec=timeout, cwd=PROJECT_ROOT, dry_run=dry_run)
    tab_files = (
        ("panel_tab0_cheats.png", "Trainer Panel Tab 0 (Live Cheats)"),
        ("panel_tab1_adventure50.png", "Trainer Panel Tab 1 (Adventure 50)"),
        ("panel_tab2_minigames20.png", "Trainer Panel Tab 2 (Mini-Games 20)"),
        ("panel_tab3_puzzle20.png", "Trainer Panel Tab 3 (Puzzle 20)"),
        ("panel_tab4_survival_endless.png", "Trainer Panel Tab 4 (Survival & Extras)"),
    )
    exp_w = 780 * scale
    exp_h = 600 * scale
    checks: List[CheckItem] = []
    seen_hashes: Dict[str, str] = {}
    for fname, label in tab_files:
        fpath = panel_dir / fname
        if dry_run:
            checks.append(CheckItem(stage="panel-snapshots", name=label, status="PASS", summary=f"[DRY-RUN] {fname}"))
            continue
        if cmd.returncode != 0 or not fpath.is_file():
            checks.append(
                CheckItem(
                    stage="panel-snapshots",
                    name=label,
                    status="FAIL",
                    duration_sec=cmd.duration_sec,
                    summary=f"snapshot-panel failed (exit={cmd.returncode})",
                    details={"stderr": cmd.stderr[-600:]},
                )
            )
            continue
        png_res = audit_png(fpath, expected_width=exp_w, expected_height=exp_h)
        dup = seen_hashes.get(png_res.sha256)
        if not png_res.ok:
            checks.append(CheckItem(stage="panel-snapshots", name=label, status="FAIL", summary=png_res.error))
        elif dup is not None:
            checks.append(CheckItem(stage="panel-snapshots", name=label, status="FAIL", summary=f"Duplicate of {dup}"))
        else:
            seen_hashes[png_res.sha256] = fname
            checks.append(
                CheckItem(
                    stage="panel-snapshots",
                    name=label,
                    status="PASS",
                    duration_sec=round(cmd.duration_sec / 5.0, 3),
                    summary=f"{png_res.width}x{png_res.height} | {png_res.size_bytes // 1024} KB | colors={png_res.unique_quantized_colors}",
                )
            )
    return checks


VALID_STAGES: Tuple[str, ...] = (
    "self-test",
    "audio-check",
    "verify-cheats",
    "verify-modes",
    "simulate",
    "bench",
    "snapshots",
    "panel-snapshots",
    "bundle",
)


def render_markdown_report(
    checks: Sequence[CheckItem],
    target: ResolvedTarget,
    started_at: str,
    total_duration: float,
) -> str:
    passed = sum(1 for c in checks if c.status == "PASS")
    failed = sum(1 for c in checks if c.status == "FAIL")
    warned = sum(1 for c in checks if c.status == "WARN")
    overall = "PASS" if (len(checks) > 0 and failed == 0) else "FAIL"

    lines = [
        "# Plants vs. Zombies — Full Automated Verification Report",
        "",
        f"- **Overall Result**: **{overall}** (`{passed}` PASS / `{failed}` FAIL / `{warned}` WARN)",
        f"- **Timestamp**: `{started_at}`",
        f"- **Total Duration**: `{total_duration:.2f}s`",
        f"- **CLI Entry**: `{target.cli_path}` (`style={target.invoke_style}`)",
        f"- **App Bundle**: `{target.app_bundle}` (exe: `{target.app_executable}`)",
        f"- **Mode Coverage Matrix**: 6 Adventure anchor stages (50 levels) + 20 Mini-Games + 20 Puzzle (Vasebreaker 1-9/Endless + I, Zombie 1-9/Endless) + 11 Survival (Normal 5 + Hard 5 + Pool Endless) + 4 Extras (Zen Garden, Tree of Wisdom, Almanac, Dave's Shop) = **61 mode checkpoints**",
        "",
        "## Check Summary",
        "",
        "| Stage | Check | Status | Duration | Summary |",
        "|---|---|---|---:|---|",
    ]
    for c in checks:
        safe_summary = c.summary.replace("|", "\\|").replace("\n", " ")
        lines.append(f"| `{c.stage}` | {c.name} | **{c.status}** | {c.duration_sec:.2f}s | {safe_summary} |")

    failures = [c for c in checks if c.status == "FAIL"]
    if failures:
        lines.extend(["", "## Failure Details", ""])
        for c in failures:
            lines.append(f"### [{c.stage}] {c.name}")
            lines.append(f"- **Summary**: {c.summary}")
            if c.details:
                lines.append("```json")
                lines.append(json.dumps(c.details, ensure_ascii=False, indent=2)[:2000])
                lines.append("```")
            lines.append("")

    return "\n".join(lines) + "\n"


def parse_args(argv: Optional[Sequence[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Full headless automated verification suite for Plants vs. Zombies (2009 / GOTY macOS native)."
    )
    parser.add_argument("--cli", default=None, help="Path to plants-vs-zombies CLI wrapper")
    parser.add_argument("--app-bundle", default=str(DEFAULT_APP_BUNDLE), help="Path to Plants vs. Zombies.app")
    parser.add_argument("--app-binary", default=None, help="Direct path to native arm64 executable")
    parser.add_argument(
        "--invoke-style",
        choices=("auto", "wrapper", "binary"),
        default="auto",
        help="Subcommand style (wrapper: 'snapshot --scene ...'; binary: '--snapshot ...')",
    )
    parser.add_argument(
        "--stages",
        default="self-test,audio-check,verify-cheats,verify-modes,simulate,bench,snapshots,panel-snapshots,bundle",
        help="Comma-separated list of stages to run",
    )
    parser.add_argument("--snapshots-dir", default=str(DEFAULT_SNAPSHOTS_DIR), help="Directory for @2x PNG snapshots")
    parser.add_argument("--scale", type=int, default=2, help="Snapshot pixel scale factor (default: 2 => 1600x1200)")
    parser.add_argument("--timeout", type=float, default=60.0, help="Per-command timeout in seconds")
    parser.add_argument("--report-md", default=str(DEFAULT_REPORT_MD), help="Output Markdown report path")
    parser.add_argument("--report-json", default=str(DEFAULT_REPORT_JSON), help="Output JSON report path")
    parser.add_argument(
        "--export-hub-assets",
        action="store_true",
        help="Copy verified @2x snapshots to assets/cover.png, hero.png, shot1..4.png before Hub validation",
    )
    parser.add_argument("--dry-run", action="store_true", help="Print commands and emit report without running binaries")
    return parser.parse_args(argv)


def export_hub_assets_from_snapshots(snapshots_dir: Path, dry_run: bool) -> CheckItem:
    """Populate assets/cover.png, hero.png, and shot1..4.png from verified @2x snapshots."""
    copied: List[str] = []
    missing: List[str] = []
    for src_name, dst_rel in HUB_ASSET_EXPORT_MAP:
        src = snapshots_dir / src_name
        dst = PROJECT_ROOT / dst_rel
        if dry_run:
            copied.append(f"{src_name} -> {dst_rel}")
            continue
        if not src.is_file():
            missing.append(src_name)
            continue
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)
        copied.append(dst_rel)
    ok = not missing
    return CheckItem(
        stage="hub",
        name="Export Hub Showcase Images (cover/hero/shot1..4)",
        status="PASS" if ok else "FAIL",
        summary=f"Exported {len(copied)} Hub images" if ok else f"Missing source snapshots: {', '.join(missing)}",
        details={"copied": copied, "missing": missing},
    )


def main(argv: Optional[Sequence[str]] = None) -> int:
    args = parse_args(argv)
    stages = [s.strip() for s in args.stages.split(",") if s.strip()]
    unknown_stages = [s for s in stages if s not in VALID_STAGES]
    if not stages or unknown_stages:
        print(
            f"ERROR: Invalid --stages selection (stages={stages}, unknown={unknown_stages}). "
            f"Valid stages: {', '.join(VALID_STAGES)}",
            file=sys.stderr,
        )
        return 2
    target = resolve_target(args.cli, args.app_bundle, args.app_binary, args.invoke_style)

    if not args.dry_run and target.cli_path is None and target.app_executable is None:
        print(
            "ERROR: Could not locate plants-vs-zombies CLI or Plants vs. Zombies.app executable.\n"
            "Pass --cli <path> or --app-binary <path>, or install via scripts/package_app.sh.",
            file=sys.stderr,
        )
        return 2

    started_at = dt.datetime.now(dt.timezone.utc).astimezone().isoformat(timespec="seconds")
    t0 = time.monotonic()
    checks: List[CheckItem] = []

    if "self-test" in stages:
        checks.append(run_stage_self_test(target, args.timeout, args.dry_run))
    if "audio-check" in stages:
        checks.append(
            run_stage_simple_cli(
                "audio-check",
                "Audio Decode Check (.mo3 + .ogg SFX)",
                "audio-check",
                target,
                args.timeout,
                args.dry_run,
            )
        )
    if "verify-cheats" in stages:
        checks.append(
            run_stage_simple_cli(
                "verify-cheats",
                "Live Cheats, Garden Supplies & Arbitrary Stage Picker Assertions",
                "verify-cheats",
                target,
                max(args.timeout, 90.0),
                args.dry_run,
            )
        )
    if "verify-modes" in stages:
        checks.append(
            run_stage_simple_cli(
                "verify-modes",
                "All 107 Official Stages & Modes Zero-Crash Verification",
                "verify-modes",
                target,
                max(args.timeout, 120.0),
                args.dry_run,
            )
        )
    if "simulate" in stages:
        checks.append(
            run_stage_simple_cli(
                "simulate",
                "Automated Combat & Gameplay Simulation",
                "simulate",
                target,
                max(args.timeout, 90.0),
                args.dry_run,
            )
        )
    if "bench" in stages:
        checks.append(
            run_stage_simple_cli(
                "bench",
                "Offscreen Frame-Time & Performance Benchmark",
                "bench",
                target,
                args.timeout,
                args.dry_run,
            )
        )
    if "snapshots" in stages:
        checks.extend(
            run_stage_snapshots(
                target,
                Path(args.snapshots_dir).expanduser(),
                args.scale,
                args.timeout,
                args.dry_run,
            )
        )
    if "panel-snapshots" in stages:
        checks.extend(
            run_stage_panel_snapshots(
                target,
                Path(args.snapshots_dir).expanduser(),
                args.scale,
                args.timeout,
                args.dry_run,
            )
        )
    if args.export_hub_assets:
        checks.append(export_hub_assets_from_snapshots(Path(args.snapshots_dir).expanduser(), args.dry_run))
    if "bundle" in stages:
        checks.extend(run_stage_bundle_and_hub(target, args.dry_run))

    total_duration = round(time.monotonic() - t0, 3)

    report_md_path = Path(args.report_md).expanduser()
    report_json_path = Path(args.report_json).expanduser()
    report_md_path.parent.mkdir(parents=True, exist_ok=True)
    report_json_path.parent.mkdir(parents=True, exist_ok=True)

    md_text = render_markdown_report(checks, target, started_at, total_duration)
    report_md_path.write_text(md_text, encoding="utf-8")

    json_payload = {
        "started_at": started_at,
        "total_duration_sec": total_duration,
        "overall": "PASS" if (len(checks) > 0 and all(c.status != "FAIL" for c in checks)) else "FAIL",
        "target": {
            "cli_path": str(target.cli_path) if target.cli_path else None,
            "app_bundle": str(target.app_bundle),
            "app_executable": str(target.app_executable) if target.app_executable else None,
            "invoke_style": target.invoke_style,
        },
        "mode_catalog": MODE_CATALOG,
        "checks": [dataclasses.asdict(c) for c in checks],
    }
    report_json_path.write_text(json.dumps(json_payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    failed = [c for c in checks if c.status == "FAIL"]
    passed = [c for c in checks if c.status == "PASS"]
    print(f"[PvZ Verification] {len(passed)} PASS / {len(failed)} FAIL in {total_duration:.2f}s")
    print(f"[PvZ Verification] Markdown report: {report_md_path}")
    print(f"[PvZ Verification] JSON report:     {report_json_path}")
    return 0 if (len(checks) > 0 and not failed) else 1


if __name__ == "__main__":
    sys.exit(main())
