# Release acceptance — Mario Combat 1.0.0

Manager sign-off, 6 December 2026 (Asia/Shanghai). The team stopped before the three final review rounds. All player execution remained offscreen and muted. The evidence covers the six selected games and their two shipped modes; [the gameplay report](../README.md) distinguishes shipping captures from diagnostic health traces and states the limits of coverage.

| Review | What was checked | Result |
|---|---|---|
| 1. Distribution and gameplay evidence | Hashes and capture bindings for all 12 shipping SWFs, six original/protected combat comparisons, archive paths and artwork, deterministic regeneration of each protected SWF, reconstruction of the separate observation copies. | 25 distribution checks passed; six regenerated protected files were byte-identical; all twelve diagnostic bindings reproduced. |
| 2. Native release integration | Swift release tests, all 12 native WebKit routes, CLI hashes for both modes, native offline audio, and eight input, focus and mute scenarios. | Seven Swift tests passed; 12/12 routes and hashes passed; all eight input scenarios passed. GameController inputs were simulated, not physical hardware measurements. |
| 3. Signed, standalone distribution | Executed the staged app and CLI from / with source overrides removed. Checked code signature and plist, all 12 info and hash lookups, native playback, offline audio, 2480×1720 AppKit lobby and 1024×1024 icon. Reviewed each game's battle imagery. | All passed. The first Mario Combat protected capture caught the preloader: it was replaced with a visually confirmed 1400×800 Koopa battle from the shipping SWF. The corrected capture and its input record were bound to the same run and distribution checks passed again. |

## Installed copy

- Bundle: `/Applications/Mario Combat.app`, identifier `com.oldgames.mario-combat`, version 1.0.0; size reported by `du -sh`: 87M. Package modification time: **2026-12-06 10:44:37 +08:00**.
- `~/.local/bin/mario-combat` points to the executable inside the installed bundle. The installed copy passed strict deep signature verification, both native self-tests, all twelve CLI hash checks, and a byte-for-byte digest comparison of all 44 player resource files with the source distribution.
- Exactly one top-level Applications bundle has this identifier. The real Old Games CLI reports `mario-combat INSTALLED`. The test never opened the game in front of the user.
- Records: [distribution](round-1-distribution.json), [input](round-2-input.json), [staged package](round-3-staged.json), [installed copy](installed.json), [installed hashes](installed-hashes.json), [installed native output](installed-self-test-all.log).
