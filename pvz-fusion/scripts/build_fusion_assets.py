#!/usr/bin/env python3
"""
Read-only PopCap Asset & PvZ Fusion Composite Sprite/Audio Builder.
Strictly reads /Users/djf/develop/CS/Aexus-Game/plants-vs-zombies/assets_orig/main.pak
in pure read-only mode ('rb') without ever writing a single byte outside pvz-fusion/.

Generates:
  1. Authentic PopCap Lawn Backgrounds, HUD chrome, Projectiles, Catalysts
  2. Dual-pose (idle_a / idle_b) supersampled Reanim PNGs for 32 Base Plants & Catalysts
  3. Dual-pose high-detail PopCap-composite PNGs for 56 Multi-Tier & Ultimate Fusion Plants
  4. Dual-pose Reanim & Composite PNGs for 22 Classic & Fusion Zombies
  5. 1024x1024 Flagship Flaming Cherry-Pea Fusion macOS Squircle AppIcon
  6. Authentic PopCap SFX (.wav / .m4a via ffmpeg from in-memory OGG bytes)
"""

from __future__ import annotations

import io
import math
import os
import shutil
import struct
import subprocess
import sys
import xml.etree.ElementTree as ET
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

# Re-exec with /usr/bin/python3 if Pillow is missing in current python3
try:
    from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageOps
except ImportError:
    apple_py = "/usr/bin/python3"
    if os.path.exists(apple_py) and os.environ.get("PVZF_REEXEC") != "1":
        os.environ["PVZF_REEXEC"] = "1"
        os.environ["PYTHONDONTWRITEBYTECODE"] = "1"
        os.execv(apple_py, [apple_py, *sys.argv])
    raise

PAK_PATH = Path("/Users/djf/develop/CS/Aexus-Game/plants-vs-zombies/assets_orig/main.pak")
PROPS_XML = Path("/Users/djf/develop/CS/Aexus-Game/plants-vs-zombies/assets_orig/properties/resources.xml")

PROJECT_ROOT = Path(__file__).resolve().parent.parent
OUT_MEDIA = PROJECT_ROOT / "Sources" / "FusionAssets" / "Resources" / "FusionMedia"

PAK_XOR_KEY = 0xF7
PAK_MAGIC = 0xBAC04AC0
PAK_FLAG_END = 0x80
_XOR_TABLE = bytes(i ^ PAK_XOR_KEY for i in range(256))


@dataclass(frozen=True)
class PakEntry:
    path: str
    offset: int
    size: int


class ReadOnlyPakStore:
    IMAGE_EXTS = (".png", ".jpg", ".jpeg", ".gif")

    def __init__(self, pak_path: Path, props_xml: Path) -> None:
        with open(pak_path, "rb") as f:
            raw = f.read()
        self._data = raw.translate(_XOR_TABLE)
        self._entries: Dict[str, PakEntry] = {}
        self._resources: Dict[str, Tuple[str, Optional[str], int, int]] = {}
        self._img_cache: Dict[str, Optional[Image.Image]] = {}
        self._parse_pak()
        self._parse_resources(props_xml)

    def _parse_pak(self) -> None:
        magic, ver = struct.unpack_from("<II", self._data, 0)
        if magic != PAK_MAGIC or ver != 0:
            raise RuntimeError(f"Unexpected PAK header: {hex(magic)} v{ver}")
        cur = 8
        pending: List[Tuple[str, int]] = []
        while cur < len(self._data):
            flags = self._data[cur]
            cur += 1
            if flags & PAK_FLAG_END:
                break
            nlen = self._data[cur]
            cur += 1
            name = self._data[cur : cur + nlen].decode("latin-1").replace("\\", "/").lstrip("./")
            cur += nlen
            sz, _ = struct.unpack_from("<IQ", self._data, cur)
            cur += 12
            pending.append((name, sz))
        off = cur
        for name, sz in pending:
            self._entries[name.lower()] = PakEntry(name, off, sz)
            off += sz

    def _parse_resources(self, props_xml: Path) -> None:
        raw = self.read_bytes("properties/resources.xml")
        if raw is None and props_xml.is_file():
            with open(props_xml, "rb") as f:
                raw = f.read()
        if raw is None:
            return
        root = ET.fromstring(raw.decode("utf-8", errors="replace"))
        for grp in root.findall("Resources"):
            dpath = ""
            ipref = ""
            for el in grp:
                if el.tag == "SetDefaults":
                    if "path" in el.attrib:
                        dpath = el.attrib["path"].replace("\\", "/").strip("/")
                        if dpath:
                            dpath += "/"
                    if "idprefix" in el.attrib:
                        ipref = el.attrib["idprefix"]
                elif el.tag == "Image":
                    rid = el.attrib.get("id", "")
                    rpath = el.attrib.get("path", "").replace("\\", "/")
                    if not rid or not rpath:
                        continue
                    fid = (ipref + rid).upper()
                    fpath = dpath + rpath
                    apath_raw = el.attrib.get("alphaimage")
                    apath = (dpath + apath_raw.replace("\\", "/")) if apath_raw else None
                    cols = max(1, int(el.attrib.get("cols", "1") or "1"))
                    rows = max(1, int(el.attrib.get("rows", "1") or "1"))
                    self._resources[fid] = (fpath, apath, cols, rows)

    def read_bytes(self, rel_path: str) -> Optional[bytes]:
        k = rel_path.replace("\\", "/").lstrip("./").lower()
        ent = self._entries.get(k)
        if ent is None:
            return None
        return self._data[ent.offset : ent.offset + ent.size]

    def _open_raw(self, base: str) -> Optional[Image.Image]:
        low = base.lower()
        has_ext = any(low.endswith(ext) for ext in self.IMAGE_EXTS)
        cands = [base] if has_ext else [base + ext for ext in self.IMAGE_EXTS]
        if has_ext:
            stem = base[: base.rfind(".")]
            cands.extend(stem + ext for ext in self.IMAGE_EXTS if (stem + ext).lower() != low)
        for c in cands:
            b = self.read_bytes(c)
            if b is not None:
                try:
                    im = Image.open(io.BytesIO(b))
                    im.load()
                    return im
                except Exception:
                    continue
        return None

    def load_image(self, path_or_stem: str, explicit_alpha: Optional[str] = None, auto_alpha: bool = True) -> Optional[Image.Image]:
        ck = f"{path_or_stem.lower()}|{explicit_alpha or ''}|{int(auto_alpha)}"
        if ck in self._img_cache:
            v = self._img_cache[ck]
            return v.copy() if v is not None else None
        im = self._open_raw(path_or_stem)
        aim = self._open_raw(explicit_alpha) if explicit_alpha else None
        if aim is None and auto_alpha:
            norm = path_or_stem.replace("\\", "/")
            sl = norm.rfind("/")
            dpart = norm[: sl + 1] if sl >= 0 else ""
            fpart = norm[sl + 1 :] if sl >= 0 else norm
            dot = fpart.rfind(".")
            stem = fpart[:dot] if dot >= 0 else fpart
            aim = self._open_raw(f"{dpart}_{stem}") or self._open_raw(f"{dpart}{stem}_")
        out: Optional[Image.Image] = None
        if im is not None:
            rgba = im.convert("RGBA")
            if aim is not None:
                m = aim.convert("L")
                if m.size != rgba.size:
                    m = m.resize(rgba.size, Image.Resampling.BILINEAR)
                r, g, b, _ = rgba.split()
                rgba = Image.merge("RGBA", (r, g, b, m))
            out = rgba
        elif aim is not None:
            m = aim.convert("L")
            w = Image.new("L", m.size, 255)
            out = Image.merge("RGBA", (w, w, w, m))
        self._img_cache[ck] = out
        return out.copy() if out is not None else None

    def load_by_id(self, res_id: str) -> Optional[Image.Image]:
        k = res_id.strip().upper()
        meta = self._resources.get(k)
        if meta is not None:
            fpath, apath, cols, rows = meta
            im = self.load_image(fpath, explicit_alpha=apath, auto_alpha=True)
            if im is not None:
                if cols > 1 or rows > 1:
                    return im.crop((0, 0, im.width // cols, im.height // rows))
                return im
        if k.startswith("IMAGE_REANIM_"):
            tail = k[len("IMAGE_REANIM_") :]
            im = self.load_image(f"reanim/{tail}", auto_alpha=True)
            if im is not None:
                return im
        if k.startswith("IMAGE_"):
            tail = k[len("IMAGE_") :]
            for fld in ("images/", "reanim/"):
                im = self.load_image(f"{fld}{tail}", auto_alpha=True)
                if im is not None:
                    return im
        return None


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


def parse_reanim(raw: bytes) -> List[ReanimTrack]:
    txt = raw.decode("utf-8", errors="replace").strip()
    root = ET.fromstring(f"<root>{txt}</root>")
    tracks: List[ReanimTrack] = []
    for te in root.findall("track"):
        ne = te.find("name")
        name = (ne.text or "").strip() if ne is not None else ""
        prev = ReanimTransform()
        tfs: List[ReanimTransform] = []
        for t in te.findall("t"):
            cur = ReanimTransform(prev.x, prev.y, prev.kx, prev.ky, prev.sx, prev.sy, prev.f, prev.a, prev.image_id)
            for ch in t:
                v = (ch.text or "").strip()
                if not v:
                    continue
                if ch.tag == "x": cur.x = float(v)
                elif ch.tag == "y": cur.y = float(v)
                elif ch.tag == "kx": cur.kx = float(v)
                elif ch.tag == "ky": cur.ky = float(v)
                elif ch.tag == "sx": cur.sx = float(v)
                elif ch.tag == "sy": cur.sy = float(v)
                elif ch.tag == "f": cur.f = float(v)
                elif ch.tag == "a": cur.a = float(v)
                elif ch.tag == "i": cur.image_id = v
            tfs.append(cur)
            prev = cur
        tracks.append(ReanimTrack(name, tfs))
    return tracks


def pick_frame(tracks: List[ReanimTrack], anim_names: Sequence[str], frac: float) -> int:
    mp = {t.name.lower(): t for t in tracks}
    for cand in anim_names:
        tr = mp.get(cand.lower())
        if tr is None:
            continue
        act = [i for i, tf in enumerate(tr.transforms) if round(tf.f) >= 0]
        if act:
            idx = int(round((len(act) - 1) * max(0.0, min(1.0, frac))))
            return act[idx]
    # Fallback: pick midpoint of longest track
    mx = max((len(t.transforms) for t in tracks), default=1)
    return int(round((mx - 1) * frac))


def render_reanim(
    store: ReadOnlyPakStore,
    reanim_name: str,
    anim_candidates: Sequence[str] = ("anim_idle", "anim_full_idle", "anim_walk", "anim_glow"),
    frac: float = 0.25,
    hidden_prefixes: Sequence[str] = ("anim_blink", "ground", "_ground"),
    only_prefixes: Optional[Sequence[str]] = None,
    supersample: float = 2.6,
    canvas_logic: Tuple[int, int] = (320, 320),
    origin: Tuple[float, float] = (120.0, 120.0),
) -> Image.Image:
    raw = store.read_bytes(f"reanim/{reanim_name}.reanim")
    if raw is None:
        raise FileNotFoundError(f"Missing reanim/{reanim_name}.reanim")
    tracks = parse_reanim(raw)
    fidx = pick_frame(tracks, anim_candidates, frac)
    cw = int(round(canvas_logic[0] * supersample))
    ch = int(round(canvas_logic[1] * supersample))
    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    hid = tuple(p.lower() for p in hidden_prefixes)
    only = tuple(p.lower() for p in only_prefixes) if only_prefixes else None
    ox, oy = origin

    for tr in tracks:
        tl = tr.name.lower()
        if any(tl.startswith(p) for p in hid):
            continue
        if only is not None and not any(tl.startswith(p) for p in only):
            continue
        if not tr.transforms:
            continue
        tf = tr.transforms[min(max(fidx, 0), len(tr.transforms) - 1)]
        if round(tf.f) < 0 or tf.a <= 0.01 or not tf.image_id:
            continue
        sp = store.load_by_id(tf.image_id)
        if sp is None:
            continue
        skx = -math.radians(tf.kx)
        sky = -math.radians(tf.ky)
        m00 = math.cos(skx) * tf.sx
        m10 = -math.sin(skx) * tf.sx
        m01 = math.sin(sky) * tf.sy
        m11 = math.cos(sky) * tf.sy
        a = supersample * m00
        b = supersample * m01
        c = supersample * (tf.x + ox)
        d = supersample * m10
        e = supersample * m11
        f_val = supersample * (tf.y + oy)
        det = a * e - b * d
        if abs(det) < 1e-8:
            continue
        inv = (
            e / det,
            -b / det,
            (b * f_val - e * c) / det,
            -d / det,
            a / det,
            (d * c - a * f_val) / det,
        )
        warped = sp.transform((cw, ch), Image.Transform.AFFINE, inv, resample=Image.Resampling.BICUBIC)
        if tf.a < 0.999:
            r, g, b_ch, a_ch = warped.split()
            a_ch = a_ch.point(lambda v: int(round(v * max(0.0, min(1.0, tf.a)))))
            warped = Image.merge("RGBA", (r, g, b_ch, a_ch))
        canvas = Image.alpha_composite(canvas, warped)

    bbox = canvas.getbbox()
    if bbox is None:
        return Image.new("RGBA", (160, 160), (0, 0, 0, 0))
    pad = 8
    return canvas.crop((max(0, bbox[0] - pad), max(0, bbox[1] - pad), min(cw, bbox[2] + pad), min(ch, bbox[3] + pad)))


# ---------------------------------------------------------------------------
# Color Grading & Composite Alchemy Helpers for Fusion Sprites
# ---------------------------------------------------------------------------

def fit_box(im: Image.Image, target_size: int = 192, bottom_align: bool = True) -> Image.Image:
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    if im.width <= 0 or im.height <= 0:
        return Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    max_dim = int(target_size * 0.88)
    scale = min(max_dim / im.width, max_dim / im.height)
    nw = max(1, int(round(im.width * scale)))
    nh = max(1, int(round(im.height * scale)))
    rs = im.resize((nw, nh), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    x = (target_size - nw) // 2
    y = (target_size - nh - int(target_size * 0.05)) if bottom_align else (target_size - nh) // 2
    out.alpha_composite(rs, (max(0, x), max(0, y)))
    return out


def tint_sprite(
    im: Image.Image,
    rgb_mul: Tuple[float, float, float] = (1.0, 1.0, 1.0),
    rgb_add: Tuple[int, int, int] = (0, 0, 0),
    contrast: float = 1.05,
    saturation: float = 1.1,
) -> Image.Image:
    r, g, b, a = im.convert("RGBA").split()
    rgb = Image.merge("RGB", (r, g, b))
    if saturation != 1.0:
        rgb = ImageEnhance.Color(rgb).enhance(saturation)
    if contrast != 1.0:
        rgb = ImageEnhance.Contrast(rgb).enhance(contrast)
    r2, g2, b2 = rgb.split()
    r2 = r2.point(lambda v: max(0, min(255, int(round(v * rgb_mul[0] + rgb_add[0])))))
    g2 = g2.point(lambda v: max(0, min(255, int(round(v * rgb_mul[1] + rgb_add[1])))))
    b2 = b2.point(lambda v: max(0, min(255, int(round(v * rgb_mul[2] + rgb_add[2])))))
    return Image.merge("RGBA", (r2, g2, b2, a))


def add_outer_glow(
    im: Image.Image,
    color: Tuple[int, int, int],
    radius: float = 9.0,
    intensity: float = 0.85,
) -> Image.Image:
    w, h = im.size
    alpha = im.getchannel("A")
    glow_a = alpha.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(radius=radius))
    glow_a = glow_a.point(lambda v: max(0, min(255, int(round(v * intensity)))))
    glow = Image.new("RGBA", (w, h), (*color, 255))
    glow.putalpha(glow_a)
    return Image.alpha_composite(glow, im)


def overlay_part(
    base: Image.Image,
    part: Image.Image,
    scale_frac: float,
    rel_center: Tuple[float, float],
    angle_deg: float = 0.0,
    behind: bool = False,
) -> Image.Image:
    bw, bh = base.size
    bbox = part.getbbox()
    if bbox:
        part = part.crop(bbox)
    target_dim = max(8, int(round(min(bw, bh) * scale_frac)))
    sc = min(target_dim / max(1, part.width), target_dim / max(1, part.height))
    nw = max(1, int(round(part.width * sc)))
    nh = max(1, int(round(part.height * sc)))
    p = part.resize((nw, nh), Image.Resampling.LANCZOS)
    if abs(angle_deg) > 0.1:
        p = p.rotate(angle_deg, expand=True, resample=Image.Resampling.BICUBIC)
    cx = int(round(bw * rel_center[0] - p.width * 0.5))
    cy = int(round(bh * rel_center[1] - p.height * 0.5))
    layer = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    # Safe paste with clipping
    sx0 = max(0, -cx)
    sy0 = max(0, -cy)
    dx0 = max(0, cx)
    dy0 = max(0, cy)
    cw = min(p.width - sx0, bw - dx0)
    ch = min(p.height - sy0, bh - dy0)
    if cw > 0 and ch > 0:
        layer.alpha_composite(p.crop((sx0, sy0, sx0 + cw, sy0 + ch)), (dx0, dy0))
    return Image.alpha_composite(layer, base) if behind else Image.alpha_composite(base, layer)


def draw_obsidian_cracks(im: Image.Image, glow_rgb: Tuple[int, int, int] = (188, 92, 255)) -> Image.Image:
    """Etch glowing obsidian crystalline veins strictly clipped inside the plant's opaque mask."""
    w, h = im.size
    a = im.getchannel("A")
    vein = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(vein)
    pts_sets = [
        [(w * 0.36, h * 0.28), (w * 0.46, h * 0.45), (w * 0.40, h * 0.64), (w * 0.52, h * 0.80)],
        [(w * 0.62, h * 0.32), (w * 0.54, h * 0.50), (w * 0.64, h * 0.68), (w * 0.57, h * 0.84)],
        [(w * 0.46, h * 0.45), (w * 0.58, h * 0.47)],
    ]
    for pts in pts_sets:
        d.line(pts, fill=(*glow_rgb, 210), width=4)
        d.line(pts, fill=(245, 225, 255, 235), width=2)
    soft = vein.filter(ImageFilter.GaussianBlur(2.5))
    vein = Image.alpha_composite(soft, vein)
    # Mask strictly inside inner opaque body
    inner_mask = a.filter(ImageFilter.MinFilter(7))
    r, g, b, va = vein.split()
    va = ImageChops.multiply(va, inner_mask)
    vein = Image.merge("RGBA", (r, g, b, va))
    return Image.alpha_composite(im, vein)


def draw_ultimate_crown_badge(im: Image.Image, primary: Tuple[int, int, int], accent: Tuple[int, int, int]) -> Image.Image:
    """Add subtle royal energy crest / floating rune shards for Ultimate (究极) tier plants."""
    w, h = im.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # Radiant ground energy ring under feet
    d.ellipse((w * 0.14, h * 0.82, w * 0.86, h * 0.96), outline=(*primary, 195), width=4)
    d.ellipse((w * 0.22, h * 0.85, w * 0.78, h * 0.93), outline=(*accent, 220), width=2)
    # Floating crystal shards left & right
    for sx, sy in [(w * 0.14, h * 0.34), (w * 0.86, h * 0.34), (w * 0.50, h * 0.09)]:
        poly = [(sx, sy - 10), (sx + 6, sy), (sx, sy + 10), (sx - 6, sy)]
        d.polygon(poly, fill=(*accent, 235), outline=(*primary, 255))
    blur = layer.filter(ImageFilter.GaussianBlur(2.2))
    under = Image.alpha_composite(blur, layer)
    return Image.alpha_composite(under, im)


ZOMBIE_BASE_HIDE = (
    "anim_cone", "anim_bucket", "anim_screendoor", "zombie_flaghand",
    "zombie_duckytube", "zombie_whitewater", "anim_tongue", "zombie_mustache",
    "zombie_outerarm_screendoor", "zombie_innerarm_screendoor",
    "zombie_innerarm_screendoor_hand", "hats_", "eyewear_", "tidbits_",
    "accessories_", "hair_", "facialhair_", "clothes_", "ground", "_ground",
)


def build_all() -> None:
    if OUT_MEDIA.exists():
        shutil.rmtree(OUT_MEDIA)
    for sub in ("ui", "plants", "zombies", "audio"):
        (OUT_MEDIA / sub).mkdir(parents=True, exist_ok=True)

    store = ReadOnlyPakStore(PAK_PATH, PROPS_XML)
    print("[1/5] Extracting Lawn Backgrounds, HUD Chrome & Projectiles...")

    bg_map = {
        "bg_day.jpg": "images/background1",
        "bg_night.jpg": "images/background2",
        "bg_pool.jpg": "images/background3",
        "bg_fog.jpg": "images/background4",
        "bg_roof.jpg": "images/background5",
        "bg_challenge.jpg": "images/Challenge_Background",
    }
    pool_day_tex = store.load_image("images/pool", auto_alpha=False)
    pool_night_tex = store.load_image("images/pool_night", auto_alpha=False)
    pool_caustic = store.load_image("images/pool_caustic_effect", auto_alpha=False)
    pool_base_day = store.load_image("images/pool_base", auto_alpha=True)
    pool_base_night = store.load_image("images/pool_base_night", auto_alpha=True)

    for out_name, src in bg_map.items():
        im = store.load_image(src, auto_alpha=False)
        if im is not None:
            rgb = im.convert("RGBA")
            if out_name in ("bg_pool.jpg", "bg_fog.jpg"):
                is_night = out_name == "bg_fog.jpg"
                ptex = (pool_night_tex if is_night else pool_day_tex)
                pbase = (pool_base_night if is_night else pool_base_day)
                if ptex is not None:
                    water = ptex.convert("RGBA").resize((762, 198), Image.Resampling.BICUBIC)
                    if pool_caustic is not None:
                        caus = pool_caustic.convert("RGB").resize((762, 198), Image.Resampling.BILINEAR)
                        w_rgb = ImageChops.screen(water.convert("RGB"), ImageEnhance.Brightness(caus).enhance(0.28 if is_night else 0.42))
                        water = w_rgb.convert("RGBA")
                    # Fill white pool cutout region under stone coping cleanly
                    under = rgb.copy()
                    under.paste(water, (236, 260))
                    if pbase is not None:
                        pb_resized = pbase.resize((756, 192), Image.Resampling.BICUBIC)
                        under.alpha_composite(pb_resized, (240, 263))
                    # Build smooth mask where background3/4 has white pool cutout (235..1000, 258..458)
                    mask = Image.new("L", rgb.size, 0)
                    r_px = rgb.load()
                    m_px = mask.load()
                    for yy in range(258, 458):
                        for xx in range(235, 1000):
                            rr, gg, bb, _ = r_px[xx, yy]
                            if rr > 232 and gg > 232 and bb > 232:
                                m_px[xx, yy] = 255
                            elif rr > 205 and gg > 205 and bb > 205:
                                m_px[xx, yy] = 160
                    mask = mask.filter(ImageFilter.GaussianBlur(1.2))
                    rgb = Image.composite(under, rgb, mask)
            rgb.convert("RGB").save(OUT_MEDIA / "ui" / out_name, quality=92)

    ui_map = {
        "seedbank.png": "images/SeedBank",
        "seedpacket.png": "images/SeedPacket_Larger",
        "shovel.png": "images/Shovel_hi_res",
        "shovelbank.png": "images/ShovelBank",
        "crater.png": "images/crater",
        "tombstone.png": "images/Tombstones",
        "proj_pea.png": "images/ProjectilePea",
        "proj_snowpea.png": "images/ProjectileSnowPea",
        "proj_star.png": "images/Projectile_star",
        "proj_cactus.png": "images/ProjectileCactus",
    }
    for out_name, src in ui_map.items():
        im = store.load_image(src, auto_alpha=True)
        if im is not None:
            if out_name == "tombstone.png":
                # Crop first tombstone cell (cols=4, rows=5 in PvZ)
                im = im.crop((0, 0, im.width // 4, im.height // 5))
            im.save(OUT_MEDIA / "ui" / out_name)

    # Reanim-based UI & Projectiles
    sun_im = fit_box(render_reanim(store, "Sun", ("anim_idle",), 0.2), 128, bottom_align=False)
    sun_im.save(OUT_MEDIA / "ui" / "sun.png")
    fit_box(render_reanim(store, "LawnMower", ("anim_normal",), 0.2), 128).save(OUT_MEDIA / "ui" / "lawnmower.png")
    fit_box(render_reanim(store, "PoolCleaner", ("anim_normal",), 0.2), 128).save(OUT_MEDIA / "ui" / "poolcleaner.png")
    fit_box(render_reanim(store, "RoofCleaner", ("anim_normal",), 0.2), 128).save(OUT_MEDIA / "ui" / "roofcleaner.png")
    fit_box(render_reanim(store, "FirePea", ("anim_idle",), 0.3), 96, bottom_align=False).save(OUT_MEDIA / "ui" / "proj_firepea.png")
    fit_box(render_reanim(store, "Coin_gold", ("anim_idle",), 0.2), 96, bottom_align=False).save(OUT_MEDIA / "ui" / "coin_gold.png")
    fit_box(render_reanim(store, "Diamond", ("anim_idle",), 0.2), 96, bottom_align=False).save(OUT_MEDIA / "ui" / "diamond.png")
    fit_box(render_reanim(store, "Diamond", ("anim_idle",), 0.2), 96, bottom_align=False).save(OUT_MEDIA / "ui" / "diamond_fx.png")
    fit_box(render_reanim(store, "Credits_BigBrain", ("anim_idle",), 0.2), 128, bottom_align=False).save(OUT_MEDIA / "ui" / "brain.png")

    # Individual sprite parts for projectiles & catalysts
    part_bucket = store.load_image("reanim/Zombie_bucket1", auto_alpha=True) or Image.new("RGBA", (80, 80))
    part_helmet = store.load_image("reanim/Zombie_football_helmet", auto_alpha=True) or Image.new("RGBA", (80, 80))
    fit_box(part_bucket, 96, bottom_align=False).save(OUT_MEDIA / "ui" / "bucket_item.png")
    fit_box(part_helmet, 96, bottom_align=False).save(OUT_MEDIA / "ui" / "helmet_item.png")
    part_cherry = store.load_image("reanim/CherryBomb_right1", auto_alpha=True) or store.load_image("reanim/CherryBomb_left1", auto_alpha=True)
    part_cabbage = store.load_image("reanim/Cabbagepult_cabbage", auto_alpha=True)
    part_corn = store.load_image("reanim/Cornpult_kernal", auto_alpha=True)
    part_butter = store.load_image("reanim/Cornpult_butter", auto_alpha=True)
    part_melon = store.load_image("reanim/Melonpult_melon", auto_alpha=True)
    part_wmelon = store.load_image("reanim/WinterMelon_melon", auto_alpha=True)
    part_cob = store.load_image("reanim/CobCannon_cob", auto_alpha=True)
    part_puff = store.load_image("images/PuffShroom_puff1", auto_alpha=True)
    part_fire = render_reanim(store, "fire", ("anim_idle",), 0.35)

    for nm, prt in [
        ("proj_cherry.png", part_cherry),
        ("proj_cabbage.png", part_cabbage),
        ("proj_kernel.png", part_corn),
        ("proj_butter.png", part_butter),
        ("proj_melon.png", part_melon),
        ("proj_wintermelon.png", part_wmelon),
        ("proj_cob.png", part_cob),
        ("proj_spore.png", part_puff),
    ]:
        if prt is not None:
            fit_box(prt, 72, bottom_align=False).save(OUT_MEDIA / "ui" / nm)

    # Fusion Glove Icon (high-craft golden gardening fusion glove)
    glove = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glove)
    gd.rounded_rectangle((18, 18, 110, 110), radius=24, fill=(46, 86, 42, 235), outline=(255, 214, 74, 255), width=5)
    # Stylized golden glove palm + fingers
    gd.rounded_rectangle((40, 52, 90, 98), radius=14, fill=(255, 206, 68, 255), outline=(120, 68, 12, 255), width=3)
    for fx, fy0 in [(42, 28), (55, 23), (68, 25), (80, 32)]:
        gd.rounded_rectangle((fx, fy0, fx + 10, 60), radius=5, fill=(255, 218, 92, 255), outline=(120, 68, 12, 255), width=2)
    gd.rounded_rectangle((28, 56, 46, 78), radius=7, fill=(255, 218, 92, 255), outline=(120, 68, 12, 255), width=2)
    gd.ellipse((53, 64, 77, 88), fill=(116, 255, 148, 235), outline=(255, 255, 255, 240), width=2)
    glove.save(OUT_MEDIA / "ui" / "glove.png")
    glove.save(OUT_MEDIA / "ui" / "glove_icon.png")

    print("[2/5] Rendering 32 Base Plants & Catalysts (dual Reanim poses)...")
    base_specs: Dict[str, Tuple[str, Sequence[str], Sequence[str]]] = {
        "peashooter": ("PeaShooterSingle", ("anim_idle",), ("anim_blink", "anim_sprout", "ground", "_ground")),
        "sunflower": ("SunFlower", ("anim_idle",), ("anim_blink", "anim_glow", "ground", "_ground")),
        "cherry_bomb": ("CherryBomb", ("anim_idle",), ("ground", "_ground")),
        "wall_nut": ("Wallnut", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "potato_mine": ("PotatoMine", ("anim_armed", "anim_idle"), ("anim_glow", "ground", "_ground")),
        "chomper": ("Chomper", ("anim_idle",), ("ground", "_ground")),
        "snow_pea": ("SnowPea", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "puff_shroom": ("PuffShroom", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "sun_shroom": ("SunShroom", ("anim_bigidle", "anim_idle"), ("anim_blink", "ground", "_ground")),
        "fume_shroom": ("FumeShroom", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "hypno_shroom": ("HypnoShroom", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "scaredy_shroom": ("ScaredyShroom", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "ice_shroom": ("IceShroom", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "doom_shroom": ("DoomShroom", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "lily_pad": ("LilyPad", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "squash": ("Squash", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "threepeater": ("ThreePeater", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "tangle_kelp": ("Tanglekelp", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "jalapeno": ("Jalapeno", ("anim_idle",), ("ground", "_ground")),
        "spikeweed": ("Caltrop", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "torchwood": ("Torchwood", ("anim_idle",), ("ground", "_ground")),
        "tall_nut": ("Tallnut", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "sea_shroom": ("SeaShroom", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "plantern": ("Plantern", ("anim_idle",), ("anim_blink", "anim_glow", "ground", "_ground")),
        "cactus": ("Cactus", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "blover": ("Blover", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "starfruit": ("Starfruit", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "pumpkin": ("Pumpkin", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "magnet_shroom": ("Magnetshroom", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "cabbage_pult": ("Cabbagepult", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "kernel_pult": ("Cornpult", ("anim_idle",), ("anim_blink", "Cornpult_butter", "ground", "_ground")),
        "melon_pult": ("Melonpult", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "garlic": ("Garlic", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "umbrella_leaf": ("Umbrellaleaf", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "marigold": ("Marigold", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "cattail": ("Cattail", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "flower_pot": ("Pot", ("anim_idle",), ("ground", "_ground")),
        # Native upgrade reanims we reuse as fusion bases
        "_repeater": ("PeaShooter", ("anim_idle",), ("anim_blink", "anim_sprout", "ground", "_ground")),
        "_gatling": ("GatlingPea", ("anim_idle",), ("anim_blink", "anim_sprout", "ground", "_ground")),
        "_twinsun": ("TwinSunflower", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "_spikerock": ("SpikeRock", ("anim_idle",), ("ground", "_ground")),
        "_wintermelon": ("WinterMelon", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "_cobcannon": ("CobCannon", ("anim_idle",), ("ground", "_ground")),
        "_gloom": ("GloomShroom", ("anim_idle",), ("anim_blink", "ground", "_ground")),
        "_goldmagnet": ("GoldMagnet", ("anim_idle",), ("ground", "_ground")),
    }

    poses_a: Dict[str, Image.Image] = {}
    poses_b: Dict[str, Image.Image] = {}
    for pid, (rname, anims, hid) in base_specs.items():
        pa = fit_box(render_reanim(store, rname, anims, 0.18, hid), 192)
        pb = fit_box(render_reanim(store, rname, anims, 0.68, hid), 192)
        poses_a[pid] = pa
        poses_b[pid] = pb
        if not pid.startswith("_"):
            pa.save(OUT_MEDIA / "plants" / f"{pid}.png")
            pb.save(OUT_MEDIA / "plants" / f"{pid}_2.png")

    # Save Iron Bucket & Football Helmet catalysts
    b_a = fit_box(add_outer_glow(part_bucket, (190, 215, 245), 5.0, 0.55), 192)
    b_b = b_a.rotate(-3, resample=Image.Resampling.BICUBIC)
    b_a.save(OUT_MEDIA / "plants" / "iron_bucket.png")
    b_b.save(OUT_MEDIA / "plants" / "iron_bucket_2.png")
    poses_a["iron_bucket"], poses_b["iron_bucket"] = b_a, b_b

    h_a = fit_box(add_outer_glow(part_helmet, (255, 92, 92), 5.0, 0.65), 192)
    h_b = h_a.rotate(3, resample=Image.Resampling.BICUBIC)
    h_a.save(OUT_MEDIA / "plants" / "football_helmet.png")
    h_b.save(OUT_MEDIA / "plants" / "football_helmet_2.png")
    poses_a["football_helmet"], poses_b["football_helmet"] = h_a, h_b

    print("[3/5] Synthesizing 56 Multi-Tier & Ultimate Fusion Plants...")

    # Helper parts for grafting
    sf_head = render_reanim(store, "SunFlower", ("anim_idle",), 0.2, ("SunFlower_backleaf", "SunFlower_leftleaf", "SunFlower_rightleaf", "SunFlower_stalk", "anim_blink", "ground", "_ground"))
    pea_head = store.load_image("reanim/PeaShooter_head", auto_alpha=True) or poses_a["peashooter"]
    gat_head = render_reanim(store, "GatlingPea", ("anim_idle",), 0.2, ("PeaShooter_stalk", "PeaShooter_backleaf", "PeaShooter_frontleaf", "anim_blink", "ground", "_ground"))
    hypno_cap = store.load_image("reanim/HypnoShroom_head", auto_alpha=True) or poses_a["hypno_shroom"]
    mine_top = store.load_image("reanim/PotatoMine_body", auto_alpha=True) or poses_a["potato_mine"]
    chomp_jaw = render_reanim(store, "Chomper", ("anim_idle",), 0.25, ("Chomper_stem", "Chomper_groundleaf", "ground", "_ground"))

    def build_fusion_pair(fn):
        return fn(poses_a), fn(poses_b)

    fusions: Dict[str, Tuple[Image.Image, Image.Image]] = {}

    # --- Tier 1 & Tier 2 Authentic Fusions (40) ---
    fusions["pea_sunflower"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(p["peashooter"], sf_head, 0.62, (0.42, 0.36), behind=True), (255, 224, 90), 5.0, 0.55))
    fusions["twin_sunflower"] = (poses_a["_twinsun"], poses_b["_twinsun"])
    fusions["repeater"] = (poses_a["_repeater"], poses_b["_repeater"])
    fusions["gatling_pea"] = (poses_a["_gatling"], poses_b["_gatling"])

    fusions["cherry_shooter"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["peashooter"], (1.45, 0.38, 0.42), (38, -10, -8), 1.15, 1.3),
                     part_cherry, 0.34, (0.34, 0.76)), (255, 68, 68), 6.0, 0.65))

    fusions["super_cherry_shooter"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(
            overlay_part(tint_sprite(p["_repeater"], (1.55, 0.30, 0.35), (45, -14, -10), 1.2, 1.35),
                         part_cherry, 0.40, (0.32, 0.75)),
            part_fire, 0.36, (0.48, 0.18), behind=True), (255, 50, 36), 8.0, 0.8))

    fusions["cherry_gatling"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["_gatling"], (1.50, 0.34, 0.38), (42, -12, -10), 1.18, 1.3),
                     part_cherry, 0.38, (0.30, 0.78)), (255, 60, 50), 7.5, 0.75))

    fusions["sun_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["wall_nut"], (1.22, 1.08, 0.55), (28, 18, -20), 1.1, 1.25),
                     sf_head, 0.86, (0.50, 0.48), behind=True), (255, 220, 72), 7.0, 0.7))

    fusions["cherry_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["wall_nut"], (1.48, 0.34, 0.36), (44, -15, -12), 1.18, 1.3),
                     part_cherry, 0.38, (0.68, 0.24), angle_deg=-15), (255, 58, 58), 6.5, 0.7))

    fusions["potato_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["wall_nut"], (1.08, 0.96, 0.82), (10, 4, -8)),
                     p["potato_mine"], 0.48, (0.50, 0.18)), (255, 110, 70), 5.5, 0.6))

    fusions["ice_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["wall_nut"], (0.55, 1.08, 1.55), (-15, 22, 58), 1.15, 1.2),
                     p["ice_shroom"], 0.38, (0.50, 0.20), behind=True), (95, 215, 255), 7.0, 0.75))

    fusions["chomp_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["wall_nut"], (0.95, 0.72, 1.25), (12, -10, 28)),
                     chomp_jaw, 0.62, (0.58, 0.42)), (186, 98, 255), 6.0, 0.65))

    fusions["hypno_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["wall_nut"], (1.32, 0.58, 1.38), (34, -18, 42), 1.15, 1.3),
                     hypno_cap, 0.64, (0.50, 0.24)), (248, 96, 255), 7.5, 0.75))

    fusions["sun_bomb"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["cherry_bomb"], (1.35, 1.15, 0.42), (48, 35, -25), 1.15, 1.3),
                     sun_im, 0.92, (0.50, 0.48), behind=True), (255, 232, 86), 9.0, 0.9))

    fusions["sun_mine"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["potato_mine"], (1.30, 1.15, 0.52), (35, 25, -18)),
                     sf_head, 0.78, (0.50, 0.55), behind=True), (255, 220, 82), 6.5, 0.7))

    fusions["ice_fume_shroom"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["fume_shroom"], (0.48, 1.08, 1.60), (-20, 26, 65), 1.18, 1.25), (92, 224, 255), 7.5, 0.8))

    fusions["flame_fume_shroom"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["fume_shroom"], (1.52, 0.62, 0.28), (48, 6, -30), 1.2, 1.3),
                     part_fire, 0.52, (0.46, 0.22), behind=True), (255, 118, 36), 8.0, 0.85))

    fusions["hypno_fume_shroom"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["fume_shroom"], (1.38, 0.52, 1.42), (38, -15, 42), 1.18, 1.35),
                     hypno_cap, 0.52, (0.45, 0.24)), (255, 96, 235), 7.5, 0.8))

    fusions["doom_fume_shroom"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["fume_shroom"], (0.42, 0.36, 0.48), (-18, -22, -12), 1.35, 0.85), (235, 42, 72), 8.0, 0.85))

    fusions["bucket_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["wall_nut"], (0.92, 0.96, 1.05), (8, 10, 16)),
                     part_bucket, 0.64, (0.50, 0.23), angle_deg=-8), (185, 210, 238), 5.5, 0.6))

    fusions["bucket_pea"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["peashooter"], (0.76, 0.86, 0.98), (14, 18, 28), 1.15, 0.65),
                     part_bucket, 0.52, (0.46, 0.22), angle_deg=-10), (180, 206, 235), 5.5, 0.6))

    fusions["bucket_fume"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["fume_shroom"], (0.78, 0.84, 0.96), (12, 16, 26), 1.15, 0.7),
                     part_bucket, 0.56, (0.46, 0.20), angle_deg=-6), (180, 206, 235), 5.5, 0.6))

    fusions["iron_doom_shroom"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["doom_shroom"], (0.75, 0.80, 0.92), (18, 20, 30), 1.25, 0.75),
                     part_bucket, 0.56, (0.50, 0.20)), (255, 76, 92), 7.5, 0.8))

    fusions["steel_pumpkin"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["pumpkin"], (0.68, 0.78, 0.92), (28, 34, 46), 1.28, 0.35), (175, 212, 250), 6.0, 0.7))

    fusions["football_tall_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["tall_nut"], (1.15, 0.82, 0.78), (18, -6, -8), 1.15),
                     part_helmet, 0.64, (0.50, 0.22)), (255, 68, 68), 7.0, 0.75))

    fusions["football_gatling"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["_gatling"], (0.58, 0.56, 0.64), (16, 10, 18), 1.25, 0.7),
                     part_helmet, 0.58, (0.45, 0.24)), (255, 58, 68), 7.5, 0.8))

    fusions["kelp_cattail"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["cattail"], (0.58, 1.18, 0.86), (-12, 24, 12), 1.15, 1.2),
                     p["tangle_kelp"], 0.62, (0.52, 0.72), behind=True), (64, 242, 168), 7.5, 0.8))

    fusions["ice_cattail"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["cattail"], (0.52, 1.12, 1.62), (-16, 26, 62), 1.15, 1.25), (86, 224, 255), 7.5, 0.8))

    fusions["fire_cattail"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["cattail"], (1.52, 0.68, 0.32), (44, 10, -24), 1.18, 1.3),
                     part_fire, 0.44, (0.30, 0.26), behind=True), (255, 120, 38), 7.5, 0.8))

    fusions["glacier_tall_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["tall_nut"], (0.48, 1.10, 1.62), (-18, 28, 68), 1.20, 1.25), (88, 224, 255), 8.0, 0.85))

    fusions["flame_tall_nut"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["tall_nut"], (1.54, 0.58, 0.28), (48, 4, -28), 1.22, 1.3),
                     part_fire, 0.68, (0.50, 0.22), behind=True), (255, 106, 32), 8.5, 0.85))

    fusions["cherry_chomper"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["chomper"], (1.52, 0.34, 0.42), (44, -14, -8), 1.20, 1.35),
                     part_cherry, 0.40, (0.34, 0.74)), (255, 58, 68), 7.5, 0.8))

    fusions["sun_chomper"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["chomper"], (1.34, 1.16, 0.48), (38, 26, -22), 1.15, 1.25),
                     sf_head, 0.72, (0.44, 0.42), behind=True), (255, 224, 78), 7.5, 0.8))

    fusions["chompzilla"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["chomper"], (1.12, 0.62, 1.38), (18, -12, 34), 1.25, 1.3),
                     p["wall_nut"], 0.48, (0.46, 0.76), behind=True), (192, 88, 255), 8.0, 0.8))

    fusions["snow_gatling"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["_gatling"], (0.48, 1.12, 1.62), (-18, 28, 68), 1.18, 1.25), (88, 224, 255), 7.5, 0.8))

    fusions["blazing_torchwood"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["torchwood"], (0.42, 0.96, 1.72), (-24, 18, 78), 1.25, 1.35), (68, 186, 255), 9.0, 0.9))

    fusions["cherry_torchwood"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["torchwood"], (1.52, 0.36, 0.44), (42, -12, -8), 1.22, 1.3),
                     part_cherry, 0.42, (0.50, 0.66)), (255, 56, 68), 8.5, 0.85))

    fusions["squash_torchwood"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["torchwood"], (1.35, 0.88, 0.42), (28, 8, -18)),
                     p["squash"], 0.56, (0.50, 0.58)), (255, 146, 48), 8.0, 0.8))

    fusions["empress_hypno"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["hypno_shroom"], (1.32, 0.62, 1.48), (34, -8, 48), 1.22, 1.4),
                     hypno_cap, 0.54, (0.50, 0.18), behind=True), (255, 108, 255), 9.0, 0.9))

    fusions["gatling_puff"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(p["puff_shroom"], gat_head, 0.66, (0.54, 0.46)), (185, 138, 255), 6.5, 0.7))

    fusions["icicle_puff"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["puff_shroom"], (0.48, 1.14, 1.65), (-18, 28, 72), 1.2, 1.25), (92, 228, 255), 6.5, 0.75))

    fusions["spikerock"] = (poses_a["_spikerock"], poses_b["_spikerock"])
    fusions["ice_spikerock"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["_spikerock"], (0.48, 1.14, 1.65), (-18, 28, 72), 1.22, 1.25), (88, 228, 255), 7.0, 0.8))
    fusions["flame_spikerock"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["_spikerock"], (1.58, 0.56, 0.28), (48, 4, -26), 1.22, 1.3), (255, 106, 36), 7.0, 0.8))
    fusions["steel_spikerock"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["_spikerock"], (0.82, 0.90, 1.06), (22, 28, 42), 1.30, 0.4), (186, 218, 255), 6.5, 0.75))

    fusions["solar_cabbage"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["cabbage_pult"], (1.28, 1.15, 0.52), (32, 22, -18)),
                     sun_im, 0.42, (0.30, 0.22)), (255, 224, 82), 6.5, 0.75))

    fusions["gold_cabbage"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["cabbage_pult"], (1.42, 1.18, 0.42), (44, 28, -28), 1.25, 1.3), (255, 212, 58), 7.5, 0.8))

    fusions["helios_cabbage"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["cabbage_pult"], (1.50, 1.22, 0.46), (52, 34, -24), 1.28, 1.35),
                     sun_im, 0.58, (0.50, 0.16), behind=True), (255, 232, 92), 9.5, 0.92))

    fusions["gold_leaf"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["umbrella_leaf"], (1.45, 1.20, 0.42), (46, 30, -28), 1.25, 1.3), (255, 216, 64), 7.5, 0.8))

    fusions["magnet_starfruit"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["starfruit"], (0.96, 0.86, 1.42), (16, 4, 48), 1.2, 1.25),
                     p["magnet_shroom"], 0.42, (0.50, 0.24)), (178, 118, 255), 7.5, 0.8))

    fusions["lumos_starfruit"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["starfruit"], (1.45, 1.38, 0.72), (48, 42, 12), 1.2, 1.3), (255, 246, 138), 9.0, 0.9))

    fusions["winter_melon"] = (poses_a["_wintermelon"], poses_b["_wintermelon"])
    fusions["fire_melon"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["melon_pult"], (1.54, 0.58, 0.28), (46, 4, -26), 1.22, 1.3),
                     part_fire, 0.48, (0.64, 0.24), behind=True), (255, 108, 36), 8.0, 0.85))

    fusions["cob_cannon"] = (poses_a["_cobcannon"], poses_b["_cobcannon"])
    fusions["cryo_cob_cannon"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["_cobcannon"], (0.48, 1.12, 1.62), (-18, 28, 68), 1.22, 1.25), (88, 228, 255), 8.0, 0.85))
    fusions["doom_cob_cannon"] = build_fusion_pair(lambda p: add_outer_glow(
        tint_sprite(p["_cobcannon"], (0.52, 0.36, 0.48), (12, -18, -6), 1.35, 0.9), (242, 48, 78), 8.5, 0.88))

    fusions["laser_pumpkin"] = build_fusion_pair(lambda p: add_outer_glow(
        overlay_part(tint_sprite(p["pumpkin"], (0.58, 0.96, 1.56), (-12, 22, 62), 1.25, 1.2),
                     p["_goldmagnet"], 0.44, (0.50, 0.16)), (72, 232, 255), 8.5, 0.88))

    # --- Tier 3 / Ultimate Odyssey Fusions (16 Flagships!) ---
    fusions["ultimate_cherrizilla"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            draw_obsidian_cracks(
                overlay_part(
                    overlay_part(tint_sprite(p["chomper"], (1.58, 0.24, 0.34), (48, -22, -12), 1.32, 1.4),
                                 part_cherry, 0.46, (0.30, 0.74)),
                    part_fire, 0.62, (0.46, 0.20), behind=True),
                glow_rgb=(255, 92, 64)),
            (255, 42, 58), 10.5, 0.95),
        (255, 58, 58), (255, 218, 76)))

    fusions["ultimate_garzilla"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            overlay_part(tint_sprite(p["chomper"], (0.86, 1.38, 0.62), (16, 36, -12), 1.28, 1.3),
                         p["garlic"], 0.42, (0.32, 0.74)),
            (136, 255, 92), 10.0, 0.92),
        (118, 245, 86), (255, 222, 86)))

    fusions["ultimate_obsidian_tall_nut"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            draw_obsidian_cracks(
                tint_sprite(p["tall_nut"], (0.28, 0.18, 0.44), (-12, -18, 18), 1.45, 1.2),
                glow_rgb=(196, 98, 255)),
            (168, 76, 255), 11.0, 0.96),
        (168, 76, 255), (92, 236, 255)))

    fusions["ultimate_obsidian_mine_nut"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            overlay_part(
                draw_obsidian_cracks(
                    tint_sprite(p["wall_nut"], (0.28, 0.18, 0.44), (-12, -18, 18), 1.45, 1.2),
                    glow_rgb=(255, 88, 168)),
                tint_sprite(p["potato_mine"], (0.62, 0.36, 0.92), (12, -8, 36)), 0.48, (0.50, 0.18)),
            (192, 78, 255), 10.0, 0.94),
        (192, 78, 255), (255, 96, 148)))

    fusions["ultimate_emerald_leaf"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            tint_sprite(p["umbrella_leaf"], (0.28, 1.56, 0.92), (-18, 46, 28), 1.32, 1.4),
            (48, 255, 164), 10.5, 0.95),
        (48, 255, 164), (220, 255, 190)))

    fusions["ultimate_ruby_leaf"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            tint_sprite(p["umbrella_leaf"], (1.62, 0.26, 0.56), (52, -18, 14), 1.32, 1.4),
            (255, 52, 116), 10.5, 0.95),
        (255, 52, 116), (255, 218, 108)))

    fusions["ultimate_coblivion_cannon"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            draw_obsidian_cracks(
                tint_sprite(p["_cobcannon"], (0.36, 0.32, 0.58), (-6, 8, 34), 1.40, 1.25),
                glow_rgb=(96, 238, 255)),
            (92, 216, 255), 11.0, 0.96),
        (92, 216, 255), (245, 72, 128)))

    fusions["ultimate_cherry_gatling"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            overlay_part(
                overlay_part(tint_sprite(p["_gatling"], (1.62, 0.26, 0.32), (52, -18, -12), 1.32, 1.4),
                             part_cherry, 0.44, (0.28, 0.76)),
                part_fire, 0.58, (0.50, 0.18), behind=True),
            (255, 48, 42), 10.5, 0.95),
        (255, 58, 48), (255, 224, 78)))

    fusions["ultimate_icicle_gatling"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            overlay_part(tint_sprite(p["_gatling"], (0.38, 1.18, 1.72), (-22, 34, 78), 1.28, 1.35),
                         tint_sprite(p["puff_shroom"], (0.45, 1.15, 1.68), (-15, 28, 68)), 0.44, (0.28, 0.78)),
            (78, 232, 255), 10.5, 0.95),
        (78, 232, 255), (225, 250, 255)))

    fusions["ultimate_solar_gatling"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            overlay_part(tint_sprite(p["_gatling"], (1.52, 1.24, 0.42), (56, 36, -28), 1.28, 1.35),
                         sun_im, 0.72, (0.48, 0.24), behind=True),
            (255, 226, 76), 11.0, 0.96),
        (255, 216, 64), (255, 126, 42)))

    fusions["ultimate_spikesidian"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            draw_obsidian_cracks(
                tint_sprite(p["_spikerock"], (0.30, 0.20, 0.48), (-8, -14, 24), 1.45, 1.25),
                glow_rgb=(112, 242, 255)),
            (172, 82, 255), 10.0, 0.95),
        (172, 82, 255), (96, 242, 255)))

    fusions["ultimate_doom_gatling"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            overlay_part(tint_sprite(p["_gatling"], (0.38, 0.30, 0.44), (-10, -18, -4), 1.40, 0.9),
                         p["doom_shroom"], 0.44, (0.30, 0.76)),
            (248, 46, 86), 10.5, 0.95),
        (248, 46, 86), (255, 176, 68)))

    fusions["ultimate_oblivion_shroom"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            draw_obsidian_cracks(
                tint_sprite(p["_gloom"], (0.36, 0.56, 1.18), (-12, 8, 48), 1.38, 1.25),
                glow_rgb=(124, 238, 255)),
            (116, 168, 255), 10.5, 0.95),
        (116, 168, 255), (228, 92, 255)))

    fusions["ultimate_magnetar"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            overlay_part(tint_sprite(p["starfruit"], (1.18, 0.68, 1.62), (28, -6, 64), 1.32, 1.4),
                         sun_im, 0.62, (0.50, 0.50), behind=True),
            (206, 98, 255), 11.0, 0.96),
        (206, 98, 255), (255, 232, 96)))

    fusions["ultimate_selene_cabbage"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            overlay_part(tint_sprite(p["cabbage_pult"], (0.86, 1.18, 1.58), (18, 32, 64), 1.28, 1.3),
                         sun_im, 0.58, (0.50, 0.16), behind=True),
            (142, 216, 255), 10.5, 0.95),
        (142, 216, 255), (255, 236, 128)))

    fusions["ultimate_mecha_pumpkin"] = build_fusion_pair(lambda p: draw_ultimate_crown_badge(
        add_outer_glow(
            draw_obsidian_cracks(
                overlay_part(tint_sprite(p["pumpkin"], (0.42, 0.52, 0.78), (12, 22, 48), 1.38, 1.1),
                             p["_goldmagnet"], 0.48, (0.50, 0.14)),
                glow_rgb=(76, 245, 255)),
            (68, 236, 255), 10.5, 0.95),
        (68, 236, 255), (196, 98, 255)))

    assert len(fusions) >= 56, f"Expected >=56 fusions, got {len(fusions)}"
    for fid, (fa, fb) in fusions.items():
        fa.save(OUT_MEDIA / "plants" / f"{fid}.png")
        fb.save(OUT_MEDIA / "plants" / f"{fid}_2.png")

    print(f"      Generated {len(fusions)} fusion & ultimate plants (dual poses = {len(fusions)*2} PNGs).")

    print("[4/5] Rendering 22 Classic & Fusion Zombies (dual poses)...")
    z_poses_a: Dict[str, Image.Image] = {}
    z_poses_b: Dict[str, Image.Image] = {}

    def z_render(rname: str, anims: Sequence[str], hide: Sequence[str], sz: int = 216) -> Tuple[Image.Image, Image.Image]:
        a = fit_box(render_reanim(store, rname, anims, 0.20, hide, canvas_logic=(360, 360), origin=(140, 140)), sz)
        b = fit_box(render_reanim(store, rname, anims, 0.70, hide, canvas_logic=(360, 360), origin=(140, 140)), sz)
        return a, b

    z_defs = {
        "normal_zombie": ("Zombie", ("anim_walk",), ZOMBIE_BASE_HIDE),
        "flag_zombie": ("Zombie", ("anim_walk",), tuple(x for x in ZOMBIE_BASE_HIDE if x != "zombie_flaghand")),
        "conehead_zombie": ("Zombie", ("anim_walk",), tuple(x for x in ZOMBIE_BASE_HIDE if x != "anim_cone")),
        "buckethead_zombie": ("Zombie", ("anim_walk",), tuple(x for x in ZOMBIE_BASE_HIDE if x != "anim_bucket")),
        "screen_door_zombie": ("Zombie", ("anim_walk",), tuple(x for x in ZOMBIE_BASE_HIDE if "screendoor" not in x)),
        "pole_vaulter": ("Zombie_polevaulter", ("anim_run", "anim_walk"), ("ground", "_ground")),
        "newspaper_zombie": ("Zombie_paper", ("anim_walk",), ("ground", "_ground")),
        "football_zombie": ("Zombie_football", ("anim_walk",), ("ground", "_ground")),
        "dancing_zombie": ("Zombie_Jackson", ("anim_walk",), ("ground", "_ground")),
        "snorkel_zombie": ("Zombie_snorkle", ("anim_walk", "anim_swim"), ("ground", "_ground")),
        "zomboni": ("Zombie_zamboni", ("anim_drive", "anim_walk"), ("ground", "_ground")),
        "dolphin_rider": ("Zombie_dolphinrider", ("anim_walk", "anim_ride"), ("ground", "_ground")),
        "balloon_zombie": ("Zombie_balloon", ("anim_idle", "anim_walk"), ("ground", "_ground")),
        "pogo_zombie": ("Zombie_pogo", ("anim_pogo", "anim_walk"), ("ground", "_ground")),
        "bungee_zombie": ("Zombie_bungi", ("anim_idle", "anim_drop", "anim_grab"), ("ground", "_ground")),
        "catapult_zombie": ("Zombie_catapult", ("anim_walk",), ("ground", "_ground")),
        "gargantuar": ("Zombie_gargantuar", ("anim_walk",), ("ground", "_ground")),
        "imp": ("Zombie_imp", ("anim_walk",), ("ground", "_ground")),
    }
    for zid, (rn, an, hd) in z_defs.items():
        sz = 256 if "gargantuar" in zid or zid in ("zomboni", "catapult_zombie") else 216
        za, zb = z_render(rn, an, hd, sz)
        z_poses_a[zid], z_poses_b[zid] = za, zb
        za.save(OUT_MEDIA / "zombies" / f"{zid}.png")
        zb.save(OUT_MEDIA / "zombies" / f"{zid}_2.png")

    # Authentic Fusion Zombies (Zombotany & PvZ Fusion Bosses!)
    def build_z_pair(fn):
        return fn(z_poses_a, poses_a, fusions), fn(z_poses_b, poses_b, fusions)

    z_fusions = {
        "pea_zombie": build_z_pair(lambda z, p, f: overlay_part(z["normal_zombie"], pea_head, 0.44, (0.46, 0.25))),
        "cherry_shooter_zombie": build_z_pair(lambda z, p, f: add_outer_glow(
            overlay_part(tint_sprite(z["normal_zombie"], (1.15, 0.88, 0.88)),
                         f["cherry_shooter"][0], 0.48, (0.46, 0.25)), (255, 68, 68), 5.0, 0.6)),
        "wallnut_bucket_zombie": build_z_pair(lambda z, p, f: add_outer_glow(
            overlay_part(z["buckethead_zombie"], f["bucket_nut"][0], 0.50, (0.46, 0.28)), (186, 214, 245), 5.0, 0.6)),
        "gatling_newspaper_zombie": build_z_pair(lambda z, p, f: add_outer_glow(
            overlay_part(tint_sprite(z["newspaper_zombie"], (1.22, 0.82, 0.84)),
                         f["cherry_gatling"][0], 0.48, (0.48, 0.24)), (255, 58, 58), 6.0, 0.7)),
        "football_tallnut_zombie": build_z_pair(lambda z, p, f: add_outer_glow(
            overlay_part(tint_sprite(z["football_zombie"], (0.62, 0.52, 0.64), (18, 6, 18), 1.25),
                         f["football_tall_nut"][0], 0.46, (0.34, 0.54)), (255, 56, 72), 7.5, 0.8)),
        "obsidian_gargantuar": build_z_pair(lambda z, p, f: add_outer_glow(
            draw_obsidian_cracks(
                tint_sprite(z["gargantuar"], (0.34, 0.22, 0.52), (-6, -14, 24), 1.42, 1.2),
                glow_rgb=(255, 52, 98)),
            (188, 68, 255), 9.5, 0.92)),
    }
    for zid, (za, zb) in z_fusions.items():
        za.save(OUT_MEDIA / "zombies" / f"{zid}.png")
        zb.save(OUT_MEDIA / "zombies" / f"{zid}_2.png")

    print("[5/5] Converting Read-Only PopCap Audio SFX via ffmpeg...")
    sfx_list = [
        "plant1", "plant2", "points", "cherrybomb", "chomp", "splat", "splat2",
        "frozen", "ignite", "jalapeno", "coblaunch", "melonimpact", "shieldhit",
        "plastichit", "groan", "siren", "awooga", "finalwave", "winmusic",
        "losemusic", "chime", "buttonclick", "seedlift", "buzzer", "mindcontrolled",
        "puff", "shovel", "butter", "doomshroom",
    ]
    ffmpeg_bin = shutil.which("ffmpeg") or "/opt/homebrew/bin/ffmpeg"
    converted_sfx = 0
    for sname in sfx_list:
        raw_ogg = store.read_bytes(f"sounds/{sname}.ogg")
        if raw_ogg is None:
            continue
        out_m4a = OUT_MEDIA / "audio" / f"{sname}.m4a"
        res = subprocess.run(
            [ffmpeg_bin, "-y", "-loglevel", "error", "-i", "pipe:0", "-c:a", "aac", "-b:a", "96k", str(out_m4a)],
            input=raw_ogg,
            capture_output=True,
        )
        if res.returncode == 0 and out_m4a.exists():
            converted_sfx += 1
    print(f"      Converted {converted_sfx}/{len(sfx_list)} authentic PopCap SFX to AAC .m4a.")

    print("[6/6] Rendering 1024x1024 Flagship Flaming Cherry-Pea Fusion AppIcon...")
    S = 2048  # 2x supersampled master -> 1024x1024 Lanczos
    inset = int(S * (100.0 / 1024.0))
    sq_w = S - inset * 2
    sq_r = int(sq_w * 0.225)

    icon_canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # Soft Apple HIG ambient drop shadow
    sh_mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(sh_mask).rounded_rectangle(
        (inset, inset + int(S * 0.016), S - inset, S - inset + int(S * 0.016)),
        radius=sq_r, fill=140
    )
    sh_mask = sh_mask.filter(ImageFilter.GaussianBlur(int(S * 0.022)))
    sh_layer = Image.new("RGBA", (S, S), (0, 0, 0, 255))
    sh_layer.putalpha(sh_mask)
    icon_canvas = Image.alpha_composite(icon_canvas, sh_layer)

    # Squircle mask
    sq_mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(sq_mask).rounded_rectangle((inset, inset, S - inset, S - inset), radius=sq_r, fill=255)

    # Rich PopCap twilight crimson-amber-emerald fusion arena background inside squircle
    bg_layer = Image.new("RGBA", (S, S), (18, 12, 26, 255))
    bg_d = ImageDraw.Draw(bg_layer)
    cx, cy = S // 2, int(S * 0.46)
    for step in range(48, 0, -1):
        t = step / 48.0
        rad = int(sq_w * 0.78 * t)
        rr = int(255 * (1.0 - 0.78 * t) + 28 * t)
        gg = int(165 * (1.0 - t) ** 1.6 + 22 * t)
        bb = int(38 * (1.0 - t) + 46 * t)
        bg_d.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=(rr, gg, bb, 255))

    # Vibrant PopCap sunlit emerald turf stage at bottom 34% of squircle
    day_bg = store.load_image("images/background1", auto_alpha=False)
    if day_bg is not None:
        turf_crop = day_bg.crop((320, 180, 880, 480)).convert("RGBA").resize((sq_w, int(sq_w * 0.46)), Image.Resampling.BICUBIC)
        turf_crop = ImageEnhance.Contrast(turf_crop).enhance(1.18)
        turf_mask = Image.new("L", turf_crop.size, 0)
        td = ImageDraw.Draw(turf_mask)
        for yy in range(turf_crop.height):
            alpha_v = min(235, int(255 * (yy / max(1, turf_crop.height * 0.28))))
            td.line([(0, yy), (turf_crop.width, yy)], fill=alpha_v)
        turf_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        turf_layer.paste(turf_crop, (inset, S - inset - turf_crop.height), turf_mask)
        bg_layer = Image.alpha_composite(bg_layer, turf_layer)

    # Glowing Golden-Emerald Fusion Rune Halo on the lawn!
    rune_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rune_layer)
    rx0, ry0, rx1, ry1 = int(S * 0.17), int(S * 0.67), int(S * 0.83), int(S * 0.86)
    rd.ellipse((rx0, ry0, rx1, ry1), fill=(48, 255, 126, 85), outline=(92, 255, 148, 240), width=14)
    rd.ellipse((rx0 + 44, ry0 + 18, rx1 - 44, ry1 - 18), fill=(255, 206, 56, 75), outline=(255, 228, 92, 255), width=12)
    rune_soft = rune_layer.filter(ImageFilter.GaussianBlur(14))
    bg_layer = Image.alpha_composite(bg_layer, rune_soft)
    bg_layer = Image.alpha_composite(bg_layer, rune_layer)

    # Heroic High-Resolution Flaming Cherry-Peashooter (融合火焰樱桃豌豆)!
    hi_pea = fit_box(render_reanim(store, "PeaShooter", ("anim_idle",), 0.22, ("anim_blink", "anim_sprout", "ground", "_ground"), canvas_logic=(260, 260), origin=(85, 85)), 1180)
    # Crimson-fiery tint on upper head + emerald stem vibrancy
    crimson_pea = tint_sprite(hi_pea, (1.42, 0.56, 0.48), (38, -8, -8), 1.32, 1.35)
    # Blend green stem at bottom with fiery crimson head on top
    stem_grad = Image.new("L", hi_pea.size, 0)
    sgd = ImageDraw.Draw(stem_grad)
    for yy in range(hi_pea.height):
        # top 62% is crimson-flame, bottom 38% transitions to lush PopCap emerald leaf base
        f_val = 255 if yy < hi_pea.height * 0.56 else max(0, int(255 * (1.0 - (yy - hi_pea.height * 0.56) / (hi_pea.height * 0.28))))
        sgd.line([(0, yy), (hi_pea.width, yy)], fill=f_val)
    hero_plant = Image.composite(crimson_pea, hi_pea, stem_grad)

    # Crown with roaring PopCap Torchwood flames + twin Cherry-Bomb fusion crests!
    if part_fire is not None:
        flame_crown = fit_box(part_fire, 640, bottom_align=False)
        hero_plant = overlay_part(hero_plant, flame_crown, 0.54, (0.46, 0.17), behind=True)
        hero_plant = overlay_part(hero_plant, flame_crown, 0.42, (0.36, 0.22), behind=False)
    hi_cherry = fit_box(render_reanim(store, "CherryBomb", ("anim_idle",), 0.25, ("ground", "_ground"), canvas_logic=(240, 240), origin=(80, 80)), 520, bottom_align=False)
    hero_plant = overlay_part(hero_plant, hi_cherry, 0.40, (0.34, 0.58), behind=False)
    hero_plant = add_outer_glow(hero_plant, (255, 138, 28), 22.0, 0.95)
    hero_plant = add_outer_glow(hero_plant, (255, 52, 36), 10.0, 0.85)

    # Place hero plant prominently centered-left facing right, erupting a blazing Fire-Cherry Pea!
    plant_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    plant_layer.alpha_composite(hero_plant, (int(S * 0.13), int(S * 0.19)))

    # Blazing Fire-Cherry Pea Projectile launching out of muzzle on right!
    hi_firepea = fit_box(render_reanim(store, "FirePea", ("anim_idle",), 0.35, canvas_logic=(180, 180), origin=(60, 60)), 520, bottom_align=False)
    if part_cherry is not None:
        cherry_core = fit_box(part_cherry, 340, bottom_align=False)
        hi_firepea = overlay_part(hi_firepea, cherry_core, 0.56, (0.64, 0.52), behind=False)
    hi_firepea = add_outer_glow(hi_firepea, (255, 212, 64), 20.0, 0.98)
    plant_layer.alpha_composite(hi_firepea, (int(S * 0.55), int(S * 0.31)))

    bg_layer = Image.alpha_composite(bg_layer, plant_layer)

    # Mask strictly to Apple squircle + crisp inner specular rim
    masked_sq = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    masked_sq.paste(bg_layer, (0, 0), sq_mask)
    rim = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(rim).rounded_rectangle(
        (inset + 3, inset + 3, S - inset - 3, S - inset - 3),
        radius=sq_r - 2, outline=(255, 224, 132, 165), width=8
    )
    icon_full = Image.alpha_composite(icon_canvas, masked_sq)
    icon_full = Image.alpha_composite(icon_full, rim)
    icon_1024 = icon_full.resize((1024, 1024), Image.Resampling.LANCZOS)

    (PROJECT_ROOT / "assets").mkdir(parents=True, exist_ok=True)
    icon_1024.save(OUT_MEDIA / "ui" / "icon_1024.png", optimize=True)
    icon_1024.save(PROJECT_ROOT / "assets" / "icon_1024.png", optimize=True)
    print("      Saved 1024x1024 Flaming Cherry-Pea AppIcon -> assets/icon_1024.png & FusionMedia/ui/icon_1024.png")


if __name__ == "__main__":
    import argparse
    ap = argparse.ArgumentParser(description="Read-only PopCap -> PvZ Fusion composite asset builder")
    ap.add_argument("--out-media", type=Path, default=None)
    ap.add_argument("--icon-out", type=Path, default=None)
    ns = ap.parse_args()
    if ns.out_media is not None:
        OUT_MEDIA = ns.out_media.resolve()
    build_all()
    if ns.icon_out is not None and ns.icon_out.resolve() != (PROJECT_ROOT / "assets" / "icon_1024.png").resolve():
        ns.icon_out.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(PROJECT_ROOT / "assets" / "icon_1024.png", ns.icon_out)
