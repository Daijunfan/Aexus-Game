#!/bin/zsh
set -euo pipefail
ROOT="${0:A:h:h}"
APP_NAME="Mini Warriors.app"
DEST_APP="/Applications/$APP_NAME"
CLI_DEST="$HOME/.local/bin/mini-warriors"
cd "$ROOT"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/MiniWarriorsApp"
STAGE="$(mktemp -d "/Applications/.mini-warriors.XXXXXX")"
mkdir -p "${CLI_DEST:h}"
CLI_STAGE="$(mktemp -d "${CLI_DEST:h}/.mini-warriors.XXXXXX")"
app_swapped=0
cli_swapped=0
finish() {
    local rc=$?
    if (( rc != 0 )); then
        if (( app_swapped )); then rm -rf "$DEST_APP"; fi
        if [[ -e "$STAGE/previous.app" ]]; then mv "$STAGE/previous.app" "$DEST_APP"; fi
        if (( cli_swapped )); then rm -f "$CLI_DEST"; fi
        if [[ -e "$CLI_STAGE/previous" ]]; then mv "$CLI_STAGE/previous" "$CLI_DEST"; fi
    fi
    rm -rf "$STAGE" "$CLI_STAGE"
}
trap finish EXIT
app="$STAGE/$APP_NAME"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 755 "$BIN" "$app/Contents/MacOS/MiniWarriorsApp"
ditto Sources/MiniWarriors/Art "$app/Contents/Resources/Art"
cp assets/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MiniWarriorsApp</string>
<key>CFBundleIdentifier</key><string>com.oldgames.miniwarriors</string>
<key>CFBundleName</key><string>Mini Warriors</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>2.0.0</string>
<key>CFBundleVersion</key><string>200</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.strategy-games</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
printf 'APPL????' > "$app/Contents/PkgInfo"
cat > "$CLI_STAGE/current" <<'CLI'
#!/bin/zsh
exec '/Applications/Mini Warriors.app/Contents/MacOS/MiniWarriorsApp' "$@"
CLI
chmod 755 "$CLI_STAGE/current"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/MiniWarriorsApp" --self-test
"$app/Contents/MacOS/MiniWarriorsApp" ui-check
# Ask only the running copy of the destination bundle to quit.
swift - "$DEST_APP" <<'SWIFT'
import AppKit
let url=URL(fileURLWithPath:CommandLine.arguments[1]).standardizedFileURL
let running=NSRunningApplication.runningApplications(withBundleIdentifier:"com.oldgames.miniwarriors").filter{$0.bundleURL?.standardizedFileURL==url}
for app in running {_ = app.terminate()}
let until=Date().addingTimeInterval(6)
while running.contains(where:{!$0.isTerminated}) && Date()<until {_ = RunLoop.current.run(mode:.default,before:Date().addingTimeInterval(0.1))}
if running.contains(where:{!$0.isTerminated}) {fputs("Game is still running.\n",stderr);exit(1)}
print("Graceful quit check: \(running.count) running copies")
SWIFT
if [[ -e "$DEST_APP" ]]; then mv "$DEST_APP" "$STAGE/previous.app"; fi
mv "$app" "$DEST_APP"
app_swapped=1
if [[ -e "$CLI_DEST" || -L "$CLI_DEST" ]]; then mv "$CLI_DEST" "$CLI_STAGE/previous"; fi
mv "$CLI_STAGE/current" "$CLI_DEST"
cli_swapped=1
codesign --verify --strict "$DEST_APP"
"$CLI_DEST" --self-test
echo "Installed Mini Warriors 2.0.0"
