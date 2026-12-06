#!/bin/zsh
# Exercise shipping entry points without starting the GUI or a hardware audio graph.
set -euo pipefail
cd "${0:A:h:h}"
swift test
swift build -c release
bin="$(swift build -c release --show-bin-path)/HammerOfThor"
work="$(mktemp -d "${TMPDIR:-/tmp}/thor-review.XXXXXX")"
trap 'rm -rf "$work"' EXIT
"$bin" --self-test
"$bin" --simulate
"$bin" --bench
"$bin" --bench --scale 2
for scene in menu realm{1..6} thunder shop equipment boss guide controls result; do
  "$bin" --snapshot "$work/$scene.png" --scene "$scene" --scale 2
done
"$bin" --render-icon "$work/icon.png" --size 1024
python3 - "$work" <<'PY'
from pathlib import Path
import hashlib, struct, sys
p=Path(sys.argv[1]); files=sorted(p.glob('*.png'))
assert len(files)==15
digests=set()
for f in files:
    data=f.read_bytes()
    assert data[:8]==b'\x89PNG\r\n\x1a\n', f
    w,h=struct.unpack('>II',data[16:24])
    if f.stem in ('guide','controls'):
        assert w==2304 and h>1440, f
    else:
        assert (w,h)==((1024,1024) if f.stem=='icon' else (2304,1440)), f
    digests.add(hashlib.sha256(data).digest())
assert len(digests)==len(files)
print('14 distinct native captures and icon verified')
PY
