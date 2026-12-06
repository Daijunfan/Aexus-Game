#!/bin/zsh
set -euo pipefail

APP_NAME="Mario Combat.app"
DEST_APP="/Applications/Mario Combat.app"
CLI_DEST="$HOME/.local/bin/mario-combat"
BUNDLE_ID="com.oldgames.mario-combat"
VERSION="1.0.0"

ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
STAGE_ONLY=0

usage() {
  cat <<'EOF'
Usage: scripts/package_app.sh [--stage-only] [--install]

  --stage-only  Build and sign a uniquely named bundle under dist/ without installing.
  --install     Build, sign and install to /Applications/Mario Combat.app (default).
  --help        Show this help.
EOF
}

for argument in "$@"; do
  case "$argument" in
    --stage-only) STAGE_ONLY=1 ;;
    --install) STAGE_ONLY=0 ;;
    --help|-h) usage; exit 0 ;;
    *) print -u2 -- "Unknown option: $argument"; usage >&2; exit 64 ;;
  esac
done

cd "$ROOT"
if [[ ! -f "$ROOT/assets/AppIcon.icns" ]]; then
  print -u2 -- "Missing Manager-supplied icon: $ROOT/assets/AppIcon.icns"
  exit 66
fi
mkdir -p "$ROOT/dist"
STAMP="$(/bin/date -u '+%Y%m%dT%H%M%SZ')"
STAGED_APP="$ROOT/dist/${APP_NAME%.app}-$STAMP-$$.app"
if [[ -e "$STAGED_APP" ]]; then
  print -u2 -- "Refusing to overwrite existing staged bundle: $STAGED_APP"
  exit 73
fi

print -- "[1/6] Building Swift 6 release products"
swift build -c release

print -- "[2/6] Creating unique app bundle"
mkdir -p "$STAGED_APP/Contents/MacOS" "$STAGED_APP/Contents/Resources"
ditto "$ROOT/OriginalPlayer" "$STAGED_APP/Contents/Resources/OriginalPlayer"
install -m 755 "$ROOT/.build/release/MarioCombatApp" "$STAGED_APP/Contents/MacOS/MarioCombatApp"
install -m 755 "$ROOT/.build/release/mario-combat" "$STAGED_APP/Contents/MacOS/mario-combat"

install -m 644 "$ROOT/assets/AppIcon.icns" "$STAGED_APP/Contents/Resources/AppIcon.icns"

print -- "[3/6] Writing bundle metadata"
cat > "$STAGED_APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>zh_CN</string>
  <key>CFBundleExecutable</key><string>MarioCombatApp</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>Mario Combat</string>
  <key>CFBundleDisplayName</key><string>Mario Combat</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.games</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

print -- "[4/6] Signing staged bundle"
codesign --force --deep --sign - "$STAGED_APP"

if (( STAGE_ONLY )); then
  print -- "[5/6] Stage-only requested; installation skipped"
  print -- "[6/6] Staged: $STAGED_APP"
  exit 0
fi

print -- "[5/6] Installing with exact-bundle upgrade protection"
INSTALL_STAGE="/Applications/.Mario Combat.stage-$STAMP-$$.app"
APP_BACKUP="/Applications/.Mario Combat.backup-$STAMP-$$.app"
APP_FAILED="/Applications/.Mario Combat.failed-$STAMP-$$.app"
CLI_LINK_EXISTS=0

if [[ -L "$DEST_APP" ]]; then
  print -u2 -- "Refusing to replace an app-bundle symlink: $DEST_APP"
  exit 73
fi
if [[ -e "$DEST_APP" ]]; then
  if [[ ! -f "$DEST_APP/Contents/Info.plist" ]]; then
    print -u2 -- "Refusing to replace a non-app destination: $DEST_APP"
    exit 73
  fi
  EXISTING_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$DEST_APP/Contents/Info.plist" 2>/dev/null || true)"
  if [[ "$EXISTING_BUNDLE_ID" != "$BUNDLE_ID" ]]; then
    print -u2 -- "Refusing to replace bundle with identifier '$EXISTING_BUNDLE_ID' at $DEST_APP"
    exit 73
  fi
fi

if [[ -L "$CLI_DEST" ]]; then
  CLI_TARGET="$(/usr/bin/readlink "$CLI_DEST")"
  if [[ "$CLI_TARGET" != "$DEST_APP/Contents/MacOS/mario-combat" ]]; then
    print -u2 -- "Refusing to replace unrelated CLI symlink: $CLI_DEST -> $CLI_TARGET"
    exit 73
  fi
  CLI_LINK_EXISTS=1
elif [[ -e "$CLI_DEST" ]]; then
  print -u2 -- "Refusing to replace a non-symlink CLI destination: $CLI_DEST"
  exit 73
fi

if [[ -e "$INSTALL_STAGE" || -L "$INSTALL_STAGE" || -e "$APP_BACKUP" || -L "$APP_BACKUP" || -e "$APP_FAILED" || -L "$APP_FAILED" ]]; then
  print -u2 -- "An installation staging or backup path already exists; refusing to overwrite it."
  exit 73
fi

mkdir -p "$(dirname "$DEST_APP")" "$(dirname "$CLI_DEST")"
ditto "$STAGED_APP" "$INSTALL_STAGE"

if [[ -e "$DEST_APP" ]]; then
  mv "$DEST_APP" "$APP_BACKUP"
fi
if ! mv "$INSTALL_STAGE" "$DEST_APP"; then
  if [[ -e "$APP_BACKUP" ]]; then mv "$APP_BACKUP" "$DEST_APP"; fi
  print -u2 -- "Could not promote staged app; previous installation restored when present."
  exit 1
fi

if (( ! CLI_LINK_EXISTS )); then
  if ! ln -s "$DEST_APP/Contents/MacOS/mario-combat" "$CLI_DEST"; then
    mv "$DEST_APP" "$APP_FAILED"
    if [[ -e "$APP_BACKUP" ]]; then mv "$APP_BACKUP" "$DEST_APP"; fi
    print -u2 -- "CLI link creation failed; new bundle retained at $APP_FAILED and previous app restored when present."
    exit 1
  fi
fi

print -- "[6/6] Installed $DEST_APP"
print -- "CLI: $CLI_DEST"
if [[ -e "$APP_BACKUP" ]]; then
  print -- "Previous Mario Combat bundle retained at: $APP_BACKUP"
fi
