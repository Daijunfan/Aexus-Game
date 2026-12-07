# Plants vs. Zombies

A 100% authentic native Apple Silicon (`arm64`) macOS edition of PopCap's 2009 classic *Plants vs. Zombies: Game of the Year Edition* (`1.2.0.1073`), powered by the C++20 `PvZ-Portable` engine with original `main.pak` Reanim skeletal animations, particle effects, and Laura Shigihara's dynamic `.mo3` tracker soundtrack. Every classic mode—all 50 Adventure levels including Dr. Zomboss, 20 Mini-Games, Puzzle (Vasebreaker & I, Zombie + Endless), Survival (Normal, Hard & Pool Endless), Zen Garden, Suburban Almanac, Crazy Dave's Twiddydinkies, and Tree of Wisdom—is faithfully preserved alongside non-intrusive native macOS menu bar enhancements.

## Architecture

- **Native Apple Silicon Core (`C++20` + `SDL3` + `OpenGL ES 2.0`)**: Runs natively on `arm64` macOS at authentic `100 Hz` internal game logic (`10 ms` fixed tick) with smooth `60/120 Hz` presentation and crisp 4:3 window resizing (`800×600` base / `2x` Retina `1600×1200` offscreen capture).
- **100% Original PopCap GOTY Assets**: Loads official `main.pak` and `properties/` data directly—zero hand-drawn approximations—preserving all 49 plants, 26 zombies, Reanim skeletal rigs, particle systems, and bitmap fonts.
- **Authentic Dynamic Audio (`SDL3_mixer` + `libopenmpt`)**: Decodes and mixes the original `mainmusic.mo3` tracker module with dynamic horde drum/bass layers and full sound effect fidelity.
- **Non-Intrusive Native macOS Menu Bar (`AppKit` / `Objective-C++`)**: Injects convenience toggles directly into the macOS menu bar without altering a single pixel of the classic tombstone main menu or in-game HUD.
- **Original & Portable Saves**: Fully compatible with original PC GOTY profiles (`users.dat`, `user*.dat`) and cross-platform `.v4` TLV mid-level saves.
- **Headless CLI & Self-Test Driver**: Supports silent background self-testing (`--self-test`), `@2x` offscreen scene snapshots, full-mode automated verification, combat simulation, and `.mo3` audio verification with zero foreground windows or speaker output.

## Game Modes

- **Adventure Mode (50 Levels)**: Day (1-1 to 1-10), Night (2-1 to 2-10), Pool (3-1 to 3-10), Fog (4-1 to 4-10), and Roof (5-1 to 5-10) culminating in the Dr. Zomboss battle.
- **Mini-Games (20 Modes)**: ZomBotany 1 & 2, Wall-nut Bowling 1 & 2, Slot Machine, It's Raining Seeds, Beghouled & Twist, Invisi-ghoul, Seeing Stars, Zombiquarium, Portal Combat, Column Like You See 'Em, Bobsled Bonanza, Zombie Nimble Zombie Quick, Whack a Zombie, Last Stand, Pogo Party, and Dr. Zomboss's Revenge.
- **Puzzle Mode (18 Levels + 2 Endless)**: Vasebreaker 1–9 & Vasebreaker Endless; I, Zombie 1–9 & I, Zombie Endless.
- **Survival Mode (10 Stages + Pool Endless)**: Day, Night, Pool, Fog, and Roof (Normal 5 Flags & Hard 10 Flags) plus Survival: Pool Endless.
- **Extras & Progression**: Zen Garden (Main Garden, Mushroom Garden, Aquarium Garden), Suburban Almanac (49 Plants & 26 Zombies), Crazy Dave's Twiddydinkies Shop, and Tree of Wisdom.

## Live Cheats & Arbitrary Stage Picker (Zero UI Pollution)

All live cheats and stage-picking controls reside strictly in the native macOS **作弊器 (Cheats)** & **任意选关 (Stage Picker)** menus and an optional **non-activating floating `NSPanel`** (`⌘⌥T`), keeping the classic 2009 4:3 canvas 100% untouched and never freezing active gameplay:

- **Infinite Coins (`⌘⌥C`)**: Locks wallet at `$999,990` (`mCoins = 99,999`) with zero deduction and opens all Crazy Dave shop pages & items immediately.
- **999 Diamonds & Infinite Zen Garden Supplies (`⌘⌥D` / `⌘⌥G`)**: One-click 999 Diamonds (`+$999,990` + celebratory Reanim gem drop) and live `x99` Fertilizer, Bug Spray, Chocolate, and Tree Food with Stinky permanently awake and chocolate-boosted.
- **Infinite Sun (`⌘⌥S`) & No Cooldown (`⌘⌥N`)**: Independent live switches for `9,990` sun (with automatic `1,950` Slot Machine safeguard) and instant seed packet recharge.
- **Auto-Collect (`⌘⌥E`), Plant Invincibility (`⌘⌥I`), One-Hit Kill (`⌘⌥K`) & Purple Direct Planting (`⌘⌥P`)**: Gather field drops automatically without triggering level-end awards; immune plants against bites, Gargantuars, Zambonis, Jack-in-the-Box, Bungees, and Zomboss (auto-bypassed in *I, Zombie*); 1-hit kill through shields/balloons/Gargantuars/Zomboss; plant all 8 purple upgrade cards directly without base plants.
- **Live Game Speed (`⌘⌥1` / `⌘⌥2` / `⌘⌥3`) & Classic Balance Restore (`⌘⌥R`)**: Switch between `1x`, `2x`, and `3x` speed anytime or reset all cheats to classic 2009 balance without restarting the level.
- **Arbitrary Stage Picker (`111` Direct Targets)**: Jump seamlessly to any of the 50 Adventure levels (`1-1`–`5-10`, including `⌘⌥B` 1-click Dr. Zomboss), 20 Mini-Games, 18 Puzzle stages + 2 Endless modes, 10 Survival stages + **Survival: Pool Endless with custom Flag/Wave retargeting** (fresh start or in-place preserving planted lawn formations), Zen Gardens (Greenhouse, Mushroom, Aquarium), Tree of Wisdom, Crazy Dave's Shop, and Suburban Almanac.

## Controls

| Action | Keyboard / Mouse | Notes |
| --- | --- | --- |
| Plant Seed / Collect Sun & Coins | Left Click | Drag or click to place plants and gather sun/coins |
| Cancel Held Seed or Shovel | Right Click / `Esc` | Returns seed packet or shovel to toolbar |
| Pause / Resume | `Space` | Pauses active gameplay |
| Options Menu | `Esc` | Opens in-game menu when cursor is empty |
| Skip Cutscene / Advance Dialog | `Enter` / `Space` | Advances Crazy Dave dialogue and level intros |
| Unlock All Modes & Levels | `⌘⌥U` | Native macOS `Game` menu |
| Unlimited Sun & No Cooldown | `⌘⌥S` | Native macOS `Game` menu |
| 1x / 2x Game Speed | `⌘⌥F` | Native macOS `Game` menu |
| Mute Audio | `⌘⌥M` | Native macOS `Game` menu |
| Restore Classic Defaults | `⌘⌥R` | Native macOS `Game` menu |

## CLI Reference

The packaged CLI (`~/.local/bin/plants-vs-zombies`) wraps the native `.app` binary for direct mode launch, silent headless verification, and `@2x` offscreen rendering:

```bash
# Silent headless health check (exit 0, zero GUI window, zero audio)
"/Applications/Plants vs. Zombies.app/Contents/MacOS/PlantsVsZombies" --self-test

# Launch directly into a specific game mode
plants-vs-zombies adventure
plants-vs-zombies minigames
plants-vs-zombies puzzle
plants-vs-zombies survival
plants-vs-zombies endless
plants-vs-zombies zengarden
plants-vs-zombies almanac
plants-vs-zombies shop

# Capture a @2x offscreen gameplay snapshot silently
plants-vs-zombies snapshot --scene title --out /tmp/pvz_menu.png --scale 2
plants-vs-zombies snapshot --scene day --out /tmp/pvz_day.png --scale 2
plants-vs-zombies snapshot --scene boss --out /tmp/pvz_boss.png --scale 2

# Render the 1024px master macOS AppIcon
plants-vs-zombies render-icon --out /tmp/pvz_icon_1024.png --size 1024

# Automated headless cheat assertions, 107-stage traversal, panel snapshots & benchmark
plants-vs-zombies verify-cheats
plants-vs-zombies verify-modes
plants-vs-zombies list-stages
plants-vs-zombies snapshot-panel --tab all --out /tmp/pvz_panel --scale 2
plants-vs-zombies simulate
plants-vs-zombies audio-check
plants-vs-zombies bench
```

## Building & Installation

Build the self-contained native `arm64` `.app` bundle and install both `/Applications/Plants vs. Zombies.app` and `~/.local/bin/plants-vs-zombies` in one step:

```bash
./scripts/package_app.sh
```

Once installed, `/Applications/Old Games.app` automatically detects `Plants vs. Zombies` via `old-game.json` and marks it as **Installed (`PLAY`)**.
