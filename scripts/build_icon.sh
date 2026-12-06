#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
work="$(mktemp -d "${TMPDIR:-/tmp}/hammer-icon.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir "$work/AppIcon.iconset"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""; if (( scale == 2 )); then suffix='@2x'; fi
    pixels=$((size*scale))
    sips -s format png -z "$pixels" "$pixels" assets/icon_1024.png --out "$work/AppIcon.iconset/icon_${size}x${size}${suffix}.png" >/dev/null
  done
done
iconutil -c icns "$work/AppIcon.iconset" -o assets/AppIcon.icns
