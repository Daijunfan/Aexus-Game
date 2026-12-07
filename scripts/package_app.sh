#!/bin/zsh
set -euo pipefail
setopt null_glob

SCRIPT_DIR="${0:A:h}"
ROOT="${SCRIPT_DIR:h}"
APP_NAME="Super Mario Bros.app"
DEST_APP="/Applications/$APP_NAME"
CLI_DEST="$HOME/.local/bin/super-mario"
DIST_DIR="$ROOT/dist"

echo "[1/6] Stopping any running SuperMarioApp instance gently..."
pkill -TERM -x "SuperMarioApp" 2>/dev/null || true
sleep 0.3

echo "[2/6] Removing previous installations and staging directories..."
rm -rf "$DEST_APP"
rm -rf "$HOME/Applications/"*"Super Mario"* 2>/dev/null || true
rm -f "$CLI_DEST"
rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR" "$HOME/.local/bin"

echo "[3/6] Compiling Swift 6 release binaries..."
cd "$ROOT"
swift build -c release

REL_APP_BIN="$ROOT/.build/release/SuperMarioApp"
REL_CLI_BIN="$ROOT/.build/release/super-mario"

echo "[4/6] Rendering 1024x1024 pixel-art AppIcon and compiling AppIcon.icns..."
ICONSET="$DIST_DIR/AppIcon.iconset"
mkdir -p "$ICONSET"
BASE_PNG="$DIST_DIR/icon_1024.png"
"$REL_CLI_BIN" render-icon --out "$BASE_PNG" --size 1024

sips -z 16 16     "$BASE_PNG" --out "$ICONSET/icon_16x16.png" >/dev/null
sips -z 32 32     "$BASE_PNG" --out "$ICONSET/icon_16x16@2x.png" >/dev/null
sips -z 32 32     "$BASE_PNG" --out "$ICONSET/icon_32x32.png" >/dev/null
sips -z 64 64     "$BASE_PNG" --out "$ICONSET/icon_32x32@2x.png" >/dev/null
sips -z 128 128   "$BASE_PNG" --out "$ICONSET/icon_128x128.png" >/dev/null
sips -z 256 256   "$BASE_PNG" --out "$ICONSET/icon_128x128@2x.png" >/dev/null
sips -z 256 256   "$BASE_PNG" --out "$ICONSET/icon_256x256.png" >/dev/null
sips -z 512 512   "$BASE_PNG" --out "$ICONSET/icon_256x256@2x.png" >/dev/null
sips -z 512 512   "$BASE_PNG" --out "$ICONSET/icon_512x512.png" >/dev/null
cp "$BASE_PNG" "$ICONSET/icon_512x512@2x.png"

iconutil -c icns "$ICONSET" -o "$DIST_DIR/AppIcon.icns"

echo "[5/6] Assembling /Applications/Super Mario Bros.app and ~/.local/bin/super-mario..."
STAGE_APP="$DIST_DIR/$APP_NAME"
mkdir -p "$STAGE_APP/Contents/MacOS" "$STAGE_APP/Contents/Resources"

cp "$REL_APP_BIN" "$STAGE_APP/Contents/MacOS/SuperMarioApp"
chmod +x "$STAGE_APP/Contents/MacOS/SuperMarioApp"
cp "$DIST_DIR/AppIcon.icns" "$STAGE_APP/Contents/Resources/AppIcon.icns"
rsync -a --delete --exclude '.DS_Store' "$ROOT/OriginalPlayer/" "$STAGE_APP/Contents/Resources/OriginalPlayer/"

cat > "$STAGE_APP/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>Super Mario Bros.</string>
    <key>CFBundleExecutable</key>
    <string>SuperMarioApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.oldgames.supermariobros</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Super Mario Bros.</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.0.0</string>
    <key>CFBundleVersion</key>
    <string>1985.2</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.action-games</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

echo -n "APPL????" > "$STAGE_APP/Contents/PkgInfo"

codesign --force --deep --sign - "$STAGE_APP"
mv "$STAGE_APP" "$DEST_APP"

cp "$REL_CLI_BIN" "$CLI_DEST"
chmod +x "$CLI_DEST"
codesign --force --sign - "$CLI_DEST"

rm -rf "$DIST_DIR"

echo "[6/6] Silent background verification..."
MARIO_SILENT=1 MARIO_COMBAT_SILENT=1 "$DEST_APP/Contents/MacOS/SuperMarioApp" --self-test
"$CLI_DEST" verify-levels >/dev/null
"$CLI_DEST" verify-trainer >/dev/null
"$CLI_DEST" verify-combat >/dev/null
du -sh "$DEST_APP"
