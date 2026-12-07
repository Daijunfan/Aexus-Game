#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="Double Edged"
BUNDLE_ID="com.oldgames.doubleedged"
VERSION="1.0.0"
APP_BUNDLE="${APP_NAME}.app"
INSTALL_APP="/Applications/${APP_BUNDLE}"
CLI_INSTALL_DIR="${HOME}/.local/bin"
CLI_INSTALL_PATH="${CLI_INSTALL_DIR}/double-edged"

echo "[1/6] Building DoubleEdgedApp and double-edged CLI (Release)..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
APP_EXEC="${BIN_DIR}/DoubleEdgedApp"
CLI_EXEC="${BIN_DIR}/double-edged"

if [[ ! -x "$APP_EXEC" || ! -x "$CLI_EXEC" ]]; then
    echo "Error: Release executables not found in ${BIN_DIR}" >&2
    exit 1
fi

STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/double-edged-stage.XXXXXX")"
cleanup() {
    rm -rf "$STAGE_DIR"
}
trap cleanup EXIT

STAGED_APP="${STAGE_DIR}/${APP_BUNDLE}"
CONTENTS_DIR="${STAGED_APP}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RES_DIR="${CONTENTS_DIR}/Resources"
ICONSET_DIR="${STAGE_DIR}/AppIcon.iconset"

mkdir -p "$MACOS_DIR" "$RES_DIR" "$ICONSET_DIR"

echo "[2/6] Generating 1024px Spartan Twin-Blade AppIcon.icns and catalog assets..."
MASTER_PNG="${STAGE_DIR}/AppIcon-1024.png"
"$CLI_EXEC" render-icon --out "$MASTER_PNG" --size 1024

for px in 16 32 128 256 512; do
    px2=$((px * 2))
    sips -z "$px" "$px" "$MASTER_PNG" --out "${ICONSET_DIR}/icon_${px}x${px}.png" >/dev/null
    sips -z "$px2" "$px2" "$MASTER_PNG" --out "${ICONSET_DIR}/icon_${px}x${px}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET_DIR" -o "${RES_DIR}/AppIcon.icns"

mkdir -p "${ROOT_DIR}/assets"
"$CLI_EXEC" render-assets --out "${ROOT_DIR}/assets" >/dev/null

echo "[3/6] Bundling OriginalPlayer (2009 Nitrome SWF + Offline Ruffle WASM)..."
cp "$APP_EXEC" "${MACOS_DIR}/DoubleEdgedApp"
cp "$CLI_EXEC" "${MACOS_DIR}/double-edged"
chmod +x "${MACOS_DIR}/DoubleEdgedApp" "${MACOS_DIR}/double-edged"
cp -R "${ROOT_DIR}/OriginalPlayer" "${RES_DIR}/OriginalPlayer"

cat > "${CONTENTS_DIR}/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>Double Edged</string>
    <key>CFBundleExecutable</key>
    <string>DoubleEdgedApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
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

echo "[4/6] Ad-hoc signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "$STAGED_APP"
codesign --verify --deep --strict "$STAGED_APP"

echo "[5/6] Installing atomically to ${INSTALL_APP} and ${CLI_INSTALL_PATH}..."
rm -rf "$INSTALL_APP"
ditto "$STAGED_APP" "$INSTALL_APP"

mkdir -p "$CLI_INSTALL_DIR"
cp "$CLI_EXEC" "${CLI_INSTALL_PATH}.tmp"
chmod +x "${CLI_INSTALL_PATH}.tmp"
codesign --force --sign - "${CLI_INSTALL_PATH}.tmp"
mv -f "${CLI_INSTALL_PATH}.tmp" "$CLI_INSTALL_PATH"

echo "[6/6] Running silent post-install self-test..."
DOUBLE_EDGED_SILENT=1 "${INSTALL_APP}/Contents/MacOS/DoubleEdgedApp" --self-test >/dev/null
echo "Packaged & verified: ${INSTALL_APP} + ${CLI_INSTALL_PATH}"
