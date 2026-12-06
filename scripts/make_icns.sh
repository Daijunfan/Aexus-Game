#!/bin/zsh
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
stage=$(mktemp -d "$root/.icon.XXXXXX")
trap 'rm -rf "$stage"' EXIT
iconset="$stage/AppIcon.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
  sips -s format png -z "$size" "$size" "$root/assets/AppIcon.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
  dpi=$((size*2))
  sips -s format png -z "$dpi" "$dpi" "$root/assets/AppIcon.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$root/assets/AppIcon.icns"
