#!/bin/zsh
set -euo pipefail
setopt null_glob

SCRIPT_DIR="${0:A:h}"
ROOT="${SCRIPT_DIR:h}"
APP_NAME="Old Games.app"
DEST_APP="/Applications/$APP_NAME"
CLI_DEST="$HOME/.local/bin/old-games"
DIST_DIR="$ROOT/dist"

echo "[1/6] Preparing clean release staging..."
rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR" "$HOME/.local/bin"

echo "[2/6] Building Swift 6 release products..."
cd "$ROOT"
swift build -c release

REL_APP_BIN="$ROOT/.build/release/OldGamesApp"
REL_CLI_BIN="$ROOT/.build/release/old-games"

echo "[3/6] Rendering 1024x1024 flagship AppIcon and compiling 10-size AppIcon.icns..."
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

echo "[4/6] Assembling /Applications/Old Games.app and ~/.local/bin/old-games..."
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
    <string>zh_CN</string>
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
    <string>0</string>
    <key>CFBundleVersion</key>
    <string>0</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.games</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

# Use the release CLI as the single source of version and build metadata.
version_json="$("$REL_CLI_BIN" version --json)"
for pair in "CFBundleShortVersionString version" "CFBundleVersion build"; do
    plist_key="${pair%% *}"
    json_key="${pair##* }"
    value="$(print -r -- "$version_json" | plutil -extract "$json_key" raw -o - -)"
    plutil -replace "$plist_key" -string "$value" "$STAGE_APP/Contents/Info.plist"
done

echo -n "APPL????" > "$STAGE_APP/Contents/PkgInfo"

codesign --force --deep --sign - "$STAGE_APP"
codesign --verify --strict "$STAGE_APP"
"$STAGE_APP/Contents/MacOS/OldGamesApp" --self-test >/dev/null

STAGE_CLI="$DIST_DIR/old-games"
cp "$REL_CLI_BIN" "$STAGE_CLI"
chmod +x "$STAGE_CLI"
codesign --force --sign - "$STAGE_CLI"
codesign --verify --strict "$STAGE_CLI"

echo "[5/6] Politely quitting old OldGamesApp and installing unique latest bundle..."
# Stage and verify both products before disturbing the running copy.
[[ ! -d "$CLI_DEST" ]]
/usr/bin/swift - "$DEST_APP" <<'SWIFT'
import AppKit
let url = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
let old = NSRunningApplication.runningApplications(withBundleIdentifier: "com.oldgames.hub")
    .filter { $0.bundleURL?.standardizedFileURL == url }
for app in old { _ = app.terminate() }
let deadline = Date().addingTimeInterval(10)
while old.contains(where: { !$0.isTerminated }), Date() < deadline {
    RunLoop.current.run(until: Date().addingTimeInterval(0.1))
}
if old.contains(where: { !$0.isTerminated }) {
    FileHandle.standardError.write(Data("Old Games is still running. Installation deferred.\n".utf8))
    exit(1)
}
SWIFT

old_app="$DIST_DIR/previous.app"
old_cli="$DIST_DIR/previous-cli"
new_app=0
new_cli=0
rollback() {
    local result=$?
    if (( result != 0 )); then
        (( new_cli == 0 )) || rm -f "$CLI_DEST"
        (( new_app == 0 )) || rm -rf "$DEST_APP"
        [[ ! -e "$old_app" ]] || mv "$old_app" "$DEST_APP"
        [[ ! -e "$old_cli" ]] || mv "$old_cli" "$CLI_DEST"
    fi
    return $result
}
trap rollback EXIT
[[ ! -e "$DEST_APP" ]] || mv "$DEST_APP" "$old_app"
[[ ! -e "$CLI_DEST" && ! -L "$CLI_DEST" ]] || mv "$CLI_DEST" "$old_cli"
mv "$STAGE_APP" "$DEST_APP"
new_app=1
mv "$STAGE_CLI" "$CLI_DEST"
new_cli=1

echo "[6/6] Running silent headless verification..."
codesign --verify --deep --strict "$DEST_APP"
codesign --verify --strict "$CLI_DEST"
ls -la "$DEST_APP/Contents/MacOS/OldGamesApp"
ls -la "$DEST_APP/Contents/Resources/AppIcon.icns"
ls -la "$CLI_DEST"
du -sh "$DEST_APP"
"$DEST_APP/Contents/MacOS/OldGamesApp" --self-test >/dev/null
"$CLI_DEST" doctor --json >/dev/null

"$CLI_DEST" list --json | /usr/bin/python3 -c '
import json, sys
payload = json.load(sys.stdin)
games = payload["games"]
ids = [g["id"] for g in games]
assert len(ids) == len(set(ids)), "Duplicate game IDs detected"
assert not any(gid.startswith("pack") for gid in ids), f"Legacy pack IDs detected: {ids}"
required = {"super-mario", "fireboy-watergirl", "pirate-legion-treasure", "hobo-brawl", "plants-vs-zombies", "tank-classics"}
assert required <= set(ids), f"Missing required curated games: {required - set(ids)}"
print(f"Verified clean boutique catalog: {len(ids)} standalone games, 0 legacy cartridges")
'

trap - EXIT
rm -rf "$DIST_DIR"
