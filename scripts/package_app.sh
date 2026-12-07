#!/bin/zsh
set -euo pipefail

root="${0:A:h:h}"
app_dest="/Applications/Pirate Legion Treasure.app"
cli_dest="$HOME/.local/bin/pirate-legion-treasure"
resources="$root/OriginalPlayer"
cd "$root"
export MUTINY_SILENT=1

fail() { print -ru2 -- "$*"; exit 1; }

print -- "[1/6] Checking offline Ruffle runtime & pinned SWF SHA-256 digests"
python3 "$root/scripts/swf/mutiny_patcher.py" --verify-only
[[ ! -e "$resources/god.swf" ]] || fail "Obsolete god.swf must not exist in OriginalPlayer"
for resource in index.html host.js audio-bridge.js gamepad.js NOTICE.txt original.swf live.swf \
    player/{ruffle.js,LICENSE_MIT,LICENSE_APACHE,ruffle_web_bg.QDRSAAAZ.wasm,ruffle_web-wasm_mvp_bg.UMWKJ7EM.wasm}; do
    [[ -s "$resources/$resource" ]] || fail "Missing OriginalPlayer resource: $resource"
done

verify_movie() {
    local file="$1" field="$2" expected digest
    expected=$(plutil -extract "$field" raw -o - "$root/old-game.json") || fail "Missing manifest digest: $field"
    digest=$(shasum -a 256 < "$file")
    [[ "${digest%% *}" == "$expected" ]] || fail "SWF SHA-256 mismatch for $file: ${digest%% *} != $expected"
}
verify_movie "$resources/original.swf" "originalSHA256"
verify_movie "$resources/live.swf" "liveSHA256"
if cmp -s "$resources/original.swf" "$resources/live.swf"; then
    fail "original.swf and live.swf must not be identical"
fi

mkdir -p "${cli_dest:h}"
work_dir=$(mktemp -d "${app_dest:h}/.pirate-legion-treasure.XXXXXXXX")
cli_work=$(mktemp -d "${cli_dest:h}/.pirate-legion-treasure.XXXXXXXX")
cleanup() {
    rm -rf -- "$work_dir" "$cli_work"
}
trap cleanup EXIT

print -- "[2/6] Building Swift 6 release binaries"
swift build -c release
bin_dir=$(swift build -c release --show-bin-path)

candidate_app="$work_dir/Pirate Legion Treasure.app"
candidate_cli="$cli_work/pirate-legion-treasure"
contents="$candidate_app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"

install -m 755 "$bin_dir/PirateLegionTreasureApp" "$contents/MacOS/PirateLegionTreasureApp"
install -m 755 "$bin_dir/pirate-legion-treasure" "$candidate_cli"
ditto "$resources" "$contents/Resources/OriginalPlayer"
diff -qr "$resources" "$contents/Resources/OriginalPlayer"

print -- "[3/6] Generating 10-size macOS AppIcon.icns"
iconset="$work_dir/AppIcon.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    "$candidate_cli" render-icon --out "$iconset/icon_${size}x${size}.png" --size "$size"
    "$candidate_cli" render-icon --out "$iconset/icon_${size}x${size}@2x.png" --size "$((size * 2))"
done
iconutil -c icns "$iconset" -o "$contents/Resources/AppIcon.icns"

print -- "[4/6] Writing Info.plist & ad-hoc signing bundles"
cat > "$contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Pirate Legion Treasure</string>
    <key>CFBundleExecutable</key>
    <string>PirateLegionTreasureApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.oldgames.piratelegiontreasure</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Pirate Legion Treasure</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.1.0</string>
    <key>CFBundleVersion</key>
    <string>2008.3</string>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>com.oldgames.piratelegiontreasure.play</string>
            <key>CFBundleURLSchemes</key>
            <array><string>pirate-legion-treasure</string></array>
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
codesign --verify --strict "$candidate_cli"
codesign --verify --deep --strict "$candidate_app"

print -- "[5/6] Running silent headless self-tests (original + god mode + live bridge + audio + CLI)"
"$contents/MacOS/PirateLegionTreasureApp" --self-test --original
"$contents/MacOS/PirateLegionTreasureApp" --self-test --god-mode
"$candidate_cli" verify-game --json
"$candidate_cli" audio-check --json

print -- "[6/6] Gracefully retiring old process & installing /Applications/Pirate Legion Treasure.app + CLI"
installed_exe="$app_dest/Contents/MacOS/PirateLegionTreasureApp"
if [[ -f "$installed_exe" ]]; then
    matching_pids=$(/usr/sbin/lsof -t -a -d txt "$installed_exe" 2>/dev/null || true)
    for pid in ${(f)matching_pids}; do
        kill -TERM "$pid" 2>/dev/null || true
    done
    for attempt in {1..20}; do
        /usr/sbin/lsof -t -a -d txt "$installed_exe" >/dev/null 2>&1 || break
        sleep 0.15
    done
fi

rm -rf -- "$app_dest" "$cli_dest"
mv "$candidate_app" "$app_dest"
mv "$candidate_cli" "$cli_dest"

print -- "Installed: $app_dest & $cli_dest"
