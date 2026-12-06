#!/bin/zsh
set -eu
set -o pipefail
ROOT="${0:A:h:h}"
APP_NAME="Flash Brawlers.app"
DEST_APP="/Applications/Flash Brawlers.app"
CLI_DEST="$HOME/.local/bin/flash-brawlers"
BUNDLE_ID="com.oldgames.flashbrawlers"
cd "$ROOT"
stage=$(mktemp -d "/Applications/.flash-brawlers.XXXXXXXX")
mkdir -p "${CLI_DEST:h}"
cli_stage=$(mktemp -d "${CLI_DEST:h}/.flash-brawlers.XXXXXXXX")
moved_app=0; moved_cli=0; installed_app=0; installed_cli=0; finished=0
finish() {
  local rc=$?
  trap - EXIT
  if (( !finished )); then
    if (( installed_cli )); then rm -f "$CLI_DEST"; fi
    if (( moved_cli )); then mv "$cli_stage/previous" "$CLI_DEST"; fi
    if (( installed_app )); then mv "$DEST_APP" "$stage/rejected.app"; fi
    if (( moved_app )); then mv "$stage/previous.app" "$DEST_APP"; fi
  fi
  rm -rf "$stage" "$cli_stage"
  exit $rc
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP
if [[ -e "$DEST_APP" || -L "$DEST_APP" ]]; then
  [[ ! -L "$DEST_APP" && -d "$DEST_APP" && "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$DEST_APP/Contents/Info.plist")" == "$BUNDLE_ID" ]] || exit 2
fi
print '核验原片与离线资源'
(cd OriginalPlayer && shasum -a 256 --quiet -c SHA256SUMS)
print '构建 macOS Release'
swift build -c release --scratch-path "$stage/build"
bin=$(swift build -c release --scratch-path "$stage/build" --show-bin-path)
app="$stage/$APP_NAME"
mkdir -p "$app/Contents/"{MacOS,Resources}
install -m 755 "$bin/flash-brawlers" "$app/Contents/MacOS/flash-brawlers"
cp packaging/Info.plist "$app/Contents/Info.plist"
cp -R OriginalPlayer "$app/Contents/Resources/"
cp assets/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --deep "$app"
print '静音自检签名候选'
(cd / && "$app/Contents/MacOS/flash-brawlers" --self-test)
cat > "$cli_stage/flash-brawlers" <<'SH'
#!/bin/sh
exec "/Applications/Flash Brawlers.app/Contents/MacOS/flash-brawlers" "$@"
SH
chmod 755 "$cli_stage/flash-brawlers"
if [[ -e "$DEST_APP" ]]; then mv "$DEST_APP" "$stage/previous.app"; moved_app=1; fi
mv "$app" "$DEST_APP"; installed_app=1
if [[ -e "$CLI_DEST" || -L "$CLI_DEST" ]]; then [[ ! -d "$CLI_DEST" ]]; mv "$CLI_DEST" "$cli_stage/previous"; moved_cli=1; fi
mv "$cli_stage/flash-brawlers" "$CLI_DEST"; installed_cli=1
(cd / && "$CLI_DEST" list)
codesign --verify --strict "$DEST_APP"
finished=1
print 'Flash Brawlers 已安装'
