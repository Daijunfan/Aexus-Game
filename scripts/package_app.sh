#!/bin/zsh
set -euo pipefail

root="${0:A:h:h}"
app_dest="/Applications/Hobo Brawl.app"
cli_dest="$HOME/.local/bin/hobo-brawl"
asset_dest="$root/assets"
resources="$root/OriginalPlayer"
cd "$root"
export HOBO_SILENT=1

fail() { print -ru2 -- "$*"; exit 1; }
exists() { [[ -e "$1" || -L "$1" ]]; }

# Check every route and its offline dependencies before building a candidate.
for resource in index.html host.js audio-bridge.js gamepad.js NOTICE.txt original.swf \
    player/{ruffle.js,LICENSE_MIT,LICENSE_APACHE,ruffle_web_bg.QDRSAAAZ.wasm,ruffle_web-wasm_mvp_bg.UMWKJ7EM.wasm}; do
    [[ -s "$resources/$resource" ]] || fail "Missing original player resource: $resource"
done
# The release catalog pins the publisher bytes and the reviewed patch outputs.
verify_movie() {
    local file="$1" field="$2" expected digest
    expected=$(plutil -extract "$field" raw -o - "$root/old-game.json") || fail "Missing catalog digest: $field"
    digest=$(shasum -a 256 < "$file")
    [[ "${digest%% *}" == "$expected" ]] || fail "Movie SHA-256 mismatch: $file"
}

verify_collection() {
    local directory="$1" number edition_dir original file row
    for number in {1..7}; do
        edition_dir="$directory/editions/hobo$number"
        original="$edition_dir/original.swf"
        if (( number == 1 )); then original="$directory/original.swf"; fi
        for file in "$original" "$edition_dir"/{god.swf,cover.png,gameplay.png}; do
            [[ -f "$file" && -s "$file" ]] || fail "Missing collection resource: $file"
        done
        row="editions.$((number - 1))"
        verify_movie "$original" "$row.originalSHA256"
        verify_movie "$edition_dir/god.swf" "$row.godSHA256"
        if cmp -s "$original" "$edition_dir/god.swf"; then
            fail "The original and god-mode movies are identical: hobo$number"
        fi
    done
}
verify_collection "$resources"

frames=(preloader title difficulty intro tutorial combos unlock checkpoint section1 section2 section3 section4 ending superhobo gameover)
for scene in "${frames[@]}"; do
    [[ -s "$resources/frames/$scene.png" ]] || fail "Missing original frame: $scene"
done

mkdir -p "${cli_dest:h}" "$asset_dest"
# All invocations targeting this installation serialize, including across checkouts.
install_lock="${cli_dest:h}/.hobo-brawl-package.lock"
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
            # Both renames are on the destination volume. A missing staged item
            # means the second rename succeeded, even if a signal followed it.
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
    [[ "$installed_id" == com.oldgames.hobobrawl ]] || fail "Unexpected application at $app_dest"
fi
artwork_files=(cover.png hero.png shot{1..4}.png lobby-dark.png lobby-light.png toolbar.png)
[[ ! -d "$cli_dest" ]] || fail "Expected a CLI file at $cli_dest"
for artwork in "${artwork_files[@]}"; do
    [[ ! -d "$asset_dest/$artwork" ]] || fail "Expected an artwork file at $asset_dest/$artwork"
done

app_work=$(mktemp -d "${app_dest:h}/.hobo-brawl.XXXXXXXX")
work_dirs+=("$app_work")
cli_work=$(mktemp -d "${cli_dest:h}/.hobo-brawl.XXXXXXXX")
work_dirs+=("$cli_work")
asset_work=$(mktemp -d "$asset_dest/.hobo-brawl.XXXXXXXX")
work_dirs+=("$asset_work")

# Snapshot all resource bytes, including HTML, JavaScript, artwork and both WASMs.
resource_hashes="$app_work/resources.sha256"
(cd "$resources" && find . -type f -exec shasum -a 256 {} +) > "$resource_hashes"

print -- "Building release candidates"
swift build -c release
bin_dir=$(swift build -c release --show-bin-path)
candidate_app="$app_work/${app_dest:t}"
candidate_cli="$cli_work/hobo-brawl"
contents="$candidate_app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
install -m 755 "$bin_dir/HoboBrawlApp" "$contents/MacOS/HoboBrawlApp"
install -m 755 "$bin_dir/hobo-brawl" "$candidate_cli"
ditto "$resources" "$contents/Resources/OriginalPlayer"
(cd "$contents/Resources/OriginalPlayer" && shasum -a 256 --status -c "$resource_hashes")
diff -qr "$resources" "$contents/Resources/OriginalPlayer"
verify_collection "$contents/Resources/OriginalPlayer"

print -- "Rendering the icon and catalog artwork from the original frames"
iconset="$app_work/AppIcon.iconset"
mkdir "$iconset"
for size in 16 32 128 256 512; do
    "$bin_dir/hobo-brawl" render-icon --out "$iconset/icon_${size}x${size}.png" --size "$size"
    "$bin_dir/hobo-brawl" render-icon --out "$iconset/icon_${size}x${size}@2x.png" --size "$((size * 2))"
done
iconutil -c icns "$iconset" -o "$contents/Resources/AppIcon.icns"
"$bin_dir/hobo-brawl" render-assets --out "$asset_work"

cat > "$candidate_app/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Hobo Brawl</string>
    <key>CFBundleExecutable</key>
    <string>HoboBrawlApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.oldgames.hobobrawl</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Hobo Brawl</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>3.0.0</string>
    <key>CFBundleVersion</key>
    <string>2008.3</string>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>com.oldgames.hobobrawl.play</string>
            <key>CFBundleURLSchemes</key>
            <array><string>hobo-brawl</string></array>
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
codesign --force --sign - "$candidate_cli"
codesign --force --sign - "$candidate_app"
codesign --verify --strict --verbose=2 "$candidate_cli"
codesign --verify --deep --strict --verbose=2 "$candidate_app"

# Verify both signed candidates while the old installation is still usable.
for number in {1..7}; do
    for mode in --original --god-mode; do
        print -- "Checking signed candidate: hobo$number $mode"
        "$contents/MacOS/HoboBrawlApp" --self-test --edition "hobo$number" "$mode"
    done
done
"$contents/MacOS/HoboBrawlApp" --self-test-lobby
"$contents/MacOS/HoboBrawlApp" --render-collection-ui "$asset_work"
"$candidate_cli" verify-game --json

staged_items=("$candidate_app" "$candidate_cli")
destinations=("$app_dest" "$cli_dest")
backups=("$app_work/previous.app" "$cli_work/previous-cli")
for artwork in "${artwork_files[@]}"; do
    [[ -s "$asset_work/$artwork" ]] || fail "Missing rendered artwork: $artwork"
    staged_items+=("$asset_work/$artwork")
    destinations+=("$asset_dest/$artwork")
    backups+=("$asset_work/previous-$artwork")
done

# lsof restricts the selection to processes mapping this installed executable.
# A same-named binary from a development tree is left running.
installed_exe="$app_dest/Contents/MacOS/HoboBrawlApp"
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
        fail "The installed Hobo Brawl is still running. Installation deferred."
    fi
fi

# Leave an on-disk map if the machine stops during the rename sequence.
for (( i=1; i<=${#destinations}; i++ )); do
    print -r -- "${destinations[i]} <- ${staged_items[i]} (previous: ${backups[i]})" >> "$install_lock/recovery.txt"
done
print -- "Installing verified app, CLI, and artwork"
for (( i=1; i<=${#destinations}; i++ )); do
    last_attempt=$i
    if exists "${destinations[i]}"; then
        mv "${destinations[i]}" "${backups[i]}"
    fi
    mv "${staged_items[i]}" "${destinations[i]}"
done

# Exercise resource lookup from the installed CLI outside the source checkout.
(cd "$cli_work" && "$cli_dest" snapshot --scene title --out "$cli_work/installed-title.png" --scale 2)
[[ -s "$cli_work/installed-title.png" ]] || fail "Installed CLI did not export the title frame"
(cd "$cli_work" && "$cli_dest" edition-info --edition hobo7 --god-mode --json)
committed=1
print -- "Installed $app_dest and $cli_dest"
