#!/bin/zsh
set -euo pipefail
setopt null_glob

SCRIPT_DIR="${0:A:h}"
ROOT="${SCRIPT_DIR:h}"
APP_NAME="Old Games.app"
DEST_APP="/Applications/$APP_NAME"
CLI_DEST="$HOME/.local/bin/old-games"
DIST_DIR="$ROOT/dist"

echo "[1/6] Preparing release staging..."
mkdir -p "$DIST_DIR" "$HOME/.local/bin"
echo "[2/6] Building both Swift 6 release products..."
cd "$ROOT"
swift build -c release

REL_APP_BIN="$ROOT/.build/release/OldGamesApp"
REL_CLI_BIN="$ROOT/.build/release/old-games"

echo "[4/6] Rendering 1024x1024 flagship AppIcon and compiling 10-size AppIcon.icns..."
BASE_PNG="$DIST_DIR/icon_1024.png"
ICNS_OUT="$DIST_DIR/AppIcon.icns"
"$REL_CLI_BIN" render-icon --out "$BASE_PNG" --size 1024 --icns "$ICNS_OUT"

if [[ ! -f "$ICNS_OUT" ]]; then
    ICONSET="$DIST_DIR/AppIcon.iconset"
    mkdir -p "$ICONSET"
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
    iconutil -c icns "$ICONSET" -o "$ICNS_OUT"
fi

echo "[5/6] Assembling /Applications/Old Games.app and ~/.local/bin/old-games..."
STAGE_APP="$DIST_DIR/$APP_NAME"
rm -rf "$STAGE_APP"
mkdir -p "$STAGE_APP/Contents/MacOS" "$STAGE_APP/Contents/Resources"

cp "$REL_APP_BIN" "$STAGE_APP/Contents/MacOS/OldGamesApp"
chmod +x "$STAGE_APP/Contents/MacOS/OldGamesApp"
cp "$ICNS_OUT" "$STAGE_APP/Contents/Resources/AppIcon.icns"

cat > "$STAGE_APP/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Old Games</string>
    <key>CFBundleExecutable</key>
    <string>OldGamesApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.oldgames.hub</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Old Games</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.0.0</string>
    <key>CFBundleVersion</key>
    <string>2026.12</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.games</string>
    <key>CFBundleURLTypes</key>
    <array><dict><key>CFBundleURLName</key><string>com.oldgames.play</string>
    <key>CFBundleURLSchemes</key><array><string>oldgames</string></array></dict></array>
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
codesign --verify --strict "$STAGE_APP"
"$STAGE_APP/Contents/MacOS/OldGamesApp" --self-test >/dev/null
STAGE_CLI="$DIST_DIR/old-games"
cp "$REL_CLI_BIN" "$STAGE_CLI"
chmod +x "$STAGE_CLI"
codesign --force --sign - "$STAGE_CLI"
codesign --verify --strict "$STAGE_CLI"

# Keep the previous working pair through the installed health checks.
if pgrep -x OldGamesApp >/dev/null; then
    /usr/bin/swift -e 'import AppKit
    for app in NSRunningApplication.runningApplications(withBundleIdentifier:"com.oldgames.hub") { _ = app.terminate() }'
    for attempt in {1..50}; do pgrep -x OldGamesApp >/dev/null || break; sleep 0.1; done
    if pgrep -x OldGamesApp >/dev/null; then echo "Old Games is still running" >&2; exit 1; fi
fi
backup="$(mktemp -d "$DIST_DIR/previous.XXXXXX")"
had_app=0
had_cli=0
installed_app=0
installed_cli=0
rollback() {
    if [[ "$installed_app" = 1 ]]; then rm -rf "$DEST_APP"; fi
    if [[ "$installed_cli" = 1 ]]; then rm -f "$CLI_DEST"; fi
    if [[ "$had_app" = 1 ]]; then mv "$backup/Old Games.app" "$DEST_APP"; fi
    if [[ "$had_cli" = 1 ]]; then mv "$backup/old-games" "$CLI_DEST"; fi
}
trap 'rollback' ZERR
if [[ -e "$DEST_APP" ]]; then mv "$DEST_APP" "$backup/Old Games.app"; had_app=1; fi
if [[ -e "$CLI_DEST" || -L "$CLI_DEST" ]]; then mv "$CLI_DEST" "$backup/old-games"; had_cli=1; fi
mv "$STAGE_APP" "$DEST_APP"
installed_app=1
mv "$STAGE_CLI" "$CLI_DEST"
installed_cli=1

echo "[6/6] Running silent headless verification..."
ls -la "$DEST_APP/Contents/MacOS/OldGamesApp"
ls -la "$DEST_APP/Contents/Resources/AppIcon.icns"
ls -la "$CLI_DEST"
du -sh "$DEST_APP"
"$DEST_APP/Contents/MacOS/OldGamesApp" --self-test
"$CLI_DEST" doctor --json

"$CLI_DEST" list --json | /usr/bin/python3 -c '
import json, sys
games = json.load(sys.stdin)["games"]
ids = [game["id"] for game in games]
expected = {f"pack{p:02}-{i:02}" for p in range(1,21) for i in range(1,16)}
required = {"super-mario","fireboy-watergirl","pirate-legion-treasure","hobo-brawl"}
assert len(ids) == len(set(ids))
assert expected == {game_id for game_id in ids if game_id.startswith("pack")}
assert required <= set(ids), required-set(ids)
print("Installed catalog verified:", len(ids))
'
trap - ZERR
rm -rf "$backup"
