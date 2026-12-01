# Super Mario Bros. (macOS Native Swift 6 Remake)

Pure native Swift 6 + AppKit + Metal / CoreGraphics nearest-neighbor pixel pipeline + real-time `AVAudioEngine` NES 2A03 APU synthesizer + SQLite WAL + `GameController` gamepad implementation of the 1985 classic **Super Mario Bros.** (World 1-1 through World 8-4, all 32 stages).

## Architecture

- **`MarioCore`**: 60.0988Hz deterministic fixed-step simulation engine, three-tier speed-dependent variable jump physics, corner correction, bump/break/hidden block mechanics, Warp Zones, castle labyrinth loop checkpoints, flagpole & Bowser bridge collapse sequences, full 20+ classic enemy AI, and deterministic closed-loop `MarioAutoPlayer`.
- **`MarioLevels`**: Complete 32-stage dataset (`World 1-1` through `World 8-4`) with 1:1 landmark fidelity in World 1-1/1-2/1-4, underground coin rooms, cloud vine bonuses, underwater coral stages, and topological reachability verification (`LevelVerifier`).
- **`MarioSprites`**: Exact NES 2C02 hardware RGB palette (`#5C94FC` overworld sky, `#D82800` Mario red, `#00A800` pipe green), 8x8 arcade bitmap font, full multi-pose 16x16 & 16x32 pixel-art sprite atlases, offscreen `256x240` pixel framebuffer renderer, optional CRT scanlines, and 1024x1024 pixel-art `AppIcon` renderer.
- **`MarioAudio`**: Real-time 4-channel NES 2A03 DSP synthesizer (2 variable-duty Pulse channels, 32-step Triangle bass, 15-bit LFSR Noise percussion) with complete multi-voice Koji Kondo arrangements and 21 hardware-modeled sound effects, plus silent headless waveform verification.
- **`MarioStorage`**: SQLite3 WAL persistence (`~/Library/Application Support/SuperMarioBros/mario.sqlite3`) for local high-score leaderboards, quick save/load slots, RLE input replays, and translucent Ghost speedrun racing.
- **`MarioApp`**: Crisp 4:3 integer/aspect-locked macOS AppKit + Metal display, zero-chrome retro canvas, `GameController` plug-and-play support, and in-canvas `Esc` retro pixel pause menu.
- **`MarioCLI` (`super-mario`)**: Full headless verification, deterministic simulation, 2x offscreen PNG snapshot rendering, audio waveform check, and frame-time benchmark CLI.

## Controls

| Action | Keyboard | Controller (`GCController`) |
| --- | --- | --- |
| Move / Crouch / Enter Pipe | `Arrow Keys` or `WASD` | D-Pad / Left Stick |
| Jump / Swim | `Space` / `Z` / `K` / `Up` | `A` (South Button) |
| Dash / Fireball | `Shift` / `X` / `J` | `B` / `X` (West / East Button) |
| Start / Confirm | `Return` / `Space` | `Menu` / `A` |
| Select Mode | `Tab` | `Options` |
| Retro Pause Menu | `Esc` / `P` | `Menu` |
| Quick Save / Quick Load | `F5` / `F8` | via `Esc` Pause Menu |
| Toggle CRT Scanlines / Mute | `⌘T` / `⌘M` | via `Esc` Pause Menu |
| Toggle Fullscreen | `⌘F` | — |

## CLI Reference (`super-mario`)

```zsh
super-mario list-levels
super-mario verify-levels
super-mario simulate --level 1-1 --scenario w1_1_full --json
super-mario snapshot --scene title --out /tmp/title_2x.png --scale 2
super-mario audio-check
super-mario bench --frames 3600
super-mario leaderboard
super-mario replays
```
