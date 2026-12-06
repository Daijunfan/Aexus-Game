#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
export DUO_SILENT=1
bin="$(swift build -c release --show-bin-path)/duo-zombie-heroes"
"$bin" render-icon --size 1024 --out assets/icon-master.png
mkdir -p .work/AppIcon.iconset
for size in 16 32 128 256 512; do
    for factor in 1 2; do
        px=$((size * factor));name="icon_${size}x${size}"
        if (( factor == 2 )); then name+="@2x"; fi
        sips -z "$px" "$px" assets/icon-master.png --out ".work/AppIcon.iconset/$name.png" >/dev/null
    done
done
iconutil -c icns .work/AppIcon.iconset -o assets/AppIcon.icns
scenes=(lobby hero combat shop assist keys)
files=(cover hero shot1 shot2 shot3 shot4)
for (( i=1;i<=${#scenes};i++ )); do
    "$bin" snapshot --scene "$scenes[i]" --scale 2 --out "assets/$files[i].png"
done
