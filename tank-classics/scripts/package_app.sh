#!/bin/zsh
set -euo pipefail

root="${0:A:h:h}"
app_dest="/Applications/Tank Classics.app"
cli_dest="$HOME/.local/bin/tank-classics"
asset_dest="$root/assets"
resources="$root/OriginalPlayer"
cd "$root"
export TANK_SILENT=1

fail() { print -ru2 -- "$*"; exit 1; }
exists() { [[ -e "$1" || -L "$1" ]]; }

print -- "[1/6] Verifying offline runtime assets and catalog SHA-256 digests"
for resource in index.html host.js nes-host.js nes-live.js offline-empty.swf offline-response.txt audio-bridge.js gamepad.js NOTICE.txt catalog.json \
    player/{ruffle.js,LICENSE_MIT,LICENSE_APACHE,ruffle_web_bg.QDRSAAAZ.wasm,ruffle_web-wasm_mvp_bg.UMWKJ7EM.wasm} \
    nes/{jsnes.min.js,LICENSE}; do
    [[ -s "$resources/$resource" ]] || fail "Missing offline player resource: $resource"
done

verify_catalog_python() {
    local target_dir="$1"
    python3 - "$target_dir" << 'PY'
import hashlib, json, pathlib, sys

root = pathlib.Path(sys.argv[1])
catalog_path = root / "catalog.json"
raw = json.loads(catalog_path.read_text(encoding="utf-8"))
games = raw["games"] if isinstance(raw, dict) and "games" in raw else raw
if not isinstance(games, list) or not games:
    sys.exit("catalog.json contains no games")

def sha256(path: pathlib.Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()

for g in games:
    gid = g["id"]
    runtime = g["runtime"]
    orig_rel = g["originalFile"]
    orig = root / orig_rel
    if not orig.is_file() or orig.stat().st_size == 0:
        sys.exit(f"Missing original file for {gid}: {orig_rel}")
    actual_orig = sha256(orig)
    expected_orig = (g.get("originalSHA256") or "").lower()
    if expected_orig and actual_orig != expected_orig:
        sys.exit(f"SHA-256 mismatch for {gid} original: expected {expected_orig}, got {actual_orig}")

    if runtime == "swf":
        god_rel = g.get("godFile")
        if not god_rel:
            sys.exit(f"SWF game {gid} missing godFile")
        god = root / god_rel
        if not god.is_file() or god.stat().st_size == 0:
            sys.exit(f"Missing god SWF for {gid}: {god_rel}")
        actual_god = sha256(god)
        expected_god = (g.get("godSHA256") or "").lower()
        if expected_god and actual_god != expected_god:
            sys.exit(f"SHA-256 mismatch for {gid} god: expected {expected_god}, got {actual_god}")
        if actual_god == actual_orig:
            sys.exit(f"God SWF is byte-identical to original SWF for {gid}")
    elif runtime == "nes":
        header = orig.read_bytes()[:4]
        if header != b"NES\x1a":
            sys.exit(f"Invalid iNES header for {gid}: {header!r}")
        if not g.get("nesCheats"):
            sys.exit(f"NES game {gid} missing nesCheats")
    else:
        sys.exit(f"Unknown runtime for {gid}: {runtime}")

print(f"Verified {len(games)} games in {catalog_path}")
PY
}

verify_catalog_python "$resources"

mkdir -p "${cli_dest:h}" "$asset_dest"
install_lock="${cli_dest:h}/.tank-classics-package.lock"
typeset -a work_dirs staged_items destinations backups
work_dirs=() staged_items=() destinations=() backups=()
have_lock=0
last_attempt=0
committed=0

finish() {
    local result=$? restore_failed=0 i
    trap - EXIT
    trap '' INT TERM HUP
    set +e
    if (( ! committed )); then
        for (( i=last_attempt; i>=1; i-- )); do
            if ! exists "${staged_items[i]}" && exists "${destinations[i]}"; then
                mv "${destinations[i]}" "${staged_items[i]}" || { restore_failed=1; continue; }
            fi
            if exists "${backups[i]}"; then
                mv "${backups[i]}" "${destinations[i]}" || restore_failed=1
            fi
        done
    fi
    if (( restore_failed )); then
        print -ru2 -- "Rollback incomplete. Backups and installation lock retained in:"
        print -rlu2 -- "${work_dirs[@]}" "$install_lock"
        exit 1
    fi
    local dir
    for dir in "${work_dirs[@]}"; do
        rm -rf -- "$dir" || result=1
    done
    if (( have_lock )); then
        rm -f "$install_lock/recovery.txt" || result=1
        rmdir "$install_lock" || result=1
    fi
    exit "$result"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

mkdir "$install_lock" || fail "Installation lock unavailable: $install_lock"
have_lock=1
print -r -- "Packaging PID $$" > "$install_lock/recovery.txt"

if exists "$app_dest"; then
    [[ -d "$app_dest" && ! -L "$app_dest" ]] || fail "Unexpected app destination: $app_dest"
    installed_id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app_dest/Contents/Info.plist")
    [[ "$installed_id" == com.oldgames.tankclassics ]] || fail "Unexpected application at $app_dest ($installed_id)"
fi
[[ ! -d "$cli_dest" ]] || fail "Expected a CLI file at $cli_dest"

app_work=$(mktemp -d "${app_dest:h}/.tank-classics.XXXXXXXX")
work_dirs+=("$app_work")
cli_work=$(mktemp -d "${cli_dest:h}/.tank-classics.XXXXXXXX")
work_dirs+=("$cli_work")
asset_work=$(mktemp -d "$asset_dest/.tank-classics.XXXXXXXX")
work_dirs+=("$asset_work")

resource_hashes="$app_work/resources.sha256"
(cd "$resources" && find . -type f -exec shasum -a 256 {} +) > "$resource_hashes"

print -- "[2/6] Building Swift 6 release binaries"
swift build -c release
bin_dir=$(swift build -c release --show-bin-path)
candidate_app="$app_work/${app_dest:t}"
candidate_cli="$cli_work/tank-classics"
contents="$candidate_app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
install -m 644 "$root/old-game.json" "$contents/Resources/old-game.json"
install -m 755 "$bin_dir/TankClassicsApp" "$contents/MacOS/TankClassicsApp"
install -m 755 "$bin_dir/tank-classics" "$candidate_cli"
ditto "$resources" "$contents/Resources/OriginalPlayer"
(cd "$contents/Resources/OriginalPlayer" && shasum -a 256 --status -c "$resource_hashes")
diff -qr "$resources" "$contents/Resources/OriginalPlayer"
verify_catalog_python "$contents/Resources/OriginalPlayer"

print -- "[3/6] Rendering 1024px AppIcon.icns and store artwork"
iconset="$app_work/AppIcon.iconset"
mkdir "$iconset"
for size in 16 32 128 256 512; do
    "$candidate_cli" render-icon --out "$iconset/icon_${size}x${size}.png" --size "$size"
    "$candidate_cli" render-icon --out "$iconset/icon_${size}x${size}@2x.png" --size "$((size * 2))"
done
iconutil -c icns "$iconset" -o "$contents/Resources/AppIcon.icns"
"$candidate_cli" render-assets --resources "$contents/Resources/OriginalPlayer" --out "$asset_work"

print -- "[4/6] Writing Info.plist and code signing bundle"
cat > "$candidate_app/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Tank Classics</string>
    <key>CFBundleExecutable</key>
    <string>TankClassicsApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.oldgames.tankclassics</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Tank Classics</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.0.0</string>
    <key>CFBundleVersion</key>
    <string>2026.2</string>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>com.oldgames.tankclassics.play</string>
            <key>CFBundleURLSchemes</key>
            <array><string>tank-classics</string></array>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
        </dict>
    </array>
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
print -rn -- 'APPL????' > "$contents/PkgInfo"
plutil -lint "$contents/Info.plist"
"$contents/MacOS/TankClassicsApp" --render-collection-ui "$asset_work"
"$contents/MacOS/TankClassicsApp" --game battle-city-1985 --god-mode --player-snapshot "$asset_work/battle-live.png"
mkdir -p "$contents/Resources/assets"
for artwork in cheats controls battle-live cover hero shot1 shot2 shot3 shot4 lobby-dark lobby-light toolbar; do
    [[ -s "$asset_work/$artwork.png" ]] || fail "Missing rendered artwork: $artwork"
    install -m 644 "$asset_work/$artwork.png" "$contents/Resources/assets/$artwork.png"
done
codesign --force --sign - "$candidate_cli"
codesign --force --sign - "$candidate_app"
codesign --verify --strict --verbose=2 "$candidate_cli"
codesign --verify --deep --strict --verbose=2 "$candidate_app"

print -- "[5/6] Running silent offscreen self-tests across all catalog games"
"$contents/MacOS/TankClassicsApp" --self-test-lobby
"$candidate_cli" verify-catalog --resources "$contents/Resources/OriginalPlayer" --json >/dev/null

game_ids=($(python3 - "$contents/Resources/OriginalPlayer/catalog.json" << 'PY'
import json, sys
raw = json.load(open(sys.argv[1], encoding="utf-8"))
games = raw["games"] if isinstance(raw, dict) and "games" in raw else raw
for g in games:
    print(g["id"])
PY
))
for gid in "${game_ids[@]}"; do
    for mode in --original --god-mode; do
        print -- "  Self-test: $gid $mode"
        "$contents/MacOS/TankClassicsApp" --self-test --game "$gid" "$mode"
    done
done

staged_items=("$candidate_app" "$candidate_cli")
destinations=("$app_dest" "$cli_dest")
backups=("$app_work/previous.app" "$cli_work/previous-cli")

for artwork in cheats.png controls.png battle-live.png cover.png hero.png shot1.png shot2.png shot3.png shot4.png; do
    [[ -s "$asset_work/$artwork" ]] || fail "Missing rendered artwork: $artwork"
    staged_items+=("$asset_work/$artwork")
    destinations+=("$asset_dest/$artwork")
    backups+=("$asset_work/previous-$artwork")
done
for ui_shot in lobby-dark.png lobby-light.png toolbar.png; do
    if [[ -s "$asset_work/$ui_shot" ]]; then
        staged_items+=("$asset_work/$ui_shot")
        destinations+=("$asset_dest/$ui_shot")
        backups+=("$asset_work/previous-$ui_shot")
    fi
done

installed_exe="$app_dest/Contents/MacOS/TankClassicsApp"
if [[ -f "$installed_exe" ]]; then
    matching_pids=$(/usr/sbin/lsof -t -a -d txt "$installed_exe" || true)
    for pid in ${(f)matching_pids}; do
        if /usr/sbin/lsof -t -a -p "$pid" -d txt "$installed_exe" >/dev/null; then
            kill -TERM "$pid" || true
        fi
    done
    for attempt in {1..30}; do
        /usr/sbin/lsof -t -a -d txt "$installed_exe" >/dev/null || break
        sleep 0.2
    done
    if /usr/sbin/lsof -t -a -d txt "$installed_exe" >/dev/null; then
        fail "The installed Tank Classics is still running. Installation deferred."
    fi
fi

print -- "[6/6] Atomically installing /Applications/Tank Classics.app and ~/.local/bin/tank-classics"
for (( i=1; i<=${#destinations}; i++ )); do
    print -r -- "${destinations[i]} <- ${staged_items[i]} (previous: ${backups[i]})" >> "$install_lock/recovery.txt"
done
for (( i=1; i<=${#destinations}; i++ )); do
    last_attempt=$i
    if exists "${destinations[i]}"; then
        mv "${destinations[i]}" "${backups[i]}"
    fi
    mv "${staged_items[i]}" "${destinations[i]}"
done

(cd "$cli_work" && "$cli_dest" list-games --resources "$app_dest/Contents/Resources/OriginalPlayer" --json >/dev/null)
(cd "$cli_work" && "$cli_dest" verify-catalog --resources "$app_dest/Contents/Resources/OriginalPlayer" --json >/dev/null)
committed=1
print -- "Installed $app_dest and $cli_dest"
