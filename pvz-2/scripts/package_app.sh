#!/bin/zsh
set -euo pipefail
setopt null_glob

SCRIPT_DIR="${0:A:h}"
ROOT="${SCRIPT_DIR:h}"
APP_BUNDLE_NAME="Plants vs. Zombies 2.app"
DEST_APP="/Applications/$APP_BUNDLE_NAME"
CLI_DEST="$HOME/.local/bin/pvz2"
DIST_DIR="$ROOT/dist"

echo "[1/6] Gently stopping any running PlantsVsZombies2App instance..."
pkill -TERM -x "PlantsVsZombies2App" 2>/dev/null || true
sleep 0.2

echo "[2/6] Cleaning previous installations and staging directories..."
rm -rf "$DEST_APP"
rm -f "$CLI_DEST"
rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR" "$HOME/.local/bin"

echo "[3/6] Compiling Swift 6 release binaries..."
cd "$ROOT"
swift build -c release

REL_APP_BIN="$ROOT/.build/release/PlantsVsZombies2App"
REL_CLI_BIN="$ROOT/.build/release/pvz2"

echo "[4/6] Rendering multi-resolution Time-Travel AppIcon (16px..1024px) and compiling AppIcon.icns..."
ICONSET="$DIST_DIR/AppIcon.iconset"
mkdir -p "$ICONSET"
"$REL_CLI_BIN" render-icon --out "$ICONSET/icon_16x16.png"      --size 16
"$REL_CLI_BIN" render-icon --out "$ICONSET/icon_16x16@2x.png"   --size 32
cp "$ICONSET/icon_16x16@2x.png" "$ICONSET/icon_32x32.png"
"$REL_CLI_BIN" render-icon --out "$ICONSET/icon_32x32@2x.png"   --size 64
"$REL_CLI_BIN" render-icon --out "$ICONSET/icon_128x128.png"    --size 128
"$REL_CLI_BIN" render-icon --out "$ICONSET/icon_128x128@2x.png" --size 256
cp "$ICONSET/icon_128x128@2x.png" "$ICONSET/icon_256x256.png"
"$REL_CLI_BIN" render-icon --out "$ICONSET/icon_256x256@2x.png" --size 512
cp "$ICONSET/icon_256x256@2x.png" "$ICONSET/icon_512x512.png"
"$REL_CLI_BIN" render-icon --out "$ICONSET/icon_512x512@2x.png" --size 1024

iconutil -c icns "$ICONSET" -o "$DIST_DIR/AppIcon.icns"

echo "[5/6] Assembling /Applications/Plants vs. Zombies 2.app and ~/.local/bin/pvz2..."
STAGE_APP="$DIST_DIR/$APP_BUNDLE_NAME"
mkdir -p "$STAGE_APP/Contents/MacOS" "$STAGE_APP/Contents/Resources"

cp "$REL_APP_BIN" "$STAGE_APP/Contents/MacOS/PlantsVsZombies2App"
chmod +x "$STAGE_APP/Contents/MacOS/PlantsVsZombies2App"
cp "$DIST_DIR/AppIcon.icns" "$STAGE_APP/Contents/Resources/AppIcon.icns"

cat > "$STAGE_APP/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>Plants vs. Zombies 2</string>
    <key>CFBundleExecutable</key>
    <string>PlantsVsZombies2App</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.oldgames.pvz2</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Plants vs. Zombies 2</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.0.0</string>
    <key>CFBundleVersion</key>
    <string>2013.2</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.strategy-games</string>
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

echo "[6/6] Running silent background self-test & 6-Era campaign verification (never launching GUI)..."
ls -la "$DEST_APP/Contents/MacOS/PlantsVsZombies2App"
ls -la "$CLI_DEST"
"$DEST_APP/Contents/MacOS/PlantsVsZombies2App" --self-test
"$CLI_DEST" verify-campaign
