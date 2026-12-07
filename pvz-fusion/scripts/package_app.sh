#!/bin/zsh
set -euo pipefail

# ==============================================================================
# PvZ Fusion — Native macOS arm64 Packager & Silent Installer
# Conforms strictly to /Users/djf/develop/CS/Aexus-Game/OLD_GAMES_SPEC.md (Tier A & B)
# ==============================================================================

SCRIPT_DIR="${0:A:h}"
ROOT="${SCRIPT_DIR:h}"
APP_NAME="PvZ Fusion"
APP_BUNDLE_NAME="PvZ Fusion.app"
APP_EXECUTABLE_NAME="PvZFusionApp"
DEST_APP="/Applications/PvZ Fusion.app"
CLI_DEST="$HOME/.local/bin/pvz-fusion"
BUNDLE_IDENTIFIER="com.oldgames.pvz-fusion"
LS_APP_CATEGORY="public.app-category.strategy-games"
TMP_WORK="$(mktemp -d /tmp/pvz-fusion-pkg.XXXXXX)"

cleanup_work() {
  rm -rf "$TMP_WORK" "$ROOT/dist" 2>/dev/null || true
}
trap cleanup_work EXIT

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"
export PVZ_FUSION_MUTE=1
export PVZ_FUSION_HEADLESS=1
export PYTHONDONTWRITEBYTECODE=1

echo "[1/6] Stopping any running PvZFusionApp instance gently..."
pkill -TERM -x "PvZFusionApp" 2>/dev/null || true
sleep 0.2

echo "[2/6] Ensuring PopCap-composite FusionMedia assets & staging directories..."
MEDIA_DIR="$ROOT/Sources/FusionAssets/Resources/FusionMedia"
mkdir -p "$ROOT/assets" "$HOME/.local/bin"
if [[ ! -f "$MEDIA_DIR/plants/ultimate_cherrizilla.png" || ! -f "$MEDIA_DIR/audio/plant2.m4a" ]]; then
  PYTHONDONTWRITEBYTECODE=1 /usr/bin/python3 "$ROOT/scripts/build_fusion_assets.py" \
    --out-media "$MEDIA_DIR" \
    --icon-out "$ROOT/assets/icon_1024.png"
fi

echo "[3/6] Compiling Swift 6 release binaries (arm64)..."
cd "$ROOT"
swift build -c release

REL_APP_BIN="$ROOT/.build/release/PvZFusionApp"
REL_CLI_BIN="$ROOT/.build/release/pvz-fusion"

echo "[4/6] Rendering 1024x1024 Flaming Cherry-Pea AppIcon & compiling 10-slot AppIcon.icns..."
ICONSET="$TMP_WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
BASE_PNG="$ROOT/assets/icon_1024.png"
if [[ ! -f "$BASE_PNG" ]]; then
  PVZ_FUSION_MEDIA_DIR="$MEDIA_DIR" "$REL_CLI_BIN" render-icon --out "$BASE_PNG" --size 1024
fi

sips -z 16 16     "$BASE_PNG" --out "$ICONSET/icon_16x16.png"      >/dev/null
sips -z 32 32     "$BASE_PNG" --out "$ICONSET/icon_16x16@2x.png"   >/dev/null
sips -z 32 32     "$BASE_PNG" --out "$ICONSET/icon_32x32.png"      >/dev/null
sips -z 64 64     "$BASE_PNG" --out "$ICONSET/icon_32x32@2x.png"   >/dev/null
sips -z 128 128   "$BASE_PNG" --out "$ICONSET/icon_128x128.png"    >/dev/null
sips -z 256 256   "$BASE_PNG" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
sips -z 256 256   "$BASE_PNG" --out "$ICONSET/icon_256x256.png"    >/dev/null
sips -z 512 512   "$BASE_PNG" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
sips -z 512 512   "$BASE_PNG" --out "$ICONSET/icon_512x512.png"    >/dev/null
cp -f "$BASE_PNG" "$ICONSET/icon_512x512@2x.png"

iconutil -c icns "$ICONSET" -o "$TMP_WORK/AppIcon.icns"

echo "[5/6] Assembling /Applications/PvZ Fusion.app & ~/.local/bin/pvz-fusion..."
STAGE_APP="$TMP_WORK/$APP_BUNDLE_NAME"
mkdir -p "$STAGE_APP/Contents/MacOS" "$STAGE_APP/Contents/Resources"

cp -f "$REL_APP_BIN" "$STAGE_APP/Contents/MacOS/$APP_EXECUTABLE_NAME"
chmod 755 "$STAGE_APP/Contents/MacOS/$APP_EXECUTABLE_NAME"
strip -x "$STAGE_APP/Contents/MacOS/$APP_EXECUTABLE_NAME" 2>/dev/null || true

cp -f "$TMP_WORK/AppIcon.icns" "$STAGE_APP/Contents/Resources/AppIcon.icns"
cp -f "$BASE_PNG" "$STAGE_APP/Contents/Resources/icon_1024.png"
ditto "$MEDIA_DIR" "$STAGE_APP/Contents/Resources/FusionMedia"

cat > "$STAGE_APP/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>PvZ Fusion</string>
    <key>CFBundleExecutable</key>
    <string>PvZFusionApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.oldgames.pvz-fusion</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>PvZ Fusion</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>100</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.strategy-games</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

plutil -lint "$STAGE_APP/Contents/Info.plist" >/dev/null
printf 'APPL????' > "$STAGE_APP/Contents/PkgInfo"

xattr -cr "$STAGE_APP" 2>/dev/null || true
codesign --force --sign - --timestamp=none "$STAGE_APP/Contents/MacOS/$APP_EXECUTABLE_NAME"
codesign --force --sign - --timestamp=none "$STAGE_APP"
codesign --verify --deep --strict "$STAGE_APP"

TMP_DEST="${DEST_APP}.staging.$$"
rm -rf "$TMP_DEST"
ditto "$STAGE_APP" "$TMP_DEST"
rm -rf "$DEST_APP"
mv "$TMP_DEST" "$DEST_APP"
xattr -cr "$DEST_APP" 2>/dev/null || true
codesign --verify --deep --strict "$DEST_APP"

# Remove existing CLI first to prevent Apple Silicon arm64 vnode signature cache SIGKILL
rm -f "$CLI_DEST"
cp -f "$REL_CLI_BIN" "$CLI_DEST"
chmod 755 "$CLI_DEST"
strip -x "$CLI_DEST" 2>/dev/null || true
xattr -cr "$CLI_DEST" 2>/dev/null || true
codesign --force --sign - --timestamp=none "$CLI_DEST"
codesign --verify --strict "$CLI_DEST"

# Auto-clean multi-hundred-MB SwiftPM .build cache unless KEEP_BUILD_CACHE=1 is requested
if [[ "${KEEP_BUILD_CACHE:-0}" != "1" ]]; then
  rm -rf "$ROOT/.build" "$ROOT/build" "$ROOT/dist"
fi

echo "[6/6] Silent detached verification from /tmp (zero .build dependency)..."
(
  cd /tmp
  "$DEST_APP/Contents/MacOS/$APP_EXECUTABLE_NAME" --self-test
  "$CLI_DEST" --self-test
)
