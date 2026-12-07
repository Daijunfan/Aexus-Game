#!/bin/zsh
set -euo pipefail
root="${0:A:h:h}"
APP_NAME="Duo Zombie Heroes.app"
DEST_APP="/Applications/Duo Zombie Heroes.app"
CLI_DEST="$HOME/.local/bin/duo-zombie-heroes"
cd "$root"
mkdir -p "${CLI_DEST:h}"
lock="${CLI_DEST:h}/.duo-zombie-heroes-install"
mkdir "$lock" || { print -u2 "Another installation is active"; exit 1; }
app_work="" cli_work="" app_saved=0 cli_saved=0 app_changed=0 cli_changed=0 complete=0
finish(){
    local result=$?
    trap - EXIT INT TERM
    if (( !complete )); then
        if (( cli_changed )); then rm -f -- "$CLI_DEST"; fi
        if (( cli_saved )); then mv -- "$cli_work/previous" "$CLI_DEST"; fi
        if (( app_changed )); then rm -rf -- "$DEST_APP"; fi
        if (( app_saved )); then mv -- "$app_work/previous.app" "$DEST_APP"; fi
    fi
    if [[ -n "$app_work" ]]; then rm -rf -- "$app_work"; fi
    if [[ -n "$cli_work" ]]; then rm -rf -- "$cli_work"; fi
    rmdir "$lock"
    exit "$result"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export DUO_SILENT=1
print '[1/6] Checking edition digests and gallery'
python3 - <<'PY'
import hashlib, json
from pathlib import Path
manifest=json.loads(Path("old-game.json").read_text())
for entry in manifest["editions"]:
    if "originalSHA256" not in entry:continue
    for filename,key in [("original.swf","originalSHA256"),("live.swf","liveSHA256")]:
        data=(Path("OriginalPlayer/editions")/entry["id"]/filename).read_bytes()
        if hashlib.sha256(data).hexdigest()!=entry[key]:raise SystemExit("Digest mismatch: "+entry["id"]+"/"+filename)
for path in [manifest["coverImage"],manifest["heroImage"],*manifest["screenshots"],"assets/AppIcon.icns"]:
    if not Path(path).is_file():raise SystemExit("Missing artwork: "+path)
PY
print '[2/6] Building Swift release'
swift build -c release
bin_dir=$(swift build -c release --show-bin-path)
if [[ -e "$DEST_APP" ]]; then
    [[ ! -L "$DEST_APP" && "$(plutil -extract CFBundleIdentifier raw "$DEST_APP/Contents/Info.plist")" == "com.oldgames.duozombieheroes" ]] || { print -u2 "Destination belongs to a different app"; exit 1; }
fi
app_work=$(mktemp -d "/Applications/.duo-zombie-heroes.XXXXXX")
cli_work=$(mktemp -d "${CLI_DEST:h}/.duo-zombie-heroes.XXXXXX")
candidate="$app_work/$APP_NAME"
contents="$candidate/Contents"
print '[3/6] Staging offline resources and launcher'
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$bin_dir/duo-zombie-heroes" "$contents/MacOS/DuoZombieHeroes"
cp assets/AppIcon.icns old-game.json "$contents/Resources/"
ditto OriginalPlayer "$contents/Resources/OriginalPlayer"
cp scripts/Info.plist "$contents/Info.plist"
print -rn -- 'APPL????' > "$contents/PkgInfo"
cat > "$cli_work/launcher" <<'SH'
#!/bin/sh
exec "/Applications/Duo Zombie Heroes.app/Contents/MacOS/DuoZombieHeroes" "$@"
SH
chmod 755 "$cli_work/launcher" "$contents/MacOS/DuoZombieHeroes"
print '[4/6] Signing and testing the candidate'
plutil -lint "$contents/Info.plist"
codesign --force --sign - "$candidate"
codesign --verify --deep --strict "$candidate"
"$contents/MacOS/DuoZombieHeroes" --self-test
print '[5/6] Installing app and CLI'
if [[ -e "$DEST_APP" ]]; then mv -- "$DEST_APP" "$app_work/previous.app";app_saved=1;fi
mv -- "$candidate" "$DEST_APP";app_changed=1
if [[ -e "$CLI_DEST" || -L "$CLI_DEST" ]]; then mv -- "$CLI_DEST" "$cli_work/previous";cli_saved=1;fi
mv -- "$cli_work/launcher" "$CLI_DEST";cli_changed=1
print '[6/6] Checking installed launcher outside the source tree'
(cd "$cli_work" && "$CLI_DEST" --self-test)
codesign --verify --deep --strict "$DEST_APP"
complete=1
