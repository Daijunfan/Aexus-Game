#!/bin/zsh
set -euo pipefail
ROOT="${0:A:h:h}"; APP="/Applications/Mini Warriors.app"; CLI="$HOME/.local/bin/mini-warriors"
cd "$ROOT"; swift build -c release
BIN="$ROOT/.build/release/MiniWarriorsApp"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/Mini Warriors.app/Contents/MacOS" "$TMP/Mini Warriors.app/Contents/Resources" "${CLI:h}"
cp "$ROOT/assets/AppIcon.icns" "$TMP/Mini Warriors.app/Contents/Resources/AppIcon.icns"
cp "$BIN" "$TMP/Mini Warriors.app/Contents/MacOS/MiniWarriorsApp"
cat > "$TMP/Mini Warriors.app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleExecutable</key><string>MiniWarriorsApp</string><key>CFBundleIdentifier</key><string>com.oldgames.miniwarriors</string><key>CFBundleName</key><string>Mini Warriors</string><key>CFBundleIconFile</key><string>AppIcon</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1.0.0</string><key>CFBundleVersion</key><string>1</string><key>LSMinimumSystemVersion</key><string>13.0</string><key>LSApplicationCategoryType</key><string>public.app-category.strategy-games</string><key>NSHighResolutionCapable</key><true/></dict></plist>
PLIST
printf 'APPL????' > "$TMP/Mini Warriors.app/Contents/PkgInfo"
cat > "$TMP/mini-warriors" <<CLI
#!/bin/zsh
if [[ "\$1" == launch ]]; then shift; exec open -a "$APP"; fi
exec "$APP/Contents/MacOS/MiniWarriorsApp" "\$@"
CLI
chmod +x "$TMP/Mini Warriors.app/Contents/MacOS/MiniWarriorsApp" "$TMP/mini-warriors"
codesign --force --sign - "$TMP/Mini Warriors.app" >/dev/null
rm -rf "$APP"; ditto "$TMP/Mini Warriors.app" "$APP"; install -m 755 "$TMP/mini-warriors" "$CLI"
