# Fireboy & Watergirl: The Forest Temple

A pure native **Swift 6 + AppKit + Metal 120 Hz + CoreGraphics @2x Retina + AVAudioEngine Real-Time DSP + SQLite3 WAL + GameController** 1:1 remake of Oslo Albet's 2009 classic *Fireboy & Watergirl 1: The Forest Temple* (`1280×900` logical chamber, `2560×1800` @2x Retina pipeline, zero Electron/WebView/Flash dependencies).

## Architecture

- **`TempleCore`**: Deterministic `120 Hz` (`dt = 1/120s`) dual-character physics engine (`80ms` coyote time, `100ms` jump buffer, variable short-hop cut, smooth `45°` & `26.57°` mossy stone slopes, rigid-body carved stone blocks, directional levers, parallel OR/AND pressure buttons, zero-slip moving platforms with anti-crush safety, rising wind shafts, RLE Ghost replay engine, and `TempleAutoSolver` cooperative planner).
- **`TempleLevels`**: Complete **32-level** Forest Temple campaign across the authentic `1 → 2 → 3 → 4` five-branch Temple Map DAG — **Hexagon** (Standard Cooperative), **Triangle** (Simultaneous Mirrored), and **Cut-Diamond** (Green Emerald Vault) chambers, plus `TempleLevelVerifier`.
- **`TempleRenderer`**: `120 Hz` @2x Retina procedural Forest Temple warm olive-ochre stone masonry, dark brick cavern walls, flickering torches, animated multi-wave lava/water/bubbling-mud basins, expressive chibi Fireboy & Watergirl rigs with animated flame crown & flowing water ponytail, interactive 32-node Temple Map, vine-wrapped carved stone timer HUD, Victory/Retry/Pause stone tablets, and multi-resolution macOS `AppIcon`.
- **`TempleAudio`**: Thread-safe zero-allocation `AVAudioEngine` DSP synthesizer (`OSAllocatedUnfairLock`) featuring a 16-bar rosewood marimba, kalimba, bamboo flute, tribal Udu/hand-drum soundtrack with Schroeder stone cavern reverb, 14 procedural SFX cues, and silent offline waveform diagnostics.
- **`TempleStorage`**: Native C `SQLite3` WAL database (`~/Library/Application Support/FireboyWatergirl/temple.sqlite3`) persisting 32-level progress, best clear times, gem counts, A/B/C ranks, settings, and deterministic Ghost replays.
- **`TempleApp` (`FireboyWatergirlApp`)**: Native macOS `CADisplayLink` (`60..120 Hz` ProMotion) Metal window with 4-Rook RGSS scaling, zero-ghosting concurrent `WASD + Arrow Keys` (2IP SOCD) + dual `GCController` gamepad input, mouse hover/click hit-testing, and silent `--self-test` verification.
- **`TempleCLI` (`fireboy-watergirl`)**: Scriptable headless Unix CLI for level auditing, deterministic 2-player simulation, @2x Retina snapshot export, icon/asset rendering, silent DSP audio checks, 120Hz benchmarking, and SQLite stats inspection.
- **`TempleTests`**: Automated Swift Testing suite verifying 32-level solvability & topology, hazard matrices, slopes, rigid-body stone blocks, levers/buttons/anti-crush, deterministic Ghost replays, DSP audio bounds, and SQLite WAL persistence.

## Controls

- **Fireboy**: `←` / `→` Move, `↑` Jump
- **Watergirl**: `A` / `D` Move, `W` Jump
- **Instant Retry**: `R` (or `Space` on the Game Over stone tablet)
- **Pause / Temple Map**: `Esc`
- **Shortcuts**: `Cmd+M` Toggle Music, `Cmd+G` Toggle Ghost Run, `Cmd+F` Fullscreen
- **Controllers**: Up to two `GCController` gamepads mapped automatically to Fireboy & Watergirl

## CLI Reference

```bash
# List all 32 Forest Temple chambers and metadata
fireboy-watergirl list-levels [--json]

# Verify 32-level geometry, reachability, gem counts, and category contracts
fireboy-watergirl verify-levels [--level <1..32>] [--json]

# Run deterministic 120Hz 2-player clear simulations
fireboy-watergirl simulate [--level <1..32|showcase|all-demos|all>] [--max-seconds 90] [--json]

# Export headless @2x Retina (2560x1800) snapshots or Old Games Hub assets (never steals focus)
fireboy-watergirl snapshot --scene <title|map|level|victory|gameover|pause|assets|all> [--level <1..32>] --out <path> [--json]

# Render native squircle AppIcon PNG (1024px default)
fireboy-watergirl render-icon --out /tmp/fbwg_icon.png --size 1024 [--json]

# Run silent offline DSP audio diagnostics (RMS, peak, zero clipping)
fireboy-watergirl audio-check [--json]

# Benchmark 120Hz physics tick time and 2560x1800 Retina frame rendering
fireboy-watergirl bench [--frames 600] [--render-frames 60] [--level <1..32>] [--json]

# Inspect SQLite WAL player progress and A/B/C rank summary
fireboy-watergirl stats [--db <sqlite_path>] [--json]
```
