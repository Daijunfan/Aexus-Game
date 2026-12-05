# Hobo Brawl for macOS

Play *Hobo*, the 2008 single-player Flash street brawler by SeethingSwarm, in a macOS window. Armor Games published the original on October 27, 2008. The app loads the game locally and requires no game account. [Armor Games](https://armorgames.com/play/2529/hobo) · [Author’s credits and controls on Newgrounds](https://www.newgrounds.com/portal/view/467050)

## Playing

Click inside the game window to give it focus. In a fight, press **P** or the controller’s **Menu** button to see the combinations you have unlocked. The macOS host uses Apple’s GameController framework to translate an extended gamepad’s buttons into the original keyboard inputs. The table uses Xbox-style button labels.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | Arrow keys | D-pad or left stick |
| Run | Double-tap Left or Right | Tap the D-pad left or right twice |
| Punch | A | X |
| Pick up a bottle or trash can, then throw it | A to pick up, A again to throw | X to pick up, X again to throw |
| Kick | S | Y or B |
| Perform an unlocked combo | Follow the A/S sequence on the pause screen | Use X for A and Y or B for S |
| Pause or resume and view combos | P | Menu |
| Change graphics quality | Q | — |
| Cycle menu focus forward or backward | Tab or Shift + Tab | Right or left shoulder |
| Activate the focused menu control | Enter | A |

## Game and player

The Swift macOS app hosts a WebKit `WKWebView`. Its `OriginalPlayer/` directory contains the game file (`original.swf`) and the bundled Ruffle JavaScript and WebAssembly player (`player/`). Ruffle plays the original game's menus, cutscenes, art, sound and combat on its **600 × 450 stage at a nominal 25 frames per second**. The application bundle carries these resources under `Contents/Resources/OriginalPlayer/`. The project targets macOS 14 or later.

Ruffle mixes the music and effects from the SWF in Web Audio. The host passes the final stereo PCM mix to `AVAudioEngine` for playback. If the native output cannot accept it, the bridge can play subsequent audio through Web Audio.

The sponsor SWF has SHA-256 `bac2ce02a078dad91d91144a576bacdfb4e872fd2d6ef2b053eb472df84cba35`. The original movie includes the creators’ art and music credits. The Ruffle license files ship alongside the player. [Original game file](https://cache.armorgames.com/files/games/hobo-2529.swf?v=1373587520) · [Ruffle](https://ruffle.rs/)

## Command-line tools

| Command | What it uses |
| --- | --- |
| `hobo-brawl snapshot --scene title --out /tmp/hobo-title.png` | A captured original game frame |
| `hobo-brawl verify-game --json` | The separate Swift regression model |
| `hobo-brawl simulate --section all --difficulty normal --json` | The model's simulated campaign |
| `hobo-brawl bench --frames 1200 --render-frames 120 --json` | The Swift simulation and rendering benchmark |

The Swift model advances at 120 simulation steps per second. Its regression results describe that implementation. The playable game follows the timing and ActionScript in the SWF.

## Verifying a playthrough of the original

The developer harness in [scripts/verify_original](scripts/verify_original/) drives the Ruffle player with keyboard and mouse input in muted headless Chrome. It adds read-only observations to a temporary copy of the movie so it can follow the campaign. The packaged game uses the original SWF.

From `scripts/verify_original/`, install the dependencies listed in `package.json`, then use `node verify.cjs`. The harness uses a temporary evidence directory by default. Pass `--out` with a new or empty directory to keep the input log (`events.jsonl`), result (`result.json`) and screenshots together. A successful run must observe all four street sections in sequence, the final wave (20.4), and a frame of the ending. The result file records whether that particular run reached the ending.
