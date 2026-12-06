#!/bin/zsh
set -euo pipefail
APP_NAME="Hammer of Thor"
APP_BUNDLE_NAME="Hammer of Thor.app"
DEST_APP="/Applications/Hammer of Thor.app"
CLI_DEST="$HOME/.local/bin/hammer-of-thor"
root="${0:A:h:h}"
cd "$root"
echo '[1/6] Building native release'
swift build -c release
bin="$(swift build -c release --show-bin-path)/HammerOfThor"
echo '[2/6] Staging application and art'
mkdir -p "$root/dist" "${CLI_DEST:h}"
stage="$(mktemp -d "$root/dist/release.XXXXXX")"
bundle="$stage/$APP_BUNDLE_NAME"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp "$bin" "$bundle/Contents/MacOS/HammerOfThor"
ditto "$root/Sources/HammerOfThor/Art" "$bundle/Contents/Resources/Art"
cp "$root/assets/AppIcon.icns" "$bundle/Contents/Resources/AppIcon.icns"
cat > "$bundle/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>HammerOfThor</string>
<key>CFBundleIdentifier</key><string>com.oldgames.hammer-of-thor</string>
<key>CFBundleDisplayName</key><string>Hammer of Thor</string>
<key>CFBundleName</key><string>Hammer of Thor</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleShortVersionString</key><string>2.0.0</string>
<key>CFBundleVersion</key><string>200</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.strategy-games</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
echo '[3/6] Signing and testing the staged bundle'
plutil -lint "$bundle/Contents/Info.plist"
codesign --force --sign - "$bundle"
codesign --verify --strict --deep "$bundle"
"$bundle/Contents/MacOS/HammerOfThor" --self-test
echo '[4/6] Closing the previous running application'
swift -e '
import AppKit
let url = URL(fileURLWithPath:"/Applications/Hammer of Thor.app").standardizedFileURL
let apps = NSRunningApplication.runningApplications(withBundleIdentifier:"com.oldgames.hammer-of-thor").filter{$0.bundleURL?.standardizedFileURL==url}
for app in apps { _ = app.terminate() }
let until=Date().addingTimeInterval(15)
while apps.contains(where:{!$0.isTerminated}) && Date()<until { RunLoop.current.run(until:Date().addingTimeInterval(0.1)) }
if apps.contains(where:{!$0.isTerminated}) { fputs("Previous game is still running.\n",stderr);exit(1) }
'
echo '[5/6] Installing bundle and CLI'
appWork="$(mktemp -d '/Applications/.hammer-of-thor.XXXXXX')"
cliWork="$(mktemp -d "${CLI_DEST:h}/.hammer-of-thor.XXXXXX")"
installedApp=0; installedCLI=0; verified=0
cleanup() {
  if (( ! verified )); then
    if (( installedCLI )); then rm -f "$CLI_DEST"; fi
    if [[ -e "$cliWork/old" || -L "$cliWork/old" ]]; then mv "$cliWork/old" "$CLI_DEST"; fi
    if (( installedApp )); then rm -rf "$DEST_APP"; fi
    if [[ -e "$appWork/old" || -L "$appWork/old" ]]; then mv "$appWork/old" "$DEST_APP"; fi
  fi
  rm -rf "$appWork" "$cliWork" "$stage"
}
trap cleanup EXIT
ditto "$bundle" "$appWork/new.app"
install -m 755 "$root/scripts/hammer-of-thor" "$cliWork/new"
if [[ -e "$DEST_APP" || -L "$DEST_APP" ]]; then mv "$DEST_APP" "$appWork/old"; fi
mv "$appWork/new.app" "$DEST_APP";installedApp=1
if [[ -e "$CLI_DEST" || -L "$CLI_DEST" ]]; then mv "$CLI_DEST" "$cliWork/old"; fi
mv "$cliWork/new" "$CLI_DEST";installedCLI=1
echo '[6/6] Verifying installed release'
codesign --verify --strict --deep "$DEST_APP"
"$CLI_DEST" --self-test
verified=1
ls -ld "$DEST_APP" "$CLI_DEST"
