#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
APP_NAME="Fireboy and Watergirl.app"
DEST_APP="/Applications/$APP_NAME"
CLI_DEST="$HOME/.local/bin/fireboy-watergirl"
stage="$root/dist/$APP_NAME"
mkdir -p "$root/dist"
swift build -c release
mkdir -p "$stage/Contents/MacOS" "$stage/Contents/Resources"
bin="$(swift build -c release --show-bin-path)/FireboyWatergirlApp"
install -m 755 "$bin" "$stage/Contents/MacOS/"
install -m 644 scripts/Info.plist "$stage/Contents/"
python3 scripts/catalog.py
rsync -a --delete --exclude='.DS_Store' OriginalPlayer/ "$stage/Contents/Resources/OriginalPlayer/"
mkdir -p "$stage/Contents/Resources/assets"
rsync -a --delete --exclude='.DS_Store' assets/ "$stage/Contents/Resources/assets/"
cp editions.json old-game.json "$stage/Contents/Resources/"
if [[ -f assets/AppIcon.icns ]]; then cp assets/AppIcon.icns "$stage/Contents/Resources/AppIcon.icns";fi
python3 scripts/catalog.py "$stage/Contents/Resources"
codesign --force --sign - --timestamp=none "$stage"
codesign --verify --strict "$stage"
[[ "${1:-}" == "--stage-only" ]] && exit 0
"$stage/Contents/MacOS/FireboyWatergirlApp" --self-test
test -f "$stage/Contents/Resources/AppIcon.icns"
for n in 1 2 3 4 5 6; do for scene in title map level;do test -s "assets/$n-$scene.png";done;done
mkdir -p "$(dirname "$CLI_DEST")"
swap="$(mktemp -d '/Applications/.temple-install.XXXXXX')"
cliwork="$(mktemp -d "$HOME/.local/bin/.temple-install.XXXXXX")"
installed=0
rollback(){
    rc=$?
    if [[ $rc != 0 && $installed == 0 ]];then
        if [[ -e "$swap/previous.app" ]];then rm -rf "$DEST_APP";mv "$swap/previous.app" "$DEST_APP";fi
        if [[ -e "$cliwork/previous" || -L "$cliwork/previous" ]];then rm -f "$CLI_DEST";mv "$cliwork/previous" "$CLI_DEST";fi
    fi
    rm -rf "$swap" "$cliwork";exit "$rc"
}
trap rollback EXIT
ditto "$stage" "$swap/new.app"
# Launch by the real bundle path so Foundation resolves Resources for CLI calls.
cat >"$cliwork/new" <<'CLI'
#!/bin/sh
exec "/Applications/Fireboy and Watergirl.app/Contents/MacOS/FireboyWatergirlApp" "$@"
CLI
chmod 755 "$cliwork/new"
# Terminate only the bundle being replaced. No application is launched by this command.
swift - "$DEST_APP" <<'SWIFT'
import AppKit
let path=URL(fileURLWithPath:CommandLine.arguments[1]).standardizedFileURL
let running=NSWorkspace.shared.runningApplications.filter{$0.bundleURL?.standardizedFileURL==path}
for p in running{_ = p.terminate()}
let end=Date().addingTimeInterval(8)
while running.contains(where:{!$0.isTerminated}) && Date()<end{RunLoop.current.run(until:Date().addingTimeInterval(0.1))}
if running.contains(where:{!$0.isTerminated}){exit(2)}
SWIFT
if [[ -e "$DEST_APP" ]];then mv "$DEST_APP" "$swap/previous.app";fi
mv "$swap/new.app" "$DEST_APP"
if [[ -e "$CLI_DEST" || -L "$CLI_DEST" ]];then mv "$CLI_DEST" "$cliwork/previous";fi
mv "$cliwork/new" "$CLI_DEST"
codesign --verify --strict "$DEST_APP"
"$CLI_DEST" --self-test
installed=1
