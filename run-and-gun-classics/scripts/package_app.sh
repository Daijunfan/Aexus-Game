#!/bin/zsh
# Build and test in a disposable directory; publish only a passing bundle.
set -euo pipefail
ROOT="${0:A:h:h}"
APP_NAME="Run and Gun Classics.app"
DEST_APP="/Applications/$APP_NAME"
CLI_DEST="$HOME/.local/bin/run-and-gun-classics"
IDENTIFIER="com.oldgames.runandgunclassics"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/run-and-gun-classics.XXXXXXXX")"
STAGE=""
CLI_STAGE=""
cleanup() {
  [[ -z "$CLI_STAGE" ]] || rm -f -- "$CLI_STAGE"
  [[ -z "$STAGE" ]] || {
    if [[ -d "$STAGE/previous.app" && ! -e "$DEST_APP" ]]; then mv -- "$STAGE/previous.app" "$DEST_APP"; fi
    rm -rf -- "$STAGE"
  }
  rm -rf -- "$WORK"
}
trap cleanup EXIT
CANDIDATE="$WORK/$APP_NAME"
mkdir -p "$CANDIDATE/Contents/MacOS" "$CANDIDATE/Contents/Resources"
print '[1/6] Compile optimized Swift application'
swiftc -swift-version 5 -O -module-cache-path "$WORK/modules" "$ROOT"/Sources/*.swift -o "$CANDIDATE/Contents/MacOS/RunGun"
MINOS="$(/usr/bin/vtool -show-build "$CANDIDATE/Contents/MacOS/RunGun" | /usr/bin/awk '/minos/{print $2; exit}')"
print '[2/6] Bundle offline engines, games and artwork'
ditto "$ROOT/Engine" "$CANDIDATE/Contents/Resources/Engine"
ditto "$ROOT/assets" "$CANDIDATE/Contents/Resources/assets"
cp "$ROOT/assets/AppIcon.icns" "$CANDIDATE/Contents/Resources/AppIcon.icns"
cat > "$CANDIDATE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Run and Gun Classics</string>
<key>CFBundleDisplayName</key><string>魂斗罗 &amp; 合金弹头经典合集</string>
<key>CFBundleExecutable</key><string>RunGun</string>
<key>CFBundleIdentifier</key><string>$IDENTIFIER</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSMinimumSystemVersion</key><string>${MINOS:-14.0}</string>
<key>LSApplicationCategoryType</key><string>public.app-category.action-games</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
plutil -lint "$CANDIDATE/Contents/Info.plist"
print '[3/6] Sign and verify the release candidate'
codesign --force --sign - --timestamp=none "$CANDIDATE"
codesign --verify --deep --strict "$CANDIDATE"
print '[4/6] Exercise all nine games in the signed bundle'
(cd / && RG_SILENT=1 "$CANDIDATE/Contents/MacOS/RunGun" --self-test)
print '[5/6] Install application'
if [[ -e "$DEST_APP" ]]; then
  [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$DEST_APP/Contents/Info.plist")" == "$IDENTIFIER" ]] || { print -u2 "Bundle identifier conflict at $DEST_APP"; exit 1; }
fi
mkdir -p "${CLI_DEST:h}"
CLI_STAGE="$(mktemp "${CLI_DEST:h}/.run-and-gun-classics.XXXXXXXX")"
cat > "$CLI_STAGE" <<'LAUNCHER'
#!/bin/sh
exec "/Applications/Run and Gun Classics.app/Contents/MacOS/RunGun" "$@"
LAUNCHER
chmod 755 "$CLI_STAGE"
STAGE="$(mktemp -d "/Applications/.run-and-gun-classics.XXXXXXXX")"
ditto "$CANDIDATE" "$STAGE/$APP_NAME"
codesign --verify --deep --strict "$STAGE/$APP_NAME"
if [[ -e "$DEST_APP" ]]; then mv -- "$DEST_APP" "$STAGE/previous.app"; fi
mv -- "$STAGE/$APP_NAME" "$DEST_APP"
mv -f -- "$CLI_STAGE" "$CLI_DEST"
CLI_STAGE=""
print '[6/6] Installed Run and Gun Classics'
