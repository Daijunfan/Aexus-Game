#!/bin/zsh
set -euo pipefail
setopt null_glob

SCRIPT_DIR="${0:A:h}"
ROOT="${SCRIPT_DIR:h}"
APP_BUNDLE_NAME="Hobo Brawl.app"
DEST_APP="/Applications/$APP_BUNDLE_NAME"
CLI_DEST="$HOME/.local/bin/hobo-brawl"
DIST_DIR="$ROOT/dist"

echo "[1/6] Gently stopping any running HoboBrawlApp instance..."
pkill -TERM -x "HoboBrawlApp" 2>/dev/null || true
sleep 0.3

echo "[2/6] Cleaning previous installations and staging directories..."
rm -rf "$DEST_APP"
rm -rf "$HOME/Applications/"*Hobo*Brawl* 2>/dev/null || true
rm -f "$CLI_DEST"
rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR" "$HOME/.local/bin"

echo "[3/6] Compiling Swift 6 release binaries..."
cd "$ROOT"
swift build -c release

REL_APP_BIN="$ROOT/.build/release/HoboBrawlApp"
REL_CLI_BIN="$ROOT/.build/release/hobo-brawl"

echo "[4/6] Rendering multi-resolution Hobo Brawl AppIcon (16px..1024px) & container assets..."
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
"$REL_CLI_BIN" render-assets --out "$ROOT/assets"

echo "[5/6] Assembling /Applications/Hobo Brawl.app and ~/.local/bin/hobo-brawl..."
STAGE_APP="$DIST_DIR/$APP_BUNDLE_NAME"
mkdir -p "$STAGE_APP/Contents/MacOS" "$STAGE_APP/Contents/Resources"

cp "$REL_APP_BIN" "$STAGE_APP/Contents/MacOS/HoboBrawlApp"
chmod +x "$STAGE_APP/Contents/MacOS/HoboBrawlApp"
cp "$DIST_DIR/AppIcon.icns" "$STAGE_APP/Contents/Resources/AppIcon.icns"

cat > "$STAGE_APP/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Hobo Brawl</string>
    <key>CFBundleExecutable</key>
    <string>HoboBrawlApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.oldgames.hobobrawl</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Hobo Brawl</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>2008.1</string>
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

echo "[6/6] Running silent background self-test & full campaign verification (never launching GUI)..."
ls -la "$DEST_APP/Contents/MacOS/HoboBrawlApp"
ls -la "$CLI_DEST"
du -sh "$DEST_APP"
"$DEST_APP/Contents/MacOS/HoboBrawlApp" --self-test
"$CLI_DEST" verify-game
