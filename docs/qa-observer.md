# AVM1 observer instrumentation

scripts/qa/avm1_observer.py creates a diagnostic copy of an FWS/CWS movie. It never edits the source SWF and does not create an invincibility variant. Use the derived movie only for temporary QA; never ship it.

## Invocation

From the repository root:

    python3 scripts/qa/avm1_observer.py \
      --source OriginalPlayer/games/mario-combat/original.swf \
      --out Discussion/snapshots/mario-combat-observed.swf \
      --fields '{"hp":"_root.hero.life","x":"_root.hero._x","y":"_root.hero._y","pose":"_root.hero._currentframe","score":"_root.hud.score"}' \
      --label QA_STATE

The --fields argument is a non-empty JSON object mapping trace keys to dotted AVM1 variable paths. It may also be @path/to/fields.json. Keys and path segments must be ASCII AVM1 identifiers. Up to 64 paths are accepted. Paths beginning with _root, _global, or _level0 are resolved from that object; other paths are resolved beneath _root. rootFrame is a reserved trace key.

## Persistent observer clip

Root ShowFrame actions alone are insufficient for games that stop their root timeline during battles. The observer therefore adds a separate, empty DefineSprite and places it as a uniquely named instance at an unused high root depth. The first root frame receives a PlaceObject2 with a ClipEventEnterFrame action; each later root frame receives a move-only PlaceObject2 at the same depth. The clip has no graphics and does not replace authored onEnterFrame functions.

Each Flash EnterFrame event emits a key/value line, including the current root frame:

    QA_OBSERVER_V2 label=QA_STATE source_sha256=<original-sha256> rootFrame=486 hp=10 x=144 y=220 pose=3 score=500

One line is emitted per Flash tick; repeated records with the same rootFrame demonstrate continued sampling while the root timeline is stopped. The action stream is strictly read/trace-only: no observer counter, gameplay variable, or authored state is assigned.

## Flash-version compatibility

CLIPACTIONS event flag fields are 16-bit for SWF version 5 and 32-bit for version 6 and later. The generator emits the appropriate width and uses the EnterFrame flag (0x0040). The generic PlaceObject2/PlaceObject3 event walker uses the same version-aware decoder.

The public parser helpers are:
- iter_place_object_events(root_tags, version): walks root and nested DefineSprite timelines, yielding PlaceObject2/3 placement metadata and each clip-action record with exact offsets.
- parse_place_object(tag_code, payload, version): parses optional placement fields and clip-action record offsets.
- iter_function_bodies(action_stream, version): walks ActionDefineFunction/ActionDefineFunction2 records and returns function-body offsets and CodeSize locations.
- replace_function_body(action_stream, action_index, new_body, version): replaces one nested function body and repairs its UI16 CodeSize and enclosing AVM1 action-record length.
- replace_clip_action_function_body(payload, tag_code, version, record_index, function_action_index, new_body): applies the nested function resize to one PlaceObject2/3 clip-action record and repairs its ActionRecordSize.
- replace_clip_action_actions(payload, tag_code, version, record_index, new_actions): replaces one event action body and repairs ActionRecordSize while preserving adjacent records. Rebuild the enclosing SWF tag with encode_tag(tag_code, updated_payload).

PlaceObject3 parsing accounts for class names, matrices, color transforms, filters, blend/cache/visible/opaque fields before CLIPACTIONS. The action walker validates AVM1 record lengths and ActionEnd boundaries. tag_offset is relative to the containing tag stream; clip-action offsets are relative to the PlaceObject2/3 payload. This API is useful to game owners who need to resize an existing event body; M5's default observer path does not modify authored event bodies.

## SHA-256 and static inventory

The generation report printed to stdout is JSON. It binds the derived output SHA-256 to the original source SHA-256, label, field paths, SWF version, observer character ID, depth, instance name, event-flag width, and number of instrumented root frames. It also reports nested tags, DefineSprite timelines, DoAction/DoInitAction blocks, AVM1 action records, and existing PlaceObject2/3 clip-action anchors. The six original-game generation reports and source/output hashes are retained in Discussion/snapshots/M5-observer-manifest.json.

## Current field maps from team decompilation

These are initial field maps, not assumptions applied automatically. Supply the desired subset through --fields for each edition.

- Mario Combat: hp=_root.hero.life, x/y=_root.hero._x/_y, pose=_root.hero._currentframe, activated=_root.hero.activated, onGround=_root.hero.onGround, score=_root.hud.score, boss hp=_root.bowser.life.
- Mario Combat Deluxe: hp=_root.mario.life, x/y=_root.mario._x/_y, pose=_root.mario._currentframe, onGround=_root.mario.onGround, hurt=_root.mario.hurt, score=_root.score, boss hp=_root.bowser.life, Toad hp=_root.toad.life.
- Super Smash Flash: use the source-grounded Discussion/.seats/M6/fields-ssf.json map. It traces root mode/start/pause and P1/P2 control selectors; _root.stage.ground.health and _root.stage.player2.health; root p1health/p2health; VS lives in stage.ground.lives/stage.player2.lives versus campaign stock _root.p1lives; dead/deaths/damage/hit counts/fading/hurt/jumps; player artwork positions and nested pose frames. All 73 arenas retain _root.stage. P2 paths may be undefined in solo target arenas.
- Mario Remix Boss: use the source-grounded Discussion/.seats/M6/fields-remix.json map. HP is the string _global.characterStatus (smallMario is one-hit state; large/fire/ice are power states; deathMario is death), not a numeric health field. The map also traces _global.marioLives/characterSelect, _root.character position/speed/jump/fall/spriteStatus/hitTimer, _root.invincible, enemy HP/position/state, bosses defeated, coins, and start coordinates. _root.character is a dynamic clone of parentMario or parentLuigi.
- Super Mario Rampage (SWF v5): _root.mario._currentframe, _root.mario._x, _root.killed, _root.points, _root.coins; root summary action is frame 3 and frame 4 is the following summary frame.
- Gangster Bros: _root.health, _root.lives, _root.player._x/_y, _root.isDead, _root.currentLevel, _root.kills, _root.ammo, _root.godMode, _root.infiniteLives; root action anchor is frame 516.

For games with damage-attempt/actual-damage sites, the game owners should supply or maintain those game-specific hooks. M6's temporary SSF/Remix contact-observer copies already carry source-grounded collision predicates; M5 generated a second state-observer layer over the four original/invincible contact copies. The exact parent/child SHA-256 chain is in Discussion/snapshots/M5-observer-manifest.json. The generic observer samples state each EnterFrame and can include hit counters as fields; it does not guess anonymous enemy instance names or inject code into gameplay damage functions.

## Safety and limitations

- Only FWS and zlib-compressed CWS are accepted. ZWS/LZMA is rejected explicitly.
- The source is resolved read-only. Output is atomically published after complete generation; source path and hard-link aliases are rejected.
- No authored AVM1 function, root frame action, gameplay variable, register, observer variable, or gameplay state is modified. The injected sprite is empty and has no frame-action code.
- The observer instance name, CharacterID, and root depth are scanned against the source movie and selected from unused values. The depth chooser prefers the highest free slot below the existing root-depth high-water mark, avoiding an increase to getNextHighestDepth where possible; it falls back to a high free slot only when no lower slot is available.
- Root ShowFrame tags receive only the placement persistence tags; sustained sampling comes from the child clip's EnterFrame event, so a stopped root timeline can still be observed.
- Runtime behavior and event scheduling must be confirmed by the Manager in muted headless Ruffle. This member does not launch Ruffle or perform runtime verification.
