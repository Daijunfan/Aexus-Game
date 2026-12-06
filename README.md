# PvZ Fusion

Native Apple Silicon (`arm64`) Swift 6 edition of **Plants vs. Zombies: Fusion Edition (《植物大战僵尸：融合版》)** featuring real-time lawn stacking fusion, 112 playable plants & catalysts (73 multi-tier & ultimate fusions across 116 dynamic recipes), interactive synthesis tree almanac, 4 full game modes (47 stages), and a non-blocking live zero-restart Trainer & Stage Selector.

## Architecture

- **Real-Time Dynamic Lawn Stacking Fusion Engine (`FusionCore`)**: Supports multi-layer grid occupancy (`Lily Pad` / `Flower Pot` carrier + `Main Plant` + `Pumpkin / Steel / Laser / Mecha Shell`), real-time hover emerald/golden aura highlighting with translucent target plant ghost preview, Seed-to-Lawn stacking, and **Fusion Glove (`融合手套`)** Lawn-to-Lawn drag-stacking across 116 recipes and 73 fusion/ultimate plants (including **究极樱桃战神**, **究极黑曜石高坚果**, **究极绿宝石伞**, **究极加农炮**, **究极樱桃机枪**, **究极寒冰/太阳神机枪**, and **玄钢地刺王**).
- **Four Complete Game Modes**: 25-stage **Adventure Mode** (Day, Night, Pool, Fog, Rooftop), 12-stage **Ultimate Odyssey Mode** with live 3-choice Exclusive Synergy Modifiers, 8-stage **I, Zombie Fusion & Fusion Riddle Challenges**, and **10-Flag / Endless Fusion Survival**.
- **PopCap-Authentic Composite Sprite & Audio Pipeline (`FusionAssets` & `FusionAudio`)**: High-DPI Reanim-composited dual-pose sprites, `AVAudioEngine` multi-channel PopCap-timbre sound effects & procedural Grasswalk-inspired BGM (strictly silent in `--self-test` and headless CLI), and `SQLite3` WAL persistence (`~/Library/Application Support/PvZFusion/pvz_fusion.sqlite3`).
- **120Hz Native AppKit Canvas & Non-Freezing Windows (`FusionUI`)**: `.common` RunLoop 120Hz battle loop paired with independent `AlmanacWindowController` (interactive Bézier recipe tree) and `TrainerWindowController` (live zero-restart cheats & direct 47-stage warp).

## Controls

| Action | Shortcut / Input |
| :--- | :--- |
| Plant Seed / Stack-Fuse on Lawn / Collect Loot | Left Click |
| Cancel Held Card or Tool | Right Click / `Esc` |
| Select Deck Slot `1`–`9` / Pick Modifier `1`–`3` | `1` – `9` |
| Toggle Fusion Glove (Lawn-to-Lawn Fusion) | `G` |
| Toggle Shovel | `S` |
| Fusion Recipe Almanac & Synthesis Tree | `⌘B` / `B` |
| Live Zero-Restart Trainer & Stage Selector | `⌘K` / `K` |
| Live Cheats (`Sun`, `Coins`, `Diamonds`, `No CD`, `All Ultimates`, `God`, `1-Hit`, `Auto-Collect`) | `⌘⌥1` – `⌘⌥8` (Reset `⌘⌥0`) |

## CLI Reference

```bash
pvz-fusion --self-test
pvz-fusion verify-fusions --json
pvz-fusion verify-modes --json
pvz-fusion verify-trainer --json
pvz-fusion simulate --stage ody_12 --seconds 30 --cheats --json
pvz-fusion render-icon --out assets/icon_1024.png --size 1024
pvz-fusion snapshot --scene fusion_preview --out assets/shot1.png --scale 2
pvz-fusion bench --frames 1200 --json
```
