# Armed Mario classics — provenance and static patch handoff

Research date: 2026-12-06. Track C / M8. Runtime verification is exclusively the Manager's responsibility.

## Super Mario Rampage! (2003)

The selected game is BurstFilms / BurstStudio's shotgun auto-scroll game, credited to Dan Fleming. It is distinct from [Newgrounds 308121](https://www.newgrounds.com/portal/view/308121), which is Casualty's 2006 animated movie. [Albino Blacksheep's historical host page](https://www.albinoblacksheep.com/games/supermariorampage) preserves the Burstfilms attribution. [Wikigrounds](https://newgrounds.wiki.gg/wiki/Super_Mario_Rampage%21) records the 2003-03-01 date; [Web Design Museum's Mario collection](https://www.webdesignmuseum.org/flash-game-exhibitions/mario-flash-games) likewise dates the game to 2003. The old Newgrounds portal ID 86294 is corroborated by a contemporaneous [2005 discussion](https://www.horror.com/forum/archive/index.php/t-12994.html). No current-ranking or universal-popularity claim is made.

The intact SWF was acquired from [this archival mirror](https://ser.in.ua/files/super-mario-rampage-flash-game.swf). Original file: 457,944 bytes, FWS Flash 5, 500×300, 12 fps. SHA-256:

`4342bcbdebac45b81d120194dde314bfb242a7949e23ebe60aa319552fd63df3`

Original scripts have no external movie/sound/data dependency. Native game content, artwork, audio and menus remain bundled in the original movie.

The reproducible derivation is `scripts/swf/super-mario-rampage.py`. Only 14 bytes change: seven player-contact branches in sprite 139 replace AVM1 Not + If with Pop + Jump, using the same relative jump destination. This consumes the real collision Boolean and skips the player's lethal animation. It leaves enemy bullet-hit reactions, enemy deaths, movement, scrolling, points, kills, coins, sound and menus intact. Patch details and exact original file offsets are in the game's `patch.json`.

Variant SHA-256:

`89f1470d740a919818f416aa2e24e54bdf279d237974f330cfee492ad9b90d64`

Entry path: loading play button → root frame 2 title/instructions → click → black overlay transition → root frame 3 battle. Controls: Left/Right move; Up/Down aim gun; Space shoots. Root frame 4 is summary, Mario frame 1 is alive; later Mario frames are the death animation. Useful observer fields: root frame, mario frame/x/y, killed, points, coins. For direct collision evidence, duplicate and trace the Boolean immediately before each patch gate. Do not add observer actions to shipped movies.

## Gangster Bros. 1.1 (2009)

[The creator's Newgrounds release page](https://www.newgrounds.com/portal/view/487380) credits Dagio (programming) and ArcticRaccoon (art), and dates the release to 2009-03-16. This is the improved 1.1 release, preserving the original campaign and level editor. The page documents simultaneous jump/shoot, larger aim radius, improved hit detection and corrected wall obstruction for enemies.

The original SWF is [the Newgrounds CDN publisher file](https://uploads.ungrounded.net/487000/487380_Gangster_Bros_1.1.swf). File: 1,519,346 bytes, CWS Flash 6, 720×480, 60 fps. SHA-256:

`d687709c95987afbb2d20a7eb2eae786b71cb9a6ef30dc8d27d964a5e616b454`

Static inspection finds no loadMovie/loadSound/loadVariables/XML/LoadVars external dependency. Sounds use embedded attachSound symbols.

The reproducible derivation is `scripts/swf/gangster-bros.py`. It structurally walks root/sprite SWF tags and PlaceObject2 clip actions. It changes only the integer operands of the exact `_root.health -= amount` expression: 233 sites subtracting 1, 38 subtracting 2, 10 subtracting 3. All 281 become zero. Nine campaign player-death handlers plus the playable editor handler are replaced with a short authored AVM1 routine that remembers the last grounded point relative to the scrolling ground. Pit contact restores that world-relative point and zeroes gravity. The original death animation is never invoked by these handlers. The original original SWF is never overwritten. JPEXS static decompilation of the generated routine recovers the intended conditional and assignments exactly.

Variant SHA-256:

`0c56e569a99a60eed2dac9a4ab0fb819fe905a3421e50777c9e6282e8d028910`

The patch leaves enemies, boss scripts, level exits, scoring, ammunition, art and sounds unchanged. Original ammo rules remain in force; the user's ability to complete a boss can still depend on ammunition management. Manager may request an ammo refill extension if runtime evidence demonstrates an invincible-mode softlock.

### Controls and verification entry

- Left/Right or A/D: move.
- Up or W: jump.
- Down or S: duck and enter the exit pipe when centered above it.
- Mouse movement + left click: aim and shoot.
- M: music toggle.
- GameController needs a right-stick virtual pointer and a MouseLeft fire mapping, beyond keyboard-button mapping alone.

First intro ends at root frame 513. `clickStart.onPress` enters main menu 514. `button1.onRelease` plays story intro 541, which leads to HUD frame 515 and battle frame 516. The original password UI (`button3`, then `enterpassword.varPassword`, `enterpassword.button4`) accepts `lake` for normal first-area entry at frame 515. Other authored stage passwords: `sewer`, `shop`, `mountains`, `forest`, `beach`, `courtyard`, `castle`, `boss` (final area frame 539).

Useful observer state: `health` (10 max), `lives`, `currentLevel`, `kills`, `ammo`, `player._x`, `player._y`, `player.isDead`, `player._mcSafeX`, `player._mcSafeY`. Player symbol is 293 in campaign and 2162 in playable editor. `patch.json` enumerates source-body offsets and script context for each patch site.

## Manager-only remaining acceptance

1. Both original and invincible versions load completely offline in muted headless Ruffle.
2. Both enter real action and respond to input.
3. Original Rampage dies on contact; variant reports equivalent contact but remains alive, with shooting and kill score still working.
4. Gangster original loses health after actual attacks; variant receives the same attacks with health/lives unchanged.
5. Gangster pit recovery returns to usable geometry; campaign exits and final boss are still traversable.
6. Capture actual game frames at 2x, inspect covers and UI; archive the true observed outcomes.
7. Exclude/remove temporary `analysis/`, `pcode/`, `patched-analysis/`, and tool logs inside these two game directories before packaging. They are not runtime resources.

No Member browser, game launch, build, runtime test or screenshot was performed.

## Diagnostic contact and pit traces

Both patch scripts now accept `--observe original` or `--observe invincible` and an optional `--out` pointing under Discussion or /tmp. Diagnostic output defaults to `Discussion/.seats/M8/<game>-<mode>-observed.swf`. This path is deliberately separate from shipped resources. Instrumentation emits traces without modifying the game-state values it observes.

Rampage: all seven genuine collision gates emit `QA_HIT game=super-mario-rampage mode=... collision=true site=... playerFrame=... x=... y=... rootFrame=... kills=...`. The original hitTest Boolean is duplicated and tested; only true contacts log, and the original Boolean remains available for the original/variant gate. A structural action rewrite relocates every relative branch around inserted trace code.

Gangster: all 281 real health-write branches emit `QA_HIT game=gangster-bros mode=... attempted=<1|2|3> site=... hp=... lives=... level=... x=... y=... dead=...` before the original/zero health subtraction. All ten actual pit-hit branches emit `QA_PIT` with those state fields. The invincible observer uses the same safe-recovery routine plus trace inside the true pit branch; it does not simulate a contact.

Static menu placement coordinates (game-native pixel coordinates, adjust for letterboxing):
- Rampage loading Play center ≈ (259, 147), then title/instructions click ≈ (243, 148), canvas 500×300.
- Gangster initial clickStart (360, 240), main Play button1 (224, 260), story skip clickStart2 (360, 240), canvas 720×480. Frame541's actual onPress handler stops sounds and goes to515, avoiding the full story wait.

All four shipped original/variant SHA-256 values above remained unchanged after diagnostic generation.

### Stable-ground recovery correction

Manager runtime evidence showed a one-foot edge counted as standing before horizontal movement completed. The stable checkpoint now requires exact ground-shape support 26 px left, at center, and 26 px right of the current feet before replacing the spawn/last safe point. This prevents a stationary recovery loop over the same pit. Revalidation remains Manager-only.

## Camera and password review

In the Lake stage's third player EnterFrame handler, leftward scrolling begins when the player crosses x=330 and rightward scrolling begins beyond x=390. For either direction the script applies the same horizontal camera displacement to the player and the terrain. Saving `player._x - ground._x` therefore preserves the terrain position through camera movement in either direction. At restoration, adding the current terrain offset maps that saved point back into the visible stage. The vertical stage is frame 525. Its scrolling handler adjusts terrain and player height, so the recovery also stores and reconstructs `player._y - ground._y`. Native camera adjustment and subsequent movement are still applied after restoration.

The newer checkpoint requires solid support three pixels below the feet at x−26, x, and x+26. This places the saved point at least a sample-width away from the first cliff edge, where the native one-foot standing flag stayed true after horizontal movement. The fallback is the authored spawn point before the first qualifying checkpoint. These are conclusions from reading the scripts. Recovery on a moving platform, a narrow platform that cannot meet all three tests, a checkpoint scrolled beyond a screen boundary, and the vertical stage remain separate runtime cases. An independently moving platform can leave a stored terrain-relative point after capture.

The authored password route to the final area takes four clicks in native 720×480 coordinates. At the title, click (360,240) to reach menu frame 514. Click the password option at (224,423), then click within the editable field around (360,223). Select the existing text and type lowercase `boss`. Click the submit button at (360,298). The selected character and weapon, ten health, and 25 rounds are initialized by the menu handler as it enters frame 539. The field spans approximately x=196–524 and y=213–235. The button at (360,398) closes the panel.

The following generated analysis directories are eligible for Manager cleanup under `OriginalPlayer/games/` after outstanding reviews. Ruffle does not need them during playback.

- `super-mario-rampage/analysis/`
- `gangster-bros/analysis/`
- `gangster-bros/patched-analysis/`
- `gangster-bros/pcode/`

The same two game folders contain four generated tool files eligible for cleanup: `super-mario-rampage/decompile.log`, `gangster-bros/ffdec-help.txt`, `gangster-bros/patched-decompile.log`, and `gangster-bros/pcode.log`. The source URLs recorded in the other games' `source-download.txt` files document provenance.
