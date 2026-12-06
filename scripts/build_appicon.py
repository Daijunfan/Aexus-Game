#!/usr/bin/env python3
"""
Flagship macOS AppIcon Builder for Plants vs. Zombies (2009 / GOTY 1.2.0.1073).

100% Authentic PopCap Asset Pipeline:
  - Reads original PopCap `main.pak` (0xF7 XOR + 0xBAC04AC0 record table) or
    unpacked `assets_orig/` directory.
  - Parses `properties/resources.xml` and PopCap `.reanim` skeletal animation
    definitions (`reanim/SunFlower.reanim`, `reanim/Zombie.reanim`, etc.) with
    exact `Reanimation::MatrixFromTransform` affine math matching PvZ-Portable.
  - Composes genuine PopCap Sunflower + Classic Zombie over sunlit Daytime Lawn
    (`images/Background1.jpg`) inside an Apple HIG continuous-curvature macOS
    squircle (`1024x1024` master PNG + full `AppIcon.iconset` + `AppIcon.icns`).
  - Zero hand-drawn knockoff cartoons!

Usage:
  python3 scripts/build_appicon.py \
      --pak assets_orig/main.pak \
      --out assets/icon_1024.png \
      --size 1024 \
      --iconset-dir build/AppIcon.iconset \
      --icns build/AppIcon.icns
"""

from __future__ import annotations

import argparse
import io
import math
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple


def _ensure_pillow_runtime() -> None:
    """Re-exec with /usr/bin/python3 if current interpreter lacks Pillow (PIL)."""
    try:
        import PIL  # noqa: F401
        return
    except ImportError:
        pass

    apple_py = "/usr/bin/python3"
    if (
        os.path.exists(apple_py)
        and os.path.realpath(sys.executable) != os.path.realpath(apple_py)
        and os.environ.get("PVZ_ICON_REEXEC") != "1"
    ):
        os.environ["PVZ_ICON_REEXEC"] = "1"
        os.execv(apple_py, [apple_py, *sys.argv])

    raise RuntimeError(
        "Pillow (PIL) is required to run build_appicon.py. "
        "Run with /usr/bin/python3 or install Pillow (`pip install Pillow`)."
    )


_ensure_pillow_runtime()

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter  # noqa: E402


# ---------------------------------------------------------------------------
# PopCap main.pak Reader (exact parity with PakInterface.cpp)
# ---------------------------------------------------------------------------

PAK_XOR_KEY = 0xF7
PAK_MAGIC = 0xBAC04AC0
PAK_FLAG_END = 0x80
_XOR_TABLE = bytes(i ^ PAK_XOR_KEY for i in range(256))


@dataclass(frozen=True)
class PakEntry:
    path: str
    offset: int
    size: int
    filetime: int


class PakReader:
    """Read-only parser for PopCap `main.pak` archives."""

    def __init__(self, pak_path: Path) -> None:
        self.pak_path = pak_path
        raw = pak_path.read_bytes()
        self._data = raw.translate(_XOR_TABLE)
        self._entries: Dict[str, PakEntry] = {}
        self._parse_table()

    def _parse_table(self) -> None:
        data = self._data
        if len(data) < 9:
            raise ValueError(f"PAK file too small: {self.pak_path}")

        magic, version = struct.unpack_from("<II", data, 0)
        if magic != PAK_MAGIC:
            raise ValueError(
                f"Invalid PAK magic 0x{magic:08X} (expected 0x{PAK_MAGIC:08X}) in {self.pak_path}"
            )
        if version != 0:
            raise ValueError(f"Unsupported PAK version {version} in {self.pak_path}")

        cursor = 8
        pending: List[Tuple[str, int, int]] = []
        rel_offset = 0

        while cursor < len(data):
            flags = data[cursor]
            cursor += 1
            if flags & PAK_FLAG_END:
                break
            if cursor >= len(data):
                raise ValueError("Truncated PAK record header")
            name_len = data[cursor]
            cursor += 1
            if cursor + name_len + 12 > len(data):
                raise ValueError("Truncated PAK record body")
            raw_name = data[cursor : cursor + name_len].decode("latin-1")
            cursor += name_len
            src_size, filetime = struct.unpack_from("<IQ", data, cursor)
            cursor += 12

            norm_name = self.normalize_path(raw_name)
            pending.append((norm_name, src_size, filetime))

        data_start = cursor
        for norm_name, src_size, filetime in pending:
            entry = PakEntry(
                path=norm_name,
                offset=data_start + rel_offset,
                size=src_size,
                filetime=filetime,
            )
            self._entries[norm_name.lower()] = entry
            rel_offset += src_size

    @staticmethod
    def normalize_path(path_str: str) -> str:
        norm = path_str.replace("\\", "/").lstrip("./")
        while "//" in norm:
            norm = norm.replace("//", "/")
        return norm

    def has(self, rel_path: str) -> bool:
        return self.normalize_path(rel_path).lower() in self._entries

    def read_bytes(self, rel_path: str) -> Optional[bytes]:
        entry = self._entries.get(self.normalize_path(rel_path).lower())
        if entry is None:
            return None
        return self._data[entry.offset : entry.offset + entry.size]

    def list_paths(self) -> List[str]:
        return [e.path for e in self._entries.values()]


# ---------------------------------------------------------------------------
# PopCap AssetStore (main.pak + unpacked directory + resources.xml + alpha)
# ---------------------------------------------------------------------------

@dataclass
class ResourceImageMeta:
    res_id: str
    path: str
    alpha_path: Optional[str] = None
    cols: int = 1
    rows: int = 1


class AssetStore:
    """Unified PopCap asset loader supporting main.pak and unpacked folders."""

    IMAGE_EXTS = (".png", ".jpg", ".jpeg", ".gif", ".jp2")

    def __init__(self, pak_path: Optional[Path] = None, assets_dir: Optional[Path] = None) -> None:
        self.pak: Optional[PakReader] = PakReader(pak_path) if pak_path and pak_path.is_file() else None
        self.assets_dir: Optional[Path] = assets_dir if assets_dir and assets_dir.is_dir() else None
        self._fs_index: Dict[str, Path] = {}
        self._resources: Dict[str, ResourceImageMeta] = {}
        self._image_cache: Dict[str, Optional[Image.Image]] = {}

        if self.assets_dir is not None:
            self._build_fs_index(self.assets_dir)
        self._load_resources_xml()

    def _build_fs_index(self, root: Path) -> None:
        for p in root.rglob("*"):
            if p.is_file():
                rel = p.relative_to(root).as_posix()
                self._fs_index[rel.lower()] = p

    def read_bytes(self, rel_path: str) -> Optional[bytes]:
        norm = PakReader.normalize_path(rel_path).lower()
        if self.assets_dir is not None:
            fs_hit = self._fs_index.get(norm)
            if fs_hit is not None:
                return fs_hit.read_bytes()
        if self.pak is not None:
            return self.pak.read_bytes(norm)
        return None

    def exists(self, rel_path: str) -> bool:
        norm = PakReader.normalize_path(rel_path).lower()
        if norm in self._fs_index:
            return True
        if self.pak is not None and self.pak.has(norm):
            return True
        return False

    def _load_resources_xml(self) -> None:
        raw = self.read_bytes("properties/resources.xml")
        if raw is None:
            return
        try:
            text = raw.decode("utf-8", errors="replace")
            root = ET.fromstring(text)
        except ET.ParseError:
            return

        for group in root.findall("Resources"):
            default_path = ""
            id_prefix = ""
            for elem in group:
                tag = elem.tag
                if tag == "SetDefaults":
                    if "path" in elem.attrib:
                        default_path = elem.attrib["path"].replace("\\", "/").strip("/")
                        if default_path:
                            default_path += "/"
                    if "idprefix" in elem.attrib:
                        id_prefix = elem.attrib["idprefix"]
                elif tag == "Image":
                    raw_id = elem.attrib.get("id", "")
                    rel_path = elem.attrib.get("path", "").replace("\\", "/")
                    if not raw_id or not rel_path:
                        continue
                    full_id = (id_prefix + raw_id).upper()
                    full_path = default_path + rel_path
                    alpha_attr = elem.attrib.get("alphaimage")
                    alpha_path = (default_path + alpha_attr.replace("\\", "/")) if alpha_attr else None
                    cols = int(elem.attrib.get("cols", "1") or "1")
                    rows = int(elem.attrib.get("rows", "1") or "1")
                    self._resources[full_id] = ResourceImageMeta(
                        res_id=full_id,
                        path=full_path,
                        alpha_path=alpha_path,
                        cols=max(1, cols),
                        rows=max(1, rows),
                    )

    def _try_open_raw_image(self, base_path: str) -> Optional[Image.Image]:
        candidates = [base_path]
        stem = base_path
        lower = base_path.lower()
        has_ext = any(lower.endswith(ext) for ext in self.IMAGE_EXTS)
        if has_ext:
            stem = base_path[: base_path.rfind(".")]
        else:
            candidates = [base_path + ext for ext in self.IMAGE_EXTS]

        for cand in candidates:
            raw = self.read_bytes(cand)
            if raw is not None:
                try:
                    img = Image.open(io.BytesIO(raw))
                    img.load()
                    return img
                except Exception:
                    continue

        if has_ext:
            for ext in self.IMAGE_EXTS:
                cand = stem + ext
                if cand.lower() == lower:
                    continue
                raw = self.read_bytes(cand)
                if raw is not None:
                    try:
                        img = Image.open(io.BytesIO(raw))
                        img.load()
                        return img
                    except Exception:
                        continue
        return None

    def load_image_by_path(
        self,
        path_no_ext_or_full: str,
        explicit_alpha: Optional[str] = None,
        auto_find_alpha: bool = True,
    ) -> Optional[Image.Image]:
        cache_key = f"{path_no_ext_or_full.lower()}|{explicit_alpha or ''}|{int(auto_find_alpha)}"
        if cache_key in self._image_cache:
            cached = self._image_cache[cache_key]
            return cached.copy() if cached is not None else None

        img = self._try_open_raw_image(path_no_ext_or_full)
        alpha_img: Optional[Image.Image] = None

        if explicit_alpha:
            alpha_img = self._try_open_raw_image(explicit_alpha)

        if alpha_img is None and auto_find_alpha:
            norm = PakReader.normalize_path(path_no_ext_or_full)
            slash = norm.rfind("/")
            dir_part = norm[: slash + 1] if slash >= 0 else ""
            file_part = norm[slash + 1 :] if slash >= 0 else norm
            dot = file_part.rfind(".")
            stem = file_part[:dot] if dot >= 0 else file_part

            # Exact parity with ImageLib::GetImage alpha lookup order:
            # 1) <dir>/_<stem>  2) <dir>/<stem>_
            alpha_img = self._try_open_raw_image(f"{dir_part}_{stem}")
            if alpha_img is None:
                alpha_img = self._try_open_raw_image(f"{dir_part}{stem}_")

        result: Optional[Image.Image] = None
        if img is not None:
            rgba = img.convert("RGBA")
            if alpha_img is not None:
                mask = alpha_img.convert("L")
                if mask.size != rgba.size:
                    mask = mask.resize(rgba.size, Image.Resampling.BILINEAR)
                r, g, b, _ = rgba.split()
                rgba = Image.merge("RGBA", (r, g, b, mask))
            result = rgba
        elif alpha_img is not None:
            mask = alpha_img.convert("L")
            white = Image.new("L", mask.size, 255)
            result = Image.merge("RGBA", (white, white, white, mask))

        self._image_cache[cache_key] = result
        return result.copy() if result is not None else None

    def load_image_by_id(self, res_id: str) -> Optional[Image.Image]:
        key = res_id.strip().upper()
        meta = self._resources.get(key)
        if meta is not None:
            img = self.load_image_by_path(meta.path, explicit_alpha=meta.alpha_path, auto_find_alpha=True)
            if img is not None:
                if meta.cols > 1 or meta.rows > 1:
                    cw = img.width // meta.cols
                    ch = img.height // meta.rows
                    return img.crop((0, 0, cw, ch))
                return img

        # Fallback heuristic if resources.xml is absent or missing an entry
        if key.startswith("IMAGE_REANIM_"):
            tail = key[len("IMAGE_REANIM_") :]
            img = self.load_image_by_path(f"reanim/{tail}", auto_find_alpha=True)
            if img is not None:
                return img
        if key.startswith("IMAGE_"):
            tail = key[len("IMAGE_") :]
            for folder in ("images/", "reanim/"):
                img = self.load_image_by_path(f"{folder}{tail}", auto_find_alpha=True)
                if img is not None:
                    return img
        return None


# ---------------------------------------------------------------------------
# PopCap Reanim XML Parser & Supersampled Skeletal Assembler
# (exact transform parity with engine/src/PvzpLib/Reanimator.cpp)
# ---------------------------------------------------------------------------

@dataclass
class ReanimTransform:
    x: float = 0.0
    y: float = 0.0
    kx: float = 0.0
    ky: float = 0.0
    sx: float = 1.0
    sy: float = 1.0
    f: float = 0.0
    a: float = 1.0
    image_id: Optional[str] = None


@dataclass
class ReanimTrack:
    name: str
    transforms: List[ReanimTransform] = field(default_factory=list)


@dataclass
class ReanimDef:
    fps: float
    tracks: List[ReanimTrack]


def parse_reanim_xml(raw_bytes: bytes) -> ReanimDef:
    """Parse PopCap `.reanim` XML fragment with frame-to-frame inheritance."""
    text = raw_bytes.decode("utf-8", errors="replace").strip()
    wrapped = f"<reanim_root>{text}</reanim_root>"
    root = ET.fromstring(wrapped)

    fps = 12.0
    fps_elem = root.find("fps")
    if fps_elem is not None and fps_elem.text:
        try:
            fps = float(fps_elem.text.strip())
        except ValueError:
            fps = 12.0

    tracks: List[ReanimTrack] = []
    for track_elem in root.findall("track"):
        name_elem = track_elem.find("name")
        name = (name_elem.text or "").strip() if name_elem is not None else ""

        prev = ReanimTransform()
        transforms: List[ReanimTransform] = []

        for t_elem in track_elem.findall("t"):
            cur = ReanimTransform(
                x=prev.x,
                y=prev.y,
                kx=prev.kx,
                ky=prev.ky,
                sx=prev.sx,
                sy=prev.sy,
                f=prev.f,
                a=prev.a,
                image_id=prev.image_id,
            )
            for child in t_elem:
                val_txt = (child.text or "").strip()
                if not val_txt:
                    continue
                tag = child.tag
                if tag == "x":
                    cur.x = float(val_txt)
                elif tag == "y":
                    cur.y = float(val_txt)
                elif tag == "kx":
                    cur.kx = float(val_txt)
                elif tag == "ky":
                    cur.ky = float(val_txt)
                elif tag == "sx":
                    cur.sx = float(val_txt)
                elif tag == "sy":
                    cur.sy = float(val_txt)
                elif tag == "f":
                    cur.f = float(val_txt)
                elif tag == "a":
                    cur.a = float(val_txt)
                elif tag == "i":
                    cur.image_id = val_txt

            transforms.append(cur)
            prev = cur

        tracks.append(ReanimTrack(name=name, transforms=transforms))

    return ReanimDef(fps=fps, tracks=tracks)


def _find_anim_frame(reanim: ReanimDef, track_names: Sequence[str], fraction: float = 0.25) -> int:
    """Find a representative frame index inside a named PopCap animation track."""
    lowered = {t.name.lower(): t for t in reanim.tracks}
    for candidate in track_names:
        tr = lowered.get(candidate.lower())
        if tr is None:
            continue
        active = [idx for idx, tf in enumerate(tr.transforms) if round(tf.f) >= 0]
        if active:
            pick = int(round((len(active) - 1) * max(0.0, min(1.0, fraction))))
            return active[pick]
    return 0


def render_reanim_frame(
    store: AssetStore,
    reanim: ReanimDef,
    frame_idx: int,
    hidden_prefixes: Sequence[str] = (),
    supersample: float = 4.0,
    canvas_logic_size: Tuple[int, int] = (320, 320),
    origin_offset: Tuple[float, float] = (110.0, 110.0),
) -> Optional[Image.Image]:
    """
    Assemble a single PopCap Reanim pose at `supersample` scale using exact
    `Reanimation::MatrixFromTransform` affine transforms, then tight-crop.
    """
    cw = int(round(canvas_logic_size[0] * supersample))
    ch = int(round(canvas_logic_size[1] * supersample))
    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    hidden_lower = tuple(p.lower() for p in hidden_prefixes)
    ox, oy = origin_offset
    drawn_any = False

    for track in reanim.tracks:
        tname_l = track.name.lower()
        if any(tname_l.startswith(pref) for pref in hidden_lower):
            continue
        if not track.transforms:
            continue

        idx = min(max(frame_idx, 0), len(track.transforms) - 1)
        tf = track.transforms[idx]
        if (
            not math.isfinite(tf.f)
            or not math.isfinite(tf.a)
            or not math.isfinite(tf.x)
            or not math.isfinite(tf.y)
            or not math.isfinite(tf.sx)
            or not math.isfinite(tf.sy)
            or not math.isfinite(tf.kx)
            or not math.isfinite(tf.ky)
        ):
            continue
        if round(tf.f) < 0 or tf.a <= 0.01 or not tf.image_id:
            continue

        sprite = store.load_image_by_id(tf.image_id)
        if sprite is None:
            continue

        # Exact math from engine/src/PvzpLib/Reanimator.cpp:597-611
        skew_x = -math.radians(tf.kx)
        skew_y = -math.radians(tf.ky)
        m00 = math.cos(skew_x) * tf.sx
        m10 = -math.sin(skew_x) * tf.sx
        m01 = math.sin(skew_y) * tf.sy
        m11 = math.cos(skew_y) * tf.sy
        m02 = tf.x
        m12 = tf.y

        # Forward mapping from sprite pixel (u, v) to supersampled canvas (X, Y):
        # X = supersample * (m00 * u + m01 * v + m02 + ox)
        # Y = supersample * (m10 * u + m11 * v + m12 + oy)
        a = supersample * m00
        b = supersample * m01
        c = supersample * (m02 + ox)
        d = supersample * m10
        e = supersample * m11
        f = supersample * (m12 + oy)

        det = a * e - b * d
        if abs(det) < 1e-8:
            continue

        # Analytic inverse for PIL Image.Transform.AFFINE: (u, v) = inv * (X, Y, 1)
        inv_a = e / det
        inv_b = -b / det
        inv_c = (b * f - e * c) / det
        inv_d = -d / det
        inv_e = a / det
        inv_f = (d * c - a * f) / det

        warped = sprite.transform(
            (cw, ch),
            Image.Transform.AFFINE,
            (inv_a, inv_b, inv_c, inv_d, inv_e, inv_f),
            resample=Image.Resampling.BICUBIC,
        )

        if tf.a < 0.999:
            r, g, b_ch, a_ch = warped.split()
            a_ch = a_ch.point(lambda v: int(round(v * max(0.0, min(1.0, tf.a)))))
            warped = Image.merge("RGBA", (r, g, b_ch, a_ch))

        canvas = Image.alpha_composite(canvas, warped)
        drawn_any = True

    if not drawn_any:
        return None

    bbox = canvas.getbbox()
    if bbox is None:
        return None
    pad = max(4, int(round(4 * supersample)))
    x0 = max(0, bbox[0] - pad)
    y0 = max(0, bbox[1] - pad)
    x1 = min(cw, bbox[2] + pad)
    y1 = min(ch, bbox[3] + pad)
    return canvas.crop((x0, y0, x1, y1))


# Exact hidden prefixes for classic ZOMBIE_NORMAL from Zombie::SetupReanimLayers
CLASSIC_ZOMBIE_HIDDEN_PREFIXES: Tuple[str, ...] = (
    "anim_cone",
    "anim_bucket",
    "anim_screendoor",
    "zombie_flaghand",
    "zombie_duckytube",
    "zombie_whitewater",
    "anim_tongue",
    "zombie_mustache",
    "zombie_outerarm_screendoor",
    "zombie_innerarm_screendoor",
    "zombie_innerarm_screendoor_hand",
    "hats_",
    "eyewear_",
    "tidbits_",
    "accessories_",
    "hair_",
    "facialhair_",
    "clothes_",
    "ground",
    "_ground",
)

SUNFLOWER_HIDDEN_PREFIXES: Tuple[str, ...] = (
    "anim_blink",
    "anim_glow",
    "ground",
    "_ground",
)


# ---------------------------------------------------------------------------
# macOS Apple HIG Squircle Mask & Flagship Compositor
# ---------------------------------------------------------------------------

def create_macos_squircle_mask(
    canvas_size: int = 1024,
    inset: int = 100,
    exponent: float = 5.0,
) -> Image.Image:
    """
    Generate an antialiased continuous-curvature macOS squircle mask
    (|x/a|^n + |y/b|^n <= 1, n = 5.0) at 2x oversampling.
    """
    ss = 2
    s = canvas_size * ss
    half = (canvas_size - 2 * inset) * 0.5 * ss
    cx = s * 0.5
    cy = s * 0.5

    # Build high-resolution polygon perimeter along the superellipse curve
    steps = 512
    pts: List[Tuple[float, float]] = []
    inv_exp = 2.0 / exponent
    for i in range(steps):
        theta = (2.0 * math.pi * i) / steps
        ct = math.cos(theta)
        st = math.sin(theta)
        x = cx + half * math.copysign(abs(ct) ** inv_exp, ct)
        y = cy + half * math.copysign(abs(st) ** inv_exp, st)
        pts.append((x, y))

    mask_hi = Image.new("L", (s, s), 0)
    draw = ImageDraw.Draw(mask_hi)
    draw.polygon(pts, fill=255)
    return mask_hi.resize((canvas_size, canvas_size), Image.Resampling.LANCZOS)


def _add_drop_shadow(
    sprite: Image.Image,
    offset: Tuple[int, int] = (10, 16),
    blur_radius: float = 18.0,
    opacity: float = 0.42,
    tint: Tuple[int, int, int] = (18, 28, 12),
) -> Tuple[Image.Image, Tuple[int, int]]:
    """Return a padded RGBA image containing `sprite` over a soft drop shadow."""
    pad = int(math.ceil(blur_radius * 2.5)) + max(abs(offset[0]), abs(offset[1])) + 4
    w = sprite.width + pad * 2
    h = sprite.height + pad * 2

    alpha = sprite.getchannel("A")
    shadow_alpha = alpha.point(lambda v: int(round(v * opacity)))
    shadow_layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    shadow_solid = Image.new("RGBA", sprite.size, (*tint, 255))
    shadow_solid.putalpha(shadow_alpha)
    shadow_layer.paste(shadow_solid, (pad + offset[0], pad + offset[1]))
    shadow_layer = shadow_layer.filter(ImageFilter.GaussianBlur(radius=blur_radius))

    fg = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fg.paste(sprite, (pad, pad))
    return Image.alpha_composite(shadow_layer, fg), (pad, pad)


def _alpha_composite_at(dst: Image.Image, src: Image.Image, pos: Tuple[int, int]) -> None:
    """Safely alpha-composite `src` onto `dst` at `pos`, clipping negative or OOB offsets."""
    x, y = pos
    dw, dh = dst.size
    sw, sh = src.size
    if x >= dw or y >= dh or x + sw <= 0 or y + sh <= 0:
        return
    src_x0 = max(0, -x)
    src_y0 = max(0, -y)
    dst_x0 = max(0, x)
    dst_y0 = max(0, y)
    copy_w = min(sw - src_x0, dw - dst_x0)
    copy_h = min(sh - src_y0, dh - dst_y0)
    if copy_w <= 0 or copy_h <= 0:
        return
    crop = src.crop((src_x0, src_y0, src_x0 + copy_w, src_y0 + copy_h))
    dst.alpha_composite(crop, (dst_x0, dst_y0))


def _scale_to_height(img: Image.Image, target_h: int) -> Image.Image:
    if img.height <= 0:
        return img
    scale = target_h / float(img.height)
    new_w = max(1, int(round(img.width * scale)))
    return img.resize((new_w, target_h), Image.Resampling.LANCZOS)


def _build_lawn_backdrop(store: AssetStore, size: int = 1024) -> Image.Image:
    """
    Build the sunlit PopCap Daytime Lawn backdrop strictly from original
    `images/Background1.jpg` (or `images/titlescreen.jpg`), never hand-drawn.
    """
    bg = (
        store.load_image_by_path("images/Background1", auto_find_alpha=False)
        or store.load_image_by_id("IMAGE_BACKGROUND1")
        or store.load_image_by_path("images/titlescreen", auto_find_alpha=False)
        or store.load_image_by_id("IMAGE_TITLESCREEN")
    )
    if bg is None:
        raise FileNotFoundError(
            "Could not load original PopCap Background1.jpg or titlescreen.jpg from assets."
        )

    # Crop the lush sunlit center-left lawn region of Background1 (1400x600)
    bw, bh = bg.size
    crop_h = bh
    crop_w = min(bw, int(round(bh * 1.05)))
    # Frame the iconic grass lanes + porch edge / daytime sky
    left = int(round(bw * 0.18))
    if left + crop_w > bw:
        left = max(0, (bw - crop_w) // 2)
    cropped = bg.crop((left, 0, left + crop_w, crop_h)).convert("RGBA")
    lawn = cropped.resize((size, size), Image.Resampling.LANCZOS)

    # Subtle sunlit warmth & clarity boost while preserving authentic PopCap palette
    lawn = ImageEnhance.Color(lawn).enhance(1.12)
    lawn = ImageEnhance.Contrast(lawn).enhance(1.06)

    # Gentle warm morning sunlight radial glow from upper-left
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    for step in range(28, 0, -1):
        frac = step / 28.0
        rad = int(size * 0.62 * frac)
        alpha = int(round(7.5 * (1.0 - frac * 0.72)))
        cx = int(size * 0.28)
        cy = int(size * 0.22)
        gdraw.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=(255, 240, 165, alpha))
    lawn = Image.alpha_composite(lawn, glow)

    # Subtle bottom-edge vignette so foreground characters pop cleanly in the Dock
    vig = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    vdraw = ImageDraw.Draw(vig)
    vig_start = int(size * 0.65)
    vig_span = max(1, size - vig_start)
    for y in range(vig_start, size):
        t = max(0.0, min(1.0, (y - vig_start) / float(vig_span)))
        a = int(round(72.0 * (t ** 1.7)))
        vdraw.line([(0, y), (size, y)], fill=(12, 34, 14, a))
    lawn = Image.alpha_composite(lawn, vig)

    # Optional genuine PopCap Sun sprite glow in upper-left sky
    sun_sprite = (
        store.load_image_by_path("reanim/Sun1", auto_find_alpha=True)
        or store.load_image_by_path("reanim/Sun2", auto_find_alpha=True)
        or store.load_image_by_id("IMAGE_REANIM_SUN1")
    )
    if sun_sprite is not None:
        sun_scaled = _scale_to_height(sun_sprite, int(size * 0.24))
        sun_soft = sun_scaled.filter(ImageFilter.GaussianBlur(radius=6))
        r, g, b, a = sun_soft.split()
        a = a.point(lambda v: int(round(v * 0.45)))
        sun_halo = Image.merge("RGBA", (r, g, b, a))
        sx = int(size * 0.13)
        sy = int(size * 0.11)
        _alpha_composite_at(lawn, sun_halo, (sx, sy))
        r2, g2, b2, a2 = sun_scaled.split()
        a2 = a2.point(lambda v: int(round(v * 0.72)))
        _alpha_composite_at(lawn, Image.merge("RGBA", (r2, g2, b2, a2)), (sx, sy))

    return lawn


def _assemble_hero_characters(
    store: AssetStore,
) -> Tuple[Optional[Image.Image], Optional[Image.Image]]:
    """Assemble genuine PopCap Sunflower and Classic Zombie via Reanim XML."""
    sunflower_img: Optional[Image.Image] = None
    zombie_img: Optional[Image.Image] = None

    sf_bytes = store.read_bytes("reanim/SunFlower.reanim")
    if sf_bytes is not None:
        sf_def = parse_reanim_xml(sf_bytes)
        sf_frame = _find_anim_frame(sf_def, ("anim_idle",), fraction=0.22)
        sunflower_img = render_reanim_frame(
            store,
            sf_def,
            sf_frame,
            hidden_prefixes=SUNFLOWER_HIDDEN_PREFIXES,
            supersample=5.0,
            canvas_logic_size=(220, 220),
            origin_offset=(70.0, 70.0),
        )

    zb_bytes = store.read_bytes("reanim/Zombie.reanim")
    if zb_bytes is not None:
        zb_def = parse_reanim_xml(zb_bytes)
        zb_frame = _find_anim_frame(zb_def, ("anim_walk", "anim_idle"), fraction=0.28)
        zombie_img = render_reanim_frame(
            store,
            zb_def,
            zb_frame,
            hidden_prefixes=CLASSIC_ZOMBIE_HIDDEN_PREFIXES,
            supersample=4.5,
            canvas_logic_size=(280, 280),
            origin_offset=(100.0, 90.0),
        )

    # Fallback to standalone PopCap head sprites if `.reanim` XML is absent
    if sunflower_img is None:
        sunflower_img = store.load_image_by_id("IMAGE_REANIM_SUNFLOWER_HEAD") or store.load_image_by_path(
            "reanim/SunFlower_head", auto_find_alpha=True
        )
    if zombie_img is None:
        zombie_img = store.load_image_by_id("IMAGE_REANIM_ZOMBIE_HEAD") or store.load_image_by_path(
            "reanim/Zombie_head", auto_find_alpha=True
        )

    return sunflower_img, zombie_img


def compose_flagship_appicon(
    store: AssetStore,
    variant: str = "classic",
    master_size: int = 1024,
) -> Image.Image:
    """
    Compose the 1024x1024 flagship macOS AppIcon from 100% genuine PopCap assets.
    """
    base = 1024
    inset = 100
    inner = base - 2 * inset  # 824px Apple HIG safe squircle interior

    lawn = _build_lawn_backdrop(store, size=base)
    sunflower_raw, zombie_raw = _assemble_hero_characters(store)

    if sunflower_raw is None and zombie_raw is None:
        raise FileNotFoundError(
            "No PopCap Sunflower or Zombie sprites could be loaded from assets."
        )

    scene = lawn.copy()

    # 1. Right-side Classic PopCap Zombie (background-right hero)
    if zombie_raw is not None and variant in ("classic", "vs"):
        zb = _scale_to_height(zombie_raw, int(round(inner * 0.86)))
        zb = ImageEnhance.Contrast(zb).enhance(1.05)
        zb_shadowed, (px, py) = _add_drop_shadow(
            zb, offset=(-10, 14), blur_radius=18.0, opacity=0.45
        )
        # Anchor zombie on the right half peering & reaching toward the Sunflower
        zx = int(round(inset + inner * 0.44)) - px
        zy = int(round(inset + inner * 0.14)) - py
        _alpha_composite_at(scene, zb_shadowed, (zx, zy))

    # 2. Left-front Classic PopCap Sunflower (primary focal hero)
    if sunflower_raw is not None:
        sf_ratio = 0.78 if variant == "sunflower" else 0.70
        sf = _scale_to_height(sunflower_raw, int(round(inner * sf_ratio)))
        sf = ImageEnhance.Color(sf).enhance(1.08)
        sf = ImageEnhance.Sharpness(sf).enhance(1.10)
        sf_shadowed, (px, py) = _add_drop_shadow(
            sf, offset=(12, 18), blur_radius=20.0, opacity=0.48
        )
        if variant == "sunflower":
            sx = (base - sf.width) // 2 - px
            sy = int(round(inset + inner * 0.14)) - py
        else:
            sx = int(round(inset + inner * 0.05)) - px
            sy = int(round(inset + inner * 0.23)) - py
        _alpha_composite_at(scene, sf_shadowed, (sx, sy))

    # 3. Apply Apple HIG continuous-curvature squircle mask + specular rim bevel
    squircle_mask = create_macos_squircle_mask(canvas_size=base, inset=inset, exponent=5.0)

    # Inner top highlight & subtle glass rim
    rim_outer = squircle_mask
    rim_inner = create_macos_squircle_mask(canvas_size=base, inset=inset + 4, exponent=5.0)
    rim_ring = ImageChops.subtract(rim_outer, rim_inner)

    rim_grad = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    rdraw = ImageDraw.Draw(rim_grad)
    rim_span = float(max(1, inner))
    for y in range(inset, base - inset):
        t = max(0.0, min(1.0, (y - inset) / rim_span))
        if t < 0.45:
            # Bright sunlit top edge highlight
            a = int(round(135.0 * (1.0 - t / 0.45)))
            rdraw.line([(0, y), (base, y)], fill=(255, 255, 245, a))
        else:
            # Subtle dark grounding bottom rim
            a = int(round(90.0 * ((t - 0.45) / 0.55)))
            rdraw.line([(0, y), (base, y)], fill=(14, 30, 12, a))
    rim_alpha = ImageChops.multiply(rim_grad.getchannel("A"), rim_ring)
    rim_grad.putalpha(rim_alpha)
    scene = Image.alpha_composite(scene, rim_grad)

    # Mask the composed scene into the squircle
    clipped = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    clipped.paste(scene, (0, 0), mask=squircle_mask)

    # 4. Authentic macOS Dock ambient + contact drop shadow behind squircle
    final = Image.new("RGBA", (base, base), (0, 0, 0, 0))

    ambient_alpha = squircle_mask.point(lambda v: int(round(v * 0.34)))
    ambient = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    ambient_fill = Image.new("RGBA", (base, base), (10, 18, 8, 255))
    ambient_fill.putalpha(ambient_alpha)
    ambient.paste(ambient_fill, (0, 22))
    ambient = ambient.filter(ImageFilter.GaussianBlur(radius=30))
    final = Image.alpha_composite(final, ambient)

    contact_alpha = squircle_mask.point(lambda v: int(round(v * 0.24)))
    contact = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    contact_fill = Image.new("RGBA", (base, base), (8, 14, 6, 255))
    contact_fill.putalpha(contact_alpha)
    contact.paste(contact_fill, (0, 8))
    contact = contact.filter(ImageFilter.GaussianBlur(radius=10))
    final = Image.alpha_composite(final, contact)

    final = Image.alpha_composite(final, clipped)

    if master_size != base:
        final = final.resize((master_size, master_size), Image.Resampling.LANCZOS)
    return final


def compose_from_fallback_png(fallback_path: Path, master_size: int = 1024) -> Image.Image:
    """
    Wrap an existing official icon PNG into a clean Apple HIG macOS squircle
    ONLY when PopCap `main.pak` / `assets_orig/` are unavailable.
    """
    base = 1024
    inset = 100
    inner = base - 2 * inset

    src = Image.open(fallback_path).convert("RGBA")
    scaled = src.resize((inner, inner), Image.Resampling.LANCZOS)

    scene = Image.new("RGBA", (base, base), (46, 128, 42, 255))
    scene.alpha_composite(scaled, (inset, inset))

    squircle_mask = create_macos_squircle_mask(canvas_size=base, inset=inset, exponent=5.0)
    clipped = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    clipped.paste(scene, (0, 0), mask=squircle_mask)

    final = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    shadow_alpha = squircle_mask.point(lambda v: int(round(v * 0.32)))
    shadow = Image.new("RGBA", (base, base), (0, 0, 0, 0))
    shadow_fill = Image.new("RGBA", (base, base), (0, 0, 0, 255))
    shadow_fill.putalpha(shadow_alpha)
    shadow.paste(shadow_fill, (0, 20))
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=28))
    final = Image.alpha_composite(final, shadow)
    final = Image.alpha_composite(final, clipped)

    if master_size != base:
        final = final.resize((master_size, master_size), Image.Resampling.LANCZOS)
    return final


# ---------------------------------------------------------------------------
# macOS AppIcon.iconset & AppIcon.icns Export
# ---------------------------------------------------------------------------

ICONSET_ENTRIES: Tuple[Tuple[str, int], ...] = (
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
)


def write_iconset(master_1024: Image.Image, iconset_dir: Path) -> None:
    """Write all 10 Apple HIG iconset PNGs with LANCZOS resampling."""
    if iconset_dir.suffix != ".iconset":
        raise ValueError(f"iconset_dir must end with '.iconset': {iconset_dir}")
    iconset_dir.mkdir(parents=True, exist_ok=True)
    for filename, px in ICONSET_ENTRIES:
        out_path = iconset_dir / filename
        if master_1024.size == (px, px):
            resized = master_1024
        else:
            resized = master_1024.resize((px, px), Image.Resampling.LANCZOS)
        resized.save(out_path, format="PNG", optimize=True)


def build_icns_from_iconset(iconset_dir: Path, icns_path: Path) -> None:
    """Invoke macOS `/usr/bin/iconutil -c icns` to compile AppIcon.icns."""
    iconutil = shutil.which("iconutil") or "/usr/bin/iconutil"
    if not os.path.exists(iconutil):
        raise FileNotFoundError("macOS iconutil not found at /usr/bin/iconutil")
    icns_path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [iconutil, "-c", "icns", str(iconset_dir), "-o", str(icns_path)],
        check=True,
    )


# ---------------------------------------------------------------------------
# Auto-Discovery & CLI Entrypoint
# ---------------------------------------------------------------------------

def _repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def _discover_sources(
    pak_arg: Optional[str],
    assets_dir_arg: Optional[str],
) -> Tuple[Optional[Path], Optional[Path]]:
    root = _repo_root()
    pak_path: Optional[Path] = Path(pak_arg).expanduser().resolve() if pak_arg else None
    assets_dir: Optional[Path] = Path(assets_dir_arg).expanduser().resolve() if assets_dir_arg else None

    if pak_path is None:
        candidates = [
            root / "assets_orig" / "main.pak",
            root / "engine" / "main.pak",
            root / "Resources" / "main.pak",
        ]
        if assets_dir is not None:
            candidates.insert(0, assets_dir / "main.pak")
        for cand in candidates:
            if cand.is_file():
                pak_path = cand
                break

    if assets_dir is None:
        dir_candidates = [
            pak_path.parent if pak_path is not None else None,
            root / "assets_orig",
        ]
        for cand in dir_candidates:
            if cand is not None and cand.is_dir():
                assets_dir = cand
                break

    return pak_path, assets_dir


def parse_args(argv: Optional[Sequence[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Build flagship macOS AppIcon for Plants vs. Zombies from original PopCap assets."
    )
    parser.add_argument(
        "--pak",
        default=None,
        help="Path to PopCap GOTY main.pak (auto-discovered from assets_orig/main.pak if omitted).",
    )
    parser.add_argument(
        "--assets-dir",
        default=None,
        help="Optional directory containing unpacked properties/, images/, reanim/.",
    )
    parser.add_argument(
        "--out",
        default=str(_repo_root() / "assets" / "icon_1024.png"),
        help="Output master PNG path (default: assets/icon_1024.png).",
    )
    parser.add_argument(
        "--size",
        type=int,
        default=1024,
        help="Output PNG size in pixels for --out (default: 1024).",
    )
    parser.add_argument(
        "--iconset-dir",
        default=None,
        help="Optional output directory ending in .iconset to write all 10 Apple HIG sizes.",
    )
    parser.add_argument(
        "--icns",
        default=None,
        help="Optional output path for compiled macOS AppIcon.icns.",
    )
    parser.add_argument(
        "--variant",
        choices=("classic", "sunflower", "vs"),
        default="classic",
        help="Composition preset: classic (Sunflower + Zombie on Lawn), sunflower, or vs.",
    )
    parser.add_argument(
        "--fallback-icon",
        default=str(_repo_root() / "engine" / "icon.png"),
        help="Fallback PNG icon ONLY if original PopCap assets are missing.",
    )
    return parser.parse_args(argv)


def main(argv: Optional[Sequence[str]] = None) -> int:
    args = parse_args(argv)
    if args.size < 16 or args.size > 4096:
        print(f"ERROR: --size must be between 16 and 4096 (got {args.size})", file=sys.stderr)
        return 2

    pak_path, assets_dir = _discover_sources(args.pak, args.assets_dir)
    master_1024: Optional[Image.Image] = None

    if pak_path is not None or assets_dir is not None:
        try:
            store = AssetStore(pak_path=pak_path, assets_dir=assets_dir)
            master_1024 = compose_flagship_appicon(store, variant=args.variant, master_size=1024)
            print(
                f"[build_appicon] Built flagship 1024px AppIcon from genuine PopCap assets "
                f"(pak={pak_path}, assets_dir={assets_dir}, variant={args.variant})"
            )
        except Exception as exc:
            print(f"[build_appicon] WARNING: Failed to assemble from PopCap assets ({exc})", file=sys.stderr)

    if master_1024 is None:
        fallback = Path(args.fallback_icon).expanduser().resolve()
        if not fallback.is_file():
            print(
                f"ERROR: PopCap assets unavailable and fallback icon not found: {fallback}",
                file=sys.stderr,
            )
            return 1
        print(
            f"[build_appicon] WARNING: Falling back to {fallback} (PopCap main.pak not found).",
            file=sys.stderr,
        )
        master_1024 = compose_from_fallback_png(fallback, master_size=1024)

    out_png = Path(args.out).expanduser().resolve()
    out_png.parent.mkdir(parents=True, exist_ok=True)
    out_img = (
        master_1024
        if args.size == 1024
        else master_1024.resize((args.size, args.size), Image.Resampling.LANCZOS)
    )
    out_img.save(out_png, format="PNG", optimize=True)
    print(f"[build_appicon] Wrote master PNG: {out_png} ({args.size}x{args.size})")

    if args.iconset_dir or args.icns:
        temp_dir_obj: Optional[tempfile.TemporaryDirectory[str]] = None
        try:
            if args.iconset_dir:
                iconset_path = Path(args.iconset_dir).expanduser().resolve()
            else:
                temp_dir_obj = tempfile.TemporaryDirectory(prefix="pvz_appicon_")
                iconset_path = Path(temp_dir_obj.name) / "AppIcon.iconset"

            write_iconset(master_1024, iconset_path)
            print(f"[build_appicon] Wrote 10-size iconset: {iconset_path}")

            if args.icns:
                icns_path = Path(args.icns).expanduser().resolve()
                build_icns_from_iconset(iconset_path, icns_path)
                print(f"[build_appicon] Compiled macOS icns: {icns_path}")
        finally:
            if temp_dir_obj is not None:
                temp_dir_obj.cleanup()

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
