# Old Games (`Old Games.app` & `old-games` CLI)

Native **Swift 6 + AppKit / SwiftUI + CoreGraphics + CoreServices FSEvents + SQLite3 WAL + GameController** container launcher for `/Users/djf/develop/CS/old-games/`, crafted to macOS App Store / Apple Arcade design standards.

## Highlights

- **Plug-and-Play Zero-Config Discovery (`OLD_GAMES_SPEC.md`)**: Automatically discovers both installed `.app` games (`Super Mario Bros.`) and source-ready SwiftPM games (`Fireboy & Watergirl`) via `FSEvents` real-time hot-reload, plus any future game added under `/Users/djf/develop/CS/old-games/<slug>/`.
- **One-Click Background Build & Launch**: Compiles and installs source-only games via `scripts/package_app.sh` asynchronously with live step progress without touching game source code, then tracks session playtime via `NSRunningApplication`.
- **macOS App Store / Apple Arcade UI**: Translucent vibrancy sidebar, full-bleed Hero spotlight cards, @2x Retina editorial artwork, 120Hz hover elevation, rich game detail pages, Light/Dark adaptive palette, keyboard shortcuts (`⌘F`, `⌘R`, `⌘1..5`), and `GCController` gamepad navigation.
- **Full Scriptable CLI (`~/.local/bin/old-games`)**: `list`, `inspect`, `scan`, `build`, `launch`, `favorite`, `stats`, `render-icon`, `ui-snapshot`, and `doctor` (all supporting `--json`).

## CLI Reference

```zsh
old-games list --json
old-games inspect super-mario --json
old-games scan --json
old-games build fireboy-watergirl
old-games launch super-mario --self-test
old-games favorite super-mario --on
old-games stats --json
old-games render-icon --out /tmp/icon_1024.png --size 1024
old-games ui-snapshot --scene all --theme both --out /tmp/snapshots --scale 2
old-games doctor --json
```
