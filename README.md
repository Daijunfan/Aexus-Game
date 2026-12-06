# Mini Warriors
A native macOS offline interpretation of Triniti's 2013 fantasy strategy game.

## Architecture
- Swift 6 / AppKit / CoreGraphics native renderer; SQLite3 runtime linked.
- Campaign, deployment, battle, tavern and hero collection scenes; 32 differentiated heroes, 10 troop classes and 60 offline stages.
- Local-only progression concept; no login, ads, network services or purchases.
- Original-era design research is documented in `/tmp/mini-warriors-ref/ORIGINAL_SPEC.md` during development; source citations are in release notes.

## Controls
- Drag to inspect / deploy, Space pause, 1–3 battle speed, R recenter.

## CLI Reference
- `mini-warriors launch`
- `mini-warriors snapshot --scene battle --out /tmp/battle.png --scale 2`
- `mini-warriors verify-campaign`
- `mini-warriors simulate --units 1000`
- `mini-warriors audio-check`
- `mini-warriors bench`
- `mini-warriors render-icon --out /tmp/icon.png`

## Research / fidelity notes
The 2013 original is the Algers fantasy game, not the 2016 Three Kingdoms sequel. Launch-era evidence supports 50+ heroes, 10+ skills and 200+ stages, autonomous platoon combat, formations, tavern recruitment and equipment progression. See `docs/ORIGINAL_SPEC.md` for source-based notes and explicit uncertainty boundaries.

## Prototype scope disclosure
This repository is an early native visual/packaging prototype, not a completed 1:1 game. Its current screenshots and scene renderer are procedural mockups, not screenshots captured from a running gameplay simulation. CLI `simulate` and `bench` are contract smoke checks / CPU raster baselines, not measured 1,000-agent combat. The app currently opens a static campaign-map view; persistence, interactive gameplay, real audio, 120 Hz Metal rendering, combat AI, and the requested complete campaign/economy systems remain unimplemented. No claim of original assets or exact hero canon is made.
