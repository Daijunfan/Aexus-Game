# Mario Combat verification

Six games have two catalog routes each. The native integration run on 6 December 2026 loaded all twelve routes through the actual Swift/WebKit host. The log records twelve successful SHA-256 checks, twelve matching movie dimensions and frame rates, twelve painted canvases with volume zero, and a successful offline stereo mix. Its final line reads `SELF_TEST_ALL_OK routes=12 nativeAudio=offline`. This was the integration build. The Manager records installed-release checks and final sign-off separately.

## Final gameplay evidence — 6 December 2026

All twelve **shipping** SWFs ran from the bundled player through their original menus, with keyboard/mouse inputs, network requests blocked, muted audio and a 2× gameplay capture. Compare each `*-canonical.json` with its catalog digest. The six original gameplay PNGs are in `OriginalPlayer/frames`, corresponding protected PNGs in `screenshots`. Per-contact health measurements below come from separate, source-bound observation copies, not from the first painted canvas.

| Game | Original | Invincible / continued play |
|---|---|---|
| Mario Combat | Two Koopa hits reduced HP 10→9.5→9. | Four actual damage assignments retained 10 HP; movement, jumping and knockback remained active. |
| Mario Combat Deluxe | Four hit attempts; final HP 8.5 after an intervening reset. | Four hits retained 10 HP. One pit triggered same-stage recovery. |
| Super Smash Flash | Fifteen actual P2 hits brought human P1 from 0% to 45%. | 33 recorded combat contacts; both humans finished at 0%, three stocks each. P1 also recovered from an arena exit. Separate human-vs-CPU match: CPU Link took 8% damage. |
| Mario Remix: Boss Edition | Crocomire contact changed smallMario to deathMario and ended the battle. | 536 contact callbacks kept smallMario alive. Separate keyboard-only run stomped Crocomire 13 times (13→0 HP), recorded the clear and returned to scene 206 with one boss defeated and 35 coins. |
| Super Mario Rampage! | One bomb collision ended the run. | 190 actual collision callbacks retained live play; firing continued to six kills, 220 points and 13 coins. |
| Gangster Bros. 1.1 | Pit cost a life (5→4). Four enemy hits reduced HP 10→6. In the authored final boss arena, a fireball reduced HP 6→4. | Three pit triggers: restored stable safe ground, then resumed traversal. Five enemy damage attempts retained 10 HP/five lives; player could fire. The same final-arena fireball kept HP at 10 with five lives while firing continued. |

Repeated callbacks can arise from continued overlap with one enemy; they are not counts of unique enemies. These are selected live combat, stage, recovery and Boss scenarios. They do not claim exhaustive completion of every character, campaign, platform layout or boss. Controller checks inject the same samples delivered by GameController, alongside actual Chrome keyboard events; physical hardware performance was not measured.

## Reading a report

- `edition`, `mode`, `binding.edition`, `binding.mode` and `binding.source` identify the route chosen by the host. `binding.metadata` records Ruffle's parsed SWF dimensions, version and frame rate.
- `canonicalSha256` hashes the distribution SWF at that route. Compare it against `originalSHA256` or `invincibleSHA256` in `OriginalPlayer/catalog.json`. Each game directory also holds its provenance and patch description. The patch generators in `scripts/swf/` pin the original binary before applying the edition-specific edits.
- When `observer` is false, the served SWF is the distribution binary. Verify that `sha256`, `sourceBinding.sha256` and `canonicalSha256` agree. `sourceBinding.bytes` records the byte count of the response.
- When `observer` is true, `sha256` and `sourceBinding.sha256` identify a separate diagnostic movie. It inherits the selected original or invincible game logic and adds read-only state observations or contact traces. The source file, mode, patch generator and digest chain matter. A human-readable trace label alone cannot establish which bytes ran. Absolute paths under the temporary Discussion directory document the run location. Use the generators to reconstruct the diagnostic files after cleanup.
- `inputs` records keyboard changes and stage-space clicks. `trace` contains ActionScript observations. `last` contains only the final sampled state. The driver advances in batches, so multiple trace lines can share a tick. Compare events in recorded order. Inspect both the attempted damage and its result whenever the game has a numeric life field. Contact prefixes differ by game: MARIO_ATTEMPT_V1/MARIO_DAMAGE_V1, SSF_CONTACT, REMIX_CONTACT, QA_HIT and QA_PIT. In Smash, inspect the recipient's control field and stocks as well as damage percentage.
- The driver binds its server to 127.0.0.1, runs Chrome headless with `--mute-audio`, injects silent mode before page scripts and sets the Ruffle volume to zero. Requests outside that run's loopback origin, data URLs and blob URLs are aborted. `external` records blocked attempts. Some original SWFs still attempt optional Newgrounds ads or MochiBot calls. Consequently a matching blocked URL and `ERR_FAILED` can appear in a successful offline battle. Inspect each error in context.
- Chrome captures the game's authored viewport with `deviceScaleFactor: 2`. The snapshot operation returns image dimensions, color diversity and the SHA-256 of the PNG. A nonblank image can still depict a menu. Inspect the frame alongside scene, input and contact observations. The native `--render-lobby` entry uses the interactive AppKit lobby and renders 2480×1720 pixels at scale 2.

## Reproduce a capture

Run from the repository root on macOS. The QA driver uses Node.js, Python 3, Google Chrome at its standard Applications path, `puppeteer-core` and `pngjs`. These are development tools. The installed game has its own bundled Ruffle runtime.

The following setup places QA dependencies and new evidence in a separate temporary directory. Installing development dependencies can use the network. Playback and capture use only local game files.

```sh
qa_work="$(mktemp -d -t mario-combat-qa)"
mkdir -p "$qa_work/tools"
cp scripts/qa/package.json "$qa_work/tools/package.json"
npm install --prefix "$qa_work/tools" --ignore-scripts --no-audit --no-fund
export MARIO_QA_MODULES="$qa_work/tools/node_modules"
node scripts/qa/session.cjs "$PWD/OriginalPlayer" 19384 >"$qa_work/server.log" 2>&1 &
```

Wait until the server log contains `"ready":true`. Use one port per active session. Send commands to the same port in sequence. This captures the canonical original Mario Combat frame and saves its run report under new paths.

```sh
python3 scripts/qa/control.py --port 19384 '{"op":"load","edition":"mario-combat","mode":"original"}'
python3 scripts/qa/control.py --port 19384 '[{"op":"realtime","frames":150},{"op":"click","x":350,"y":358},{"op":"realtime","frames":550},{"op":"click","x":130,"y":162},{"op":"realtime","frames":60},{"op":"keys","keys":["ArrowRight"]},{"op":"realtime","frames":90},{"op":"keys","keys":[]}]'
python3 - "$qa_work" <<'PY'
import json, pathlib, sys
work = pathlib.Path(sys.argv[1])
commands = [
    {"op": "snapshot", "path": str(work / "combat-original.png")},
    {"op": "save", "path": str(work / "combat-original-canonical.json")},
]
(work / "save-canonical.json").write_text(json.dumps(commands))
PY
python3 scripts/qa/control.py --port 19384 "$qa_work/save-canonical.json"
```

For an observed Deluxe run, generate a diagnostic copy from the pinned original and select it explicitly using the `movie` field. The following action sequence reproduces the saved invincible first-stage scenario. The second click occurs after the native Flash title-menu animation. Run the same sequence with `mode=original` and a freshly generated original observer to obtain the baseline.

```sh
mode=invincible
python3 scripts/swf/mario-combat-patches.py --game mario-combat-deluxe --mode "$mode" --observe --out "$qa_work/deluxe-$mode.swf"
python3 - "$qa_work" "$mode" <<'PY'
import json, pathlib, sys
work = pathlib.Path(sys.argv[1])
mode = sys.argv[2]
commands = [
    {"op": "load", "edition": "mario-combat-deluxe", "mode": mode,
     "movie": str(work / f"deluxe-{mode}.swf")},
    {"op": "realtime", "frames": 45}, {"op": "click", "x": 163, "y": 351},
    {"op": "realtime", "frames": 300}, {"op": "click", "x": 180, "y": 282},
    {"op": "realtime", "frames": 300}, {"op": "keys", "keys": ["ArrowRight"]},
    {"op": "realtime", "frames": 80}, {"op": "keys", "keys": []},
    {"op": "realtime", "frames": 250},
    {"op": "snapshot", "path": str(work / f"deluxe-{mode}.png")},
    {"op": "save", "path": str(work / f"deluxe-{mode}-observed.json")},
]
(work / f"deluxe-{mode}-plan.json").write_text(json.dumps(commands))
PY
python3 scripts/qa/control.py --port 19384 "$qa_work/deluxe-$mode-plan.json"
python3 scripts/qa/control.py --port 19384 '{"op":"quit"}'
```

For Rampage and Gangster Bros, their per-game scripts accept `--observe original|invincible --out <temporary.swf>`. For Super Smash Flash and Mario Remix: Boss Edition, use their per-game `--observe-contact --source <selected-mode.swf> --out <temporary.swf>` options. The generic state observer in `scripts/qa/avm1_observer.py` accepts a field map and an explicit output path. Run report generation against a fresh output name so an unsuccessful navigation attempt cannot overwrite accepted evidence. Keep each approved report and image together with the source digest used for that run.
