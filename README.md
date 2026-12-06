# Hammer of Thor — Native macOS reconstruction

A native Swift 6 / SwiftUI / CoreGraphics adaptation of **Barbarian Warrior vs Zombie Defense ACT TD – Hammer of Thor** (App Store ID 678249911, 1.46). This is an original implementation, not a binary or asset redistribution.

## Verified historical identity

Archived catalogues identify Liang Yuan as developer, release 2013-09-23, update 2014-02-02, version 1.46, 49.07 MB, iOS 4.3+, universal iPhone/iPad, and final release note “Fixed minor bugs.” The original description says the player leads a fantasy army to defend a magic gem against zombie hordes, earns gold, recruits allies, upgrades hero/skills/soldiers, and collects equipment. Screenshots show a retro pixel-art battle roster, equipment and skill pages, wave progression, 6 scenes / 50 stages, and a wave counter exceeding 100 in the later survival-like flow. The app's own archive pages do not substantiate the requested hammer-throw / rage / dodge / boss catalogue, so those were not presented as original mechanics.

## Architecture

- Swift 6, SwiftUI, CoreGraphics Canvas; SQLite3 persistence with WAL.
- 50-stage wave-defense campaign model, defenders (vanguard / archer / mage), enemy archetypes, gold recruitment, army upgrades, gem health, thunder ability, progression save.
- Mouse and menu-command keyboard controls (1–3 recruit, E thunder, Space pause); GameController integration is not yet implemented. AVAudioEngine playback is not implemented; headless checks remain silent.
- Local runtime toggles: infinite gold, infinite gem, cooldown bypass, rage and direct wave selection; no cloud, accounts, IAP or network dependency. The present build does not yet include synthesized BGM or AVAudioEngine sound effects.

## Controls

Recruit via on-screen buttons; defenders attack automatically. Thunder button casts area damage. Pause via button. Command menu exposes controls and cheats.

## CLI Reference

`hammer-of-thor launch | snapshot --scene <menu|battle|shop|boss|result> --out <path> --scale 2 | verify-levels | simulate | audio-check | bench | render-icon --out <path> --size 1024`

## Reconstruction boundary (important)

This release is a playable native reconstruction, **not a verified 1:1 port** of the original binary. Public archives confirm the original's advertised 6 scenes, 50 stages, 40+ soldiers and 20+ abilities, but do not expose the full level data, roster or progression tables. This build currently implements three defender classes, six generic enemy archetypes, a wave progression model, one thunder area skill and a global soldier upgrade. It does not yet recreate the complete 40+ unit / 20+ skill catalogue, original six authored scenes, full equipment/shop economy, named boss roster, GameController support, or AVAudioEngine soundtrack and effects. The supplied screenshots are original local renders of this implementation, not original-app screenshots. The 120 Hz benchmark measures game-logic tick cost, not end-to-end GPU frame presentation.
