# Plants vs. Zombies 2: It's About Time

Pure single-player, zero-microtransaction native macOS HD remake of **Plants vs. Zombies 2: It's About Time**, built with **Swift 6**, **Metal 120Hz**, **CoreGraphics @2x Retina**, **AVAudioEngine multi-era DSP synthesis**, and **SQLite3 WAL**.

## Architecture

- **6 Iconic Spacetime Eras & 36 Campaign/Boss Levels**: Ancient Egypt (Ra sun-pull, Sandstorms, Pharaoh sarcophagi, Zombot Sphinx-inator), Pirate Seas (open sea chasms, boarding planks, Swashbucklers, Imp Cannons, Zombot Plank Walker), Wild West (mouse-draggable Rail Minecarts, Prospectors, Pianists, Zombie Chickens, Zombot War Wagon), Kongfu World (glowing Yin-Yang Bagua Taiji Tiles generating Plant Food, Weapon Stands, Qigong pull & Resistant Radish block, Blade-Wielding Hero Mech), Far Future (color-linked Power Tiles cascading simultaneous Plant Food bursts, 3-row EM Shields, Mecha-Football, Zombot Tomorrow-tron), and Dark Ages (Sun/Leaf Rune Graves, projectile-reflecting Jesters, sheep-cursing Wizards, Zombot Dark Dragon).
- **42 Iconic Plants & 1–5 Tier Single-Player Upgrade Lab**: Full PvZ 2 roster (Bloomerang, Bonk Choy, Snapdragon, Coconut Cannon, Lightning Reed, Winter Melon, Resistant Radish, Fire Gourd, Heavenly Peach, Laser Bean, Citron, E.M.Peach, Infi-nut, Power Lily, Tile Turnip, Magnifying Grass, Sun Bean, Lava Guava, and classics) with 1–5 Tier progression, Tier 4/5 auto-Plant-Food burst on plant, and Tactical Power-Ups (Power Toss, Power Zap, Power Snow, Tactical Cuke).
- **Live Zero-Restart Trainer & Direct Stage Select**: Accessible via the native macOS menu bar and a non-freezing floating AppKit utility window (`⌘K`), supporting instant mid-battle toggles for Infinite Sun/Coins/Gems/Plant Food, Zero Cooldown, Max Tier 5, Invincible Plants, One-Hit Kill, `1x/2x/3x` speed, and 36-stage direct warp.

## Controls

| Action | Input |
| --- | --- |
| Plant / Collect Sun & Drops | Left Click / Cursor Hover |
| Plant Food Ultimate | Click/Drag Plant Food Leaf or `Space` / `F` |
| Slide Rail Minecart | Drag Minecart Up/Down with Mouse |
| Tactical Power-Ups | `1` Power Toss, `2` Power Zap, `3` Power Snow, `4` Tactical Cuke |
| Dig Up Plant | `S` or Right Click |
| Live Trainer & Stage Select | `⌘K` (`F1`–`F9` hotkeys, `⌘1`–`⌘3` speed) |

## CLI Reference

```bash
pvz2 verify-campaign
pvz2 verify-trainer
pvz2 simulate --all-36
pvz2 simulate --all-36 --cheats
pvz2 snapshot --scene all --out /tmp/pvz2-shots --scale 2
pvz2 render-icon --out /tmp/pvz2_icon.png --size 1024
pvz2 audio-check --json
pvz2 bench --frames 2400 --render-frames 60
```
