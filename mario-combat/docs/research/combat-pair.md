# Mario Combat / Mario Combat Deluxe provenance and bytecode notes

Research and static analysis completed 2026-12-06 (Asia/Shanghai). Runtime verification is the Manager's responsibility; this document makes no claim that static analysis proves complete playability.

## Identification

**Mario Combat** was uploaded by **D-SuN (Daniel Sun)** to Newgrounds on **26 November 2008**. The author's release page describes the game as a short playable offshoot of his Power Star work. This corrects the task's tentative Saybox attribution. Newgrounds records a Daily Feature on 27 November and a frontpage appearance on 28 November 2008.

Primary release: https://www.newgrounds.com/portal/view/471144

Publisher page: https://armorgames.com/play/2779/mario-combat

Publisher SWF: https://cache.armorgames.com/files/games/mario-combat-2779.swf?v=1373587521

**Mario Combat Deluxe** is a separate D-SuN game, listed in the Newgrounds June 2009 frontpage archive. Its original entry is https://www.newgrounds.com/portal/view/499212 (currently not available through all readers). It replaces the first game's pixel presentation with drawn artwork and adds A/S/D controls, double jump, fireballs, directional smash attacks and an upward special attack.

Primary archive: https://www.newgrounds.com/fpa/games/6/2009

Retrieved SWF: https://ser.in.ua/files/mario-combat-deluxe.swf

Independent byte-identical copy: https://dovga.com/uploads/game/443.swf

Mirror page: https://dovga.com/game/443/mario-combat-deluxe

These two games are the strongest match to a memory of two well-known Mario combat games. That is an inference from their titles, author continuity and contrasting combat styles; it is not a claim to know the user's exact memory.

## Pinned media

| Game | Bytes | Format | Stage | Rate | SHA-256 |
|---|---:|---|---|---:|---|
| Mario Combat original | 3,934,211 | CWS 10 / AVM1 | 700×400 | 50 fps | c84f6d2ded7e4481253dbf199c0de5428055e4554be6362fc9774c0294a04647 |
| Mario Combat invincible | 3,933,921 | CWS 10 / AVM1 | 700×400 | 50 fps | 8313ab267f9636f5942facd284a30a010ec81f361868f7f490b8fdab43da4ee2 |
| Mario Combat Deluxe original | 4,884,921 | CWS 10 / AVM1 | 800×450 | 60 fps | 4c8b036e033bf74c1023d43a77a099b18903b3672371be948155899c99b75e41 |
| Mario Combat Deluxe invincible | 4,884,278 | CWS 10 / AVM1 | 800×450 | 60 fps | 9ef41137c8d1811c200699a02dfa406685b512313484d0699f7b3435f860b8e5 |

The original files are unmodified download bytes. Recompression explains derived file sizes; changes are applied to decompressed AVM1 action records and all other game data remains intact.

## Patches

Reproduce both derived movies:

```sh
python3 scripts/swf/mario-combat-patches.py
```

The patcher first requires the original SHA-256. It checks each exact sprite or clip action and opcode. The player's life is initially 10 in both games.

### Mario Combat

Player path: `_root.hero.life`.

Four player damage sites:

- DefineSprite 163 (Koopa) frame 1: action offsets 5261 and 5524, each authored to subtract 0.5.
- Root frame 496, character 555 (Bowser projectile) enterFrame: offset 1219, authored damage 0.25.
- Root frame 496, character 558 (Bowser ground fire) enterFrame: offset 481, authored damage alpha / 90.

At each site only the one-byte **Subtract** opcode becomes **Pop**. The attempted damage operand is removed while the existing HP remains on the stack for the original SetMember. Hit animations, knockback, score, enemy life and all level scripts remain unchanged. The first game's authored pit handling already teleports to the current spawn without reducing health.

### Mario Combat Deluxe

Player path: `_root.mario.life`.

Five player damage sites:

- DefineSprite 850, 875 and 912 (three enemy classes): offsets 6831, 6787 and 6787, each authored damage 0.5.
- Root frame 288, character 958 (projectile): offset 1305, authored damage 0.25.
- Root frame 288, character 961 (ground fire): offset 519, authored damage alpha / 90.

The same single-byte Subtract→Pop patch protects these paths. Enemy HP subtraction remains original.

The Deluxe pit scripts originally assign life=0. Six authored spawn-marker load events now additionally save the player's spawn coordinates. Four lethal-pit enterFrame handlers (character 832 at root frames 278, 284, 286 and 288) preserve the authored hitTest but restore the player to that stage's saved spawn with zero velocity. They do not alter health, enemy state, score or root scene. This prevents the common broken “infinite HP while falling forever” result.

## Diagnostics for Manager execution

Generate a temporary observed copy:

```sh
python3 scripts/swf/mario-combat-patches.py --game mario-combat --mode original --observe --out /path/to/observed.swf
python3 scripts/swf/mario-combat-patches.py --game mario-combat-deluxe --mode invincible --observe --out /path/to/observed.swf
```

Never ship the observed copies. Original mode changes no gameplay values. Diagnostic additions only read state and write traces.

- `MARIO_SCENE_V1`: root scene entry.
- `MARIO_OBS_V1`: each player update; HP, position, pose, ground state and boss HP.
- `MARIO_ATTEMPT_V1`: immediately before an actual player damage operation; includes attempted damage.
- `MARIO_DAMAGE_V1`: immediately after the original SetMember; includes real resulting HP.
- `MARIO_PIT_V1`: observed Deluxe invincible hazard recovery.

Trace insertion relocates all affected relative branches and nested function lengths. Static redecompilation shows the original mode still subtracts 0.5 at Koopa contact and that pit recovery restores saved coordinates. This establishes bytecode structure only; muted Ruffle execution must prove real contact and HP behavior.

## Authored scene map

| Game | Menu | First encounter | Later combat | Boss | Completion |
|---|---:|---:|---|---:|---:|
| Mario Combat | 483 | 486 | 488, 490, 492 | 496 | 498 |
| Mario Combat Deluxe | 36 | 278 | 280, 282, 284, 286 | 288 | 290 |

Combat's first seven Koopas are unnamed instances at authored depths 159–171 (step 2). Deluxe's first four enemies are unnamed instances at depths 40, 42, 44 and 46. Do not fabricate stable root variable names for them. Their local fields include life, position and animation state; both bosses have the stable path `_root.bowser.life`.

## Offline scope

Artwork, levels, sounds and game logic reside in each SWF. Both files retain their original online advertisement and leaderboard code for archival integrity. Those services are optional and the native host blocks external network navigation. Offline gameplay does not require those services.

## Supplemental static audit: menu, offline dependencies and spawn lifecycle

Exact stage-space click targets derived from the original display-list matrices and shape bounds:

| Game | Sponsor Play center | Main-menu Play center | Main-menu hit bounds |
|---|---|---|---|
| Combat | (350,358) | (130,162) | x19.4–248.4, y154.0–170.0 |
| Deluxe | (163,351) | (180,282) | x0.9–346.2, y267.3–300.6 |

Combat has no authored intro skip in its key handlers, mouse handlers or button scripts. Clicking the preloader starts the roughly 481-frame root animation before menu frame483. Deluxe reaches root menu36 after approximately34 frames; its menu child138 animates for188 frames and installs the actual Play handler at its frame165. Clicking it starts the roughly241-frame sequence before gameplay278. These are authored frame counts, not measured wall-clock timings.

All six Deluxe stages have a character852 spawn marker at root frames278,280,282,284,286,288. The mario actor is created one frame earlier at277 and remains at depth24 throughout gameplay; its next authored removal is frame290. Therefore each saved spawn reads an existing actor after the authored coordinate assignment. Camera character807 transforms its parent root rather than mutating local actor or terrain coordinates, so stored spawn coordinates remain in the same world space after scrolling.

The four death-zone handlers target only Mario. Their replacement never calls root play, nextFrame, prevFrame, or changes Boss state. Bowser's untouched character946 script still reduces its own life under all attacks, marks dead at life≤0, and triggers hud.fader nextLvl when the defeated Boss falls below y855. The player-only pit teleport does not affect this transition.

A full textual scan of every exported action found all external loads confined to NewgroundsAPI gateway requests, optional Newgrounds ad XML/SWF containers, creator-site links and Armorbot leaderboard submissions/pages. No level, Boss sprite, attack asset, terrain or sound is fetched externally. The preloader checks root getBytesLoaded/getBytesTotal and does not wait for the online ad gateway. This is a static dependency finding, with final offline execution still required from Manager.
