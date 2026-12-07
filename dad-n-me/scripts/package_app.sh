#!/bin/zsh
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT"
APP_NAME="Dad n Me.app"
DEST_APP="/Applications/Dad n Me.app"
CLI_DEST="$HOME/.local/bin/dad-n-me"
print '[1/6] Building Swift release'
swift build -c release
BIN="$(swift build -c release --show-bin-path)/DadNMe"
STAGE=$(mktemp -d "$ROOT/.packaging.XXXXXX")
BACKUP=""
OLDCLI=""
CLI_TMP=""
SWAPPED=0
CLI_SWAPPED=0
finish() {
  local install_rc=$?
  if (( install_rc != 0 && SWAPPED )); then
    rm -rf "$DEST_APP"
    if [[ -n "$BACKUP" && -d "$BACKUP" ]]; then mv "$BACKUP" "$DEST_APP"; fi
    if [[ -n "$OLDCLI" && ( -e "$OLDCLI" || -L "$OLDCLI" ) ]]; then mv -f "$OLDCLI" "$CLI_DEST"; elif (( CLI_SWAPPED )); then rm -f "$CLI_DEST"; fi
  fi
  [[ -z "$CLI_TMP" ]] || rm -f "$CLI_TMP"
  rm -rf "$STAGE"
  return $install_rc
}
trap finish EXIT
APP="$STAGE/$APP_NAME"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$HOME/.local/bin"
print '[2/6] Bundling local movies, runtime, icon and art'
install -m755 "$BIN" "$APP/Contents/MacOS/DadNMe"
cp -R OriginalPlayer assets "$APP/Contents/Resources/"
cp old-game.json README.md "$APP/Contents/Resources/"
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Dad n Me</string>
<key>CFBundleDisplayName</key><string>Dad 'n Me</string>
<key>CFBundleExecutable</key><string>DadNMe</string>
<key>CFBundleIdentifier</key><string>com.oldgames.dadnme</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleIconFile</key><string>AppIcon.icns</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.action-games</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
print '[3/6] Signing and checking staged bundle'
plutil -lint "$APP/Contents/Info.plist" >/dev/null
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --deep --strict "$APP"
"$APP/Contents/MacOS/DadNMe" --self-test
print '[4/6] Replacing previous installation'
if [[ -e "$DEST_APP" ]]; then
  [[ ! -L "$DEST_APP" && -d "$DEST_APP" ]] || { print -u2 'Unexpected application destination'; exit 1; }
  BACKUP="$STAGE/previous.app";mv "$DEST_APP" "$BACKUP"
fi
SWAPPED=1
mv "$APP" "$DEST_APP"
CLI_TMP=$(mktemp "$HOME/.local/bin/.dad-n-me.XXXXXX")
cat > "$CLI_TMP" <<'CLI'
#!/bin/zsh
exec "/Applications/Dad n Me.app/Contents/MacOS/DadNMe" "$@"
CLI
chmod 755 "$CLI_TMP"
if [[ -e "$CLI_DEST" || -L "$CLI_DEST" ]]; then OLDCLI="$STAGE/previous-cli";cp -P "$CLI_DEST" "$OLDCLI";fi
mv -f "$CLI_TMP" "$CLI_DEST";CLI_TMP="";CLI_SWAPPED=1
print '[5/6] Verifying installed app and CLI'
codesign --verify --deep --strict "$DEST_APP"
"$CLI_DEST" status --json >/dev/null
"$CLI_DEST" --self-test --mode god
SWAPPED=0
print '[6/6] Installed /Applications/Dad n Me.app and ~/.local/bin/dad-n-me'
