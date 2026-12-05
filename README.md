# Hobo Brawl

Pure native **Swift 6 + Metal 120 Hz + CoreGraphics @2x Retina + AVAudioEngine Street-Funk DSP + SQLite3 WAL** 1:1 macOS remake of SeethingSwarm & Armor Games' classic October 2008 Flash street beat-'em-up **Hobo** (4399《无敌流浪汉 1》).

## Architecture

- **120 Hz 2.5D Belt-Scroller Combat (`HoboCore`)**: Authentic `600×470` logical (`1200×940` @2x Retina) Z-depth street combat with `260 ms` double-tap sprinting, 4-hit Belly-Strike punch chain (`A-A-A-A`), 3-hit Headbutt & Rear-Kick chain (`S-S-S`), Dash Belly Slam (`Run + A`), Sliding Dropkick (`Run + S`), single-use street Trash Can & Glass Bottle pickup/throwing, and all 6 progressively unlocked bodily combos (`AAS` Spit, `SSA` Snot Rocket, `AS` Mega Belch, `SA` Toxic Fart, `ASA` Vomit Torrent, `SAS` Dung Blast).
- **4 Authentic Street Sections & 4 Bosses (`HoboWorld`)**: Landfill & Hotdogs Alley (`Football Jock` Boss -> `HOTDOGS`), Granny's Coffee & Stoner Park (`Mad Executive` Boss -> `PARKLIFE`), Arus Groceries & Nightclub (`Angry Cop` Boss -> `PUSSYCAT`), and Truck Yard Showdown (`City Dump Truck` vehicle Boss + Final Police Squad -> Prison Cell Surrender Ending & `SUPERHOBO`).
- **Thick-Ink Flash Cartoon Vector Renderer (`HoboRenderer`)**: Hand-crafted SeethingSwarm comic outlines, symmetric top-left Hobo & top-right Target live expression portraits, crimson-gold menus, 2×3 Pause Combo Gallery, 11-beat Intro & 5-beat Prison Ending cutscenes, and 10-size Apple HIG Squircle `AppIcon.icns`.
- **Real-Time Street Funk & Punk Synthesizer (`HoboAudio`)**: Zero-allocation `AVAudioEngine` slap-bass funk & punk-rock BGM loops plus 22 zero-clipping brawl SFX with strict headless silence protection.
- **SQLite3 WAL Persistence (`HoboStorage`)**: Local zero-cloud progress, unlocked combos, checkpoint passwords, and high-score leaderboard in `~/Library/Application Support/HoboBrawl/hobo.sqlite3`.

## Controls

| Action | Keyboard | Controller |
| :--- | :--- | :--- |
| Move (2.5D Street Lane) | `Arrow Keys` / `WASD` | `D-Pad` / `Left Stick` |
| Sprint / Run | Double-tap `Left` / `Right` (or `Shift`) | `L2` / `L3` |
| Punch / Pick Up & Throw | `A` (or `J`) | `X` / `Square` |
| Kick / Headbutt Chain | `S` (or `K`) | `Y` / `Triangle` |
| Pause & View 6 Combos | `P` / `Esc` | `Menu` / `Options` |
| Toggle Mute / Quality | `M` / `Q` | `R1` |

## CLI Reference

```bash
hobo-brawl verify-game --json
hobo-brawl simulate --section all --difficulty normal --json
hobo-brawl snapshot --scene all --out /tmp/hobo_shots --scale 2
hobo-brawl render-icon --out /tmp/hobo_icon.png --size 1024
hobo-brawl audio-check --json
hobo-brawl bench --frames 2400 --render-frames 120 --json
```
