#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_BUNDLE_NAME="PvZ Hybrid.app"
DEST_APP="/Applications/$APP_BUNDLE_NAME"
CLI_DEST="$HOME/.local/bin/pvz-hybrid"
BUNDLE_ID="com.oldgames.pvz-hybrid"
VERSION="1.0.0"
WORK_TMP="/tmp/pvz_hybrid_pkg_$$"
ORIG_PAK="/Users/djf/develop/CS/Aexus-Game/plants-vs-zombies/assets_orig/main.pak"

cleanup() {
  rm -rf "$WORK_TMP"
}
trap cleanup EXIT

mkdir -p "$WORK_TMP" "$HOME/.local/bin"

echo "[1/6] Compiling Release arm64 binaries (Swift 6)..."
cd "$REPO_DIR"
swift build -c release

APP_STAGING="$WORK_TMP/$APP_BUNDLE_NAME"
mkdir -p "$APP_STAGING/Contents/MacOS" "$APP_STAGING/Contents/Resources/Audio"

cp "$REPO_DIR/.build/release/PvZHybrid" "$APP_STAGING/Contents/MacOS/PvZHybrid"
chmod +x "$APP_STAGING/Contents/MacOS/PvZHybrid"

echo "[2/6] Building standalone curated PopCap visual archive (strictly read-only source)..."
if [[ -f "$ORIG_PAK" ]]; then
  python3 - "$ORIG_PAK" "$APP_STAGING/Contents/Resources/hybrid_visuals.pak" "$WORK_TMP/raw_audio" << 'PYEOF'
import os, struct, sys

src_pak, dst_pak, audio_dir = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(audio_dir, exist_ok=True)

with open(src_pak, 'rb') as f:
    raw = bytearray(f.read())
for i in range(len(raw)):
    raw[i] ^= 0xF7

pos = 8
entries = []
while pos < len(raw):
    flag = raw[pos]; pos += 1
    if flag != 0: break
    nlen = raw[pos]; pos += 1
    name = raw[pos:pos+nlen].decode('latin1')
    pos += nlen
    size, ftime = struct.unpack_from('<IQ', raw, pos)
    pos += 12
    entries.append((name, size, ftime))

data_pos = pos
kept_visuals = []
wanted_sfx = {
    'plant.ogg': 'sfx_plant',
    'shovel.ogg': 'sfx_shovel',
    'points.ogg': 'sfx_points',
    'coin.ogg': 'sfx_coin',
    'chime.ogg': 'sfx_chime',
    'splat.ogg': 'sfx_splat',
    'firepea.ogg': 'sfx_firepea',
    'frozen.ogg': 'sfx_frozen',
    'melonimpact.ogg': 'sfx_melonimpact',
    'cherrybomb.ogg': 'sfx_cherrybomb',
    'doomshroom.ogg': 'sfx_doomshroom',
    'coblaunch.ogg': 'sfx_coblaunch',
    'mindcontrolled.ogg': 'sfx_mindcontrolled',
    'prize.ogg': 'sfx_prize',
    'chomp.ogg': 'sfx_chomp',
    'magnetshroom.ogg': 'sfx_magnetshroom',
    'hugewave.ogg': 'sfx_hugewave',
    'finalwave.ogg': 'sfx_finalwave',
    'gargantuar_thump.ogg': 'sfx_gargantuar_thump',
    'zamboni.ogg': 'sfx_zamboni',
    'lawnmower.ogg': 'sfx_lawnmower',
    'winmusic.ogg': 'sfx_winmusic',
    'losemusic.ogg': 'sfx_losemusic',
    'buttonclick.ogg': 'sfx_buttonclick',
    'buzzer.ogg': 'sfx_buzzer',
    'mainmusic.mo3': 'mainmusic.mo3',
}

for name, size, ftime in entries:
    blob = bytes(raw[data_pos:data_pos+size])
    data_pos += size
    norm = name.replace('\\', '/').lower()
    base = norm.rsplit('/', 1)[-1]

    if norm.startswith('sounds/') and base in wanted_sfx:
        out_name = wanted_sfx[base]
        if not out_name.endswith('.mo3'):
            out_name += '.ogg'
        with open(os.path.join(audio_dir, out_name), 'wb') as af:
            af.write(blob)
        continue

    if norm.startswith('reanim/') and (norm.endswith('.png') or norm.endswith('.jpg') or norm.endswith('.reanim')):
        if not base.startswith('credits_') and not base.startswith('treeofwisdom'):
            kept_visuals.append((name, blob, ftime))
    elif norm.startswith('images/') and (norm.endswith('.png') or norm.endswith('.jpg')):
        if not base.startswith('acheesements') and not base.startswith('zombatar') and not base.startswith('credits_'):
            kept_visuals.append((name, blob, ftime))

out = bytearray()
out += struct.pack('<II', 0xBAC04AC0, 0)
for name, blob, ftime in kept_visuals:
    nb = name.encode('latin1')
    out.append(0)
    out.append(len(nb))
    out += nb
    out += struct.pack('<IQ', len(blob), ftime)
out.append(0x80)
for _, blob, _ in kept_visuals:
    out += blob

with open(dst_pak, 'wb') as wf:
    wf.write(out)
PYEOF
elif [[ -f "$DEST_APP/Contents/Resources/hybrid_visuals.pak" ]]; then
  cp "$DEST_APP/Contents/Resources/hybrid_visuals.pak" "$APP_STAGING/Contents/Resources/hybrid_visuals.pak"
fi

echo "[3/6] Encoding authentic PopCap dynamic music & SFX for AVAudioEngine..."
if [[ -d "$WORK_TMP/raw_audio" ]]; then
  for ogg in "$WORK_TMP/raw_audio"/sfx_*.ogg; do
    [[ -e "$ogg" ]] || continue
    stem="$(basename "$ogg" .ogg)"
    ffmpeg -y -loglevel error -i "$ogg" -c:a aac -b:a 96k "$APP_STAGING/Contents/Resources/Audio/${stem}.m4a"
  done

  if [[ -f "$WORK_TMP/raw_audio/mainmusic.mo3" && -f "/opt/homebrew/lib/libopenmpt.dylib" ]]; then
    python3 - "$WORK_TMP/raw_audio/mainmusic.mo3" "$WORK_TMP/raw_audio" << 'MPTEOF'
import ctypes, os, sys, wave

mo3_path, out_dir = sys.argv[1], sys.argv[2]
lib = ctypes.CDLL('/opt/homebrew/lib/libopenmpt.dylib')

lib.openmpt_module_create_from_memory.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
lib.openmpt_module_create_from_memory.restype = ctypes.c_void_p
lib.openmpt_module_destroy.argtypes = [ctypes.c_void_p]
lib.openmpt_module_set_position_order_row.argtypes = [ctypes.c_void_p, ctypes.c_int32, ctypes.c_int32]
lib.openmpt_module_set_position_order_row.restype = ctypes.c_double
lib.openmpt_module_read_interleaved_stereo.argtypes = [ctypes.c_void_p, ctypes.c_int32, ctypes.c_size_t, ctypes.POINTER(ctypes.c_int16)]
lib.openmpt_module_read_interleaved_stereo.restype = ctypes.c_size_t

with open(mo3_path, 'rb') as f:
    mo3_bytes = f.read()

buf = ctypes.create_string_buffer(mo3_bytes, len(mo3_bytes))
tracks = [
    ('bgm_title', 0x98, 36),
    ('bgm_day', 0x00, 44),
    ('bgm_night', 0x30, 44),
    ('bgm_pool', 0x5E, 44),
    ('bgm_fog', 0x7D, 42),
    ('bgm_roof', 0xB8, 44),
    ('bgm_challenge', 0xD4, 42),
    ('bgm_blindbox', 0xA6, 42),
    ('bgm_boss', 0x9E, 44),
]

sr = 44100
chunk_frames = 4096
pcm_chunk = (ctypes.c_int16 * (chunk_frames * 2))()

for name, order, dur_sec in tracks:
    mod = lib.openmpt_module_create_from_memory(buf, len(mo3_bytes), None, None, None)
    if not mod:
        continue
    lib.openmpt_module_set_position_order_row(mod, order, 0)
    wav_path = os.path.join(out_dir, f"{name}.wav")
    with wave.open(wav_path, 'wb') as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        remaining = sr * dur_sec
        while remaining > 0:
            ask = min(chunk_frames, remaining)
            got = lib.openmpt_module_read_interleaved_stereo(mod, sr, ask, pcm_chunk)
            if got == 0:
                break
            wf.writeframes(ctypes.string_at(pcm_chunk, got * 4))
            remaining -= got
    lib.openmpt_module_destroy(mod)
MPTEOF

    for wav in "$WORK_TMP/raw_audio"/bgm_*.wav; do
      [[ -e "$wav" ]] || continue
      stem="$(basename "$wav" .wav)"
      afconvert -f m4af -d aac -b 112000 "$wav" "$APP_STAGING/Contents/Resources/Audio/${stem}.m4a"
    done
  fi
elif [[ -d "$DEST_APP/Contents/Resources/Audio" ]]; then
  cp -R "$DEST_APP/Contents/Resources/Audio/." "$APP_STAGING/Contents/Resources/Audio/"
fi

echo "[4/6] Rendering 10-size native AppIcon.icns and @2x showcase screenshots..."
ICONSET="$WORK_TMP/AppIcon.iconset"
mkdir -p "$ICONSET"
MASTER_ICON="$WORK_TMP/icon_1024.png"
export PVZ_HYBRID_PAK_PATH="$APP_STAGING/Contents/Resources/hybrid_visuals.pak"
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$MASTER_ICON" --size 1024 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$ICONSET/icon_16x16.png" --size 16 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$ICONSET/icon_16x16@2x.png" --size 32 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$ICONSET/icon_32x32.png" --size 32 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$ICONSET/icon_32x32@2x.png" --size 64 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$ICONSET/icon_128x128.png" --size 128 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$ICONSET/icon_128x128@2x.png" --size 256 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$ICONSET/icon_256x256.png" --size 256 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$ICONSET/icon_256x256@2x.png" --size 512 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" render-icon --out "$ICONSET/icon_512x512.png" --size 512 >/dev/null
cp "$MASTER_ICON" "$ICONSET/icon_512x512@2x.png"
iconutil -c icns "$ICONSET" -o "$APP_STAGING/Contents/Resources/AppIcon.icns"

mkdir -p "$REPO_DIR/assets"
cp "$MASTER_ICON" "$REPO_DIR/assets/icon.png"
SHOT_TMP="$WORK_TMP/shots"
mkdir -p "$SHOT_TMP"
"$REPO_DIR/.build/release/pvz-hybrid" snapshot --scene title --out "$SHOT_TMP/cover.png" --scale 2 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" snapshot --scene pool --out "$SHOT_TMP/hero.png" --scale 2 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" snapshot --scene day --out "$SHOT_TMP/shot1.png" --scale 2 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" snapshot --scene almanac --out "$SHOT_TMP/shot2.png" --scale 2 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" snapshot --scene blindbox --out "$SHOT_TMP/shot3.png" --scale 2 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" snapshot --scene boss --out "$SHOT_TMP/shot4.png" --scale 2 >/dev/null
"$REPO_DIR/.build/release/pvz-hybrid" snapshot --scene trainer --out "$SHOT_TMP/shot5.png" --scale 2 >/dev/null

for f in "$SHOT_TMP"/*.png; do
  cp "$f" "$REPO_DIR/assets/$(basename "$f")"
done

cat > "$APP_STAGING/Contents/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>PvZ Hybrid</string>
    <key>CFBundleExecutable</key>
    <string>PvZHybrid</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>PvZ Hybrid</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>2026.12</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.strategy-games</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

echo "[5/6] Signing and installing /Applications/PvZ Hybrid.app and ~/.local/bin/pvz-hybrid..."
pkill -x "PvZHybrid" 2>/dev/null || true
rm -rf "$DEST_APP"
mv "$APP_STAGING" "$DEST_APP"
codesign --force --deep --sign - "$DEST_APP"

cp "$REPO_DIR/.build/release/pvz-hybrid" "$CLI_DEST"
chmod +x "$CLI_DEST"
codesign --force --sign - "$CLI_DEST"

echo "[6/6] Running silent headless --self-test & audio verification..."
"$DEST_APP/Contents/MacOS/PvZHybrid" --self-test
"$CLI_DEST" audio-check
echo "PACKAGE_OK: Installed '$DEST_APP' and '$CLI_DEST'"
