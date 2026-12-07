# Original 2009 Nitrome SWF & Live AVM2 Bridge (`scripts/swf`)

This directory documents and reproduces the deterministic unpack + offline sitelock patch + live `DEBridge` injection used to build `OriginalPlayer/original.swf` from Nitrome's official 2009 Flash release of **Double Edged** (`NTR-058`).

## Verified Binary Hashes

| Artifact | Size (Bytes) | SHA-256 |
| --- | ---: | --- |
| Nitrome CDN Wrapper (`doubleedged.swf`) | `3,579,197` | `5a071ad83c4eb4a686123a5e3db308c587718d49e7483e6ae766da40a7750341` |
| Unpacked Inner 2009 SWF (`Main_Archive0`) | `3,564,356` | `60d59c82311f24b95a3a6e722d144605b7b66816f9ce1e58259ebe3442d7da84` |
| Patched Controllable SWF (`OriginalPlayer/original.swf`) | `3,563,947` | `2e4eed486ab2eee3c34f11adea0a85f12193305d734d2d0bd4231625caecced9` |

## What `patch_double_edged.py` Does

1. **Wrapper Unpacking**: Extracts `DefineBinaryData` (`Main_Archive0`) from Nitrome's wrapper SWF via `(byte - index) & 0xFF` + `zlib.decompress`, yielding the full self-contained 140-frame SWF v10 (`550×400`, `30 FPS`, `1,484` lossless sprite bitmaps, `891` `DefineSprite` timelines, `59` embedded MP3 sounds including Lee Nicklen's music tracks, and all 12 embedded XML stage definitions).
2. **100% Offline Neutralization (Zero External Network Traffic)**:
   - `Lock.urlLock (3553)` -> `returnvoid` and `NitromeGame.isAtURL (141)` -> `pushtrue; returnvalue`
   - `MochiBot.track (1641)`, `NitromeTracking.track (1635)`, `NitromeTracking.trackObject (1636)` -> no-op
   - `Ticker` login/avatar PHP endpoints (`3531, 3534, 3536, 3538`) and `HighScoreBoard.loadHighScores (3643)` / `ScoreSubmitPanel.submitScore (3656)` -> no-op
   - `OtherGamesHolder.init (2898)`, `NitromeGamesIcon.init (3464)`, `NitromeGamesIcon.onEnterFrame (3465)` -> hidden & no-op (eliminates dead S3 `OtherGamesComponent.swf` fetch)
   - `BrassController.onAdded (3693)`, `SocketServerStream.connect (1407)`, `BMControls.makeBitmapFrom (376)`, `BMDPad.draw (835)` -> neutralized (eliminates dead Touchy socket & WebGL `BitmapData.draw` error)
3. **Zero-Restart Live `DEBridge` (`DoABC #2` + Surgical Method Guards)**:
   - Default gameplay is 100% vanilla (`NitromeGame.bonus = [false, false, false, false, ...]`).
   - Exposes `ExternalInterface.addCallback("deBridge", ...)` for instant zero-reload switching of:
     - `infHealth` (dual-player infinite HP & instant HUD sync, statue auto-breakout, while preserving 2P post-Behemoth Maiden Duel)
     - `infWeapon` (prevents `CharacterFinal.dropWeapon`, freezes ground weapon despawn blink, keeps Special Attack bar at 100%, and restores weapon after Hecate chicken polymorph)
     - `oneHitKill` (Boss-cutscene-safe 1-hit kill for regular enemies, 1-heel collapse for Talos, 1-chin + 1-eye cutscene kill for Behemoth, with full weak-`Dictionary` HP restoration if toggled OFF mid-fight)
     - `unlockAllLevels`, `gotoLevelSelect`, `jumpToLevel(1..12, 1|2)`, `togglePause`, `skipToTitle`, and `warpToBoss`.

## Rebuilding & Verifying

```bash
python3 scripts/swf/patch_double_edged.py --in <nitrome_doubleedged.swf> --out OriginalPlayer/original.swf
node scripts/verify_original/verify_headless.mjs
```
