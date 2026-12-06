# Tank Classics

Native macOS ultimate anthology of classic tank games — running **100% authentic original NES ROMs and Flash SWFs** completely offline via bundled JSNES and Ruffle WebAssembly inside a Swift 6 / AppKit host.

Every title includes both its **Original Edition** and a **True God Mode Edition** (real ActionScript AVM1/AVM2 bytecode patches for Flash titles, and frame-locked 6502 RAM cheat engines for FC/NES titles) with one-click switching, dual Bluetooth controller support, and zero external network access.

## Architecture

- **Dual Offline Authentic Runtimes**: Bundled Ruffle WebAssembly (`OriginalPlayer/player/`) for Flash SWFs and pure-local JSNES (`OriginalPlayer/nes/jsnes.min.js`) for FC/NES ROMs, served strictly from a sandboxed `tank-local://` `WKURLSchemeHandler` with zero outbound requests.
- **True Bytecode & RAM God Modes**: Every Flash entry pairs its verified `original.swf` with a deterministic bytecode-patched `god.swf` (distinct SHA-256); every NES entry runs a real-time 6502 RAM cheat engine (infinite P1/P2 lives, fortified steel eagle base, shields).
- **Four Curated Tank Categories**:
  - **FC Classics (`fc`)**: Iconic 8-bit Famicom / NES tank classics (`Battle City 1985`, `Tank 1990`, and classic FC tank spin-offs).
  - **Campaign & Upgrades (`campaign`)**: Top-down armored progression, tank upgrade campaigns, and Bubble Tanks evolution series.
  - **Multiplayer Maze (`maze`)**: Local 1–3 player ricochet maze battles (`Tank Trouble`, arena tank duels).
  - **Ballistics & Arena (`ballistics`)**: Explosive launch physics and artillery classics (`IndestructoTank!`, `Indestruc2Tank`, `IndestructoTank! AE`, and heavy artillery battles).
- **Native macOS Swift 6 Host (`TankClassicsApp`)**: Dark/Light adaptive AppKit collection lobby with category filtering, real gameplay capture covers, minimal non-intrusive top control strip, per-game controls/cheats overlay (`⌘/`), and native `AVAudioEngine` stereo PCM bridge (`tankAudio`).
- **Dual GameController & Zero-Ghosting Keyboard Bridge**: Native `GameController` polling maps up to two Bluetooth controllers (Xbox / PlayStation / Nintendo Switch Pro) simultaneously to 1P/2P Flash keyboard events or NES joypad registers.
- **High-Craft Icon & Old Games Hub Integration**: Procedural 1024px CoreGraphics `AppIcon.icns`, SHA-256 pinned `OriginalPlayer/catalog.json`, `old-game.json` manifest, and atomic packaging via `scripts/package_app.sh`.

## Controls

| Action | Keyboard | Controller |
| :--- | :--- | :--- |
| Move (1P) | WASD or Arrow Keys | D-Pad / Left Stick (P1) |
| Fire / Action (1P) | Space / J / Mouse Left | A / X / Right Trigger (P1) |
| Move (2P) | Arrow Keys | D-Pad / Left Stick (P2) |
| Fire / Action (2P) | K / Right Shift / M / Enter | A / X / Right Trigger (P2) |
| Start / Pause | Enter / P | Menu / Start |
| Select / Mode | Shift / Tab | Options / Select |
| Return to Lobby | `⌘L` | Options / L3+R3 |
| Toggle Original / God Mode | `⌘G` | Toolbar Action |
| Restart Current Game | `⌘R` | Toolbar Action |
| Mute / Unmute Audio | `⌘⌥M` | Toolbar Action |
| Toggle Controls & Cheats Guide | `⌘/` | Toolbar Action |

## CLI Reference

Install and verify via `scripts/package_app.sh`, which places the native app at `/Applications/Tank Classics.app` and the CLI at `~/.local/bin/tank-classics`.

```bash
# List all curated tank games in JSON format
tank-classics list-games --json

# Inspect metadata, SHA-256 digests, and controls for a specific title
tank-classics game-info --game battle-city-1985 --mode god --json

# Verify all catalog entries, SHA-256 digests, iNES headers, and original/god byte divergence
tank-classics verify-catalog --json

# Launch a specific title directly in Original or God Mode
tank-classics launch --game indestructotank-1 --god-mode
tank-classics launch --game tank-trouble --mute

# Render the 1024px master AppIcon PNG and hub catalog artwork
tank-classics render-icon --out /tmp/tank_icon.png --size 1024
tank-classics render-assets --out /tmp/tank_assets
```

## Headless Self-Test Contracts

```bash
# Silent offscreen lobby verification (exit 0, zero GUI window)
"/Applications/Tank Classics.app/Contents/MacOS/TankClassicsApp" --self-test-lobby

# Silent offscreen game verification in Original or God Mode
"/Applications/Tank Classics.app/Contents/MacOS/TankClassicsApp" --self-test --game battle-city-1985 --original
"/Applications/Tank Classics.app/Contents/MacOS/TankClassicsApp" --self-test --game indestructotank-1 --god-mode
```
