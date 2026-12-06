# Native collection design

## Scope

The native shell is AppKit under Swift 6, with every application, window, view and diagnostic entry point isolated to `@MainActor`. `MarioCombatCore` supplies the catalog and resource root. The original games remain inside M1's bundled Ruffle player; native UI does not replace game rules, progression or artwork.

M3 owns `AppMain.swift`, `MarioWindowController.swift`, `CollectionLobby.swift`, `PlayerStage.swift` and `AppDiagnostics.swift`. M1 owns `OriginalGameView.swift`, `OriginalAudioOutput.swift` and the HTML/JS host. Shared catalog, Package.swift, package scripts and captures remain Manager-owned.

## Collection and play flow

The default window opens a native 3-column, 2-row collection with a warm near-black palette, coral selection and gold mode accents. A featured region presents the two Combat titles using the same real cover sources as the cards. Catalog English/Chinese titles, release years and player counts are shown without invented popularity claims. Cover images are loaded from the catalog's `cover` paths. If a normal app cover is absent, the UI shows an unmistakable typographic placeholder; the diagnostic lobby renderer rejects missing covers so an acceptance image cannot silently use placeholders.

Each card retains its own original/invincible choice; a global switch updates every game. Preferences save the chosen edition, mode map, audio mute state and actual edition-open counts. They do not fabricate checkpoint completion or alter original game saves. Mode changes during play recreate the view with the new SWF route. Restart recreates the same route and carries current mute state.

The native play bar provides collection, mode, restart, mute and controls. Opening controls or the controller-accessible toolbar pauses the host and suppresses native movie input. The guide renders catalog controls, authored combo notes and per-player gamepad bindings. Closing a guide by controller waits for the navigation buttons to return to neutral before movie input resumes, preventing a close gesture from also becoming an attack or confirmation.

## Keyboard and controllers

Lobby: arrows select, Return starts, G toggles the selected game, Shift-G toggles all games; Tab and Space use real NSButton focus/action behavior. Controller directions select, A/Menu confirms, X toggles the selected mode and Y toggles all modes.

Play: Cmd-L returns to the collection, Cmd-G changes mode, Cmd-R restarts, Cmd-Option-M changes mute and Cmd-/ toggles controls. Options or both thumbstick buttons opens the native toolbar; direction selects, A confirms and B returns. The guide supports Escape, arrows, Page Up/Down and Home/End, as well as controller scrolling. M1 owns the two independent physical-controller-to-movie masks.

## Integration contract

Current player initializer: `OriginalGameView(frame:resources:offscreen:edition:invincible:startMuted:)`, where `edition` is the catalog ID `String`. Calls use `edition.id`; the full GameEdition remains in native presentation. Native methods used are `setNativeInputSuppressed(_:)`, `setPaused(_:)`, `setMuted(_:)` and idempotent `shutdown()`.

Audio diagnostic type is `MarioAudioBridge`, with `static func verifyOffline() throws -> Bool`. Headless entry explicitly sets `MARIO_COMBAT_DIAGNOSTIC=1` for Core's diagnostic resource-override opt-in, and sets `MARIO_SILENT=1` (and compatible `MARIO_COMBAT_SILENT=1`), passes `offscreen:true` and `startMuted:true`, and suspends WebKit media before its first run-loop turn.

## Offscreen commands

- `--self-test [--edition id] [--mode original|invincible]`: validates resource integrity, checks selected route/metadata/painted real canvas, then invokes native offline audio validation.
- `--self-test-all`: validates resources once, traverses all catalog editions in both modes and checks native offline audio once.
- `--render-lobby path.png --scale 2`: uses the real native lobby and actual covers at 1240×860 logical points, rendering a 2480×1720 PNG. Scale accepts 1–4.
- `--player-snapshot path.png [--edition id] [--mode original|invincible]`: reads the actual Ruffle canvas, places it inside the same native PlayerStage, and exports a 2480×1720 root-view PNG including native controls.

Diagnostics choose NSApplication's prohibited activation policy before dispatch, bypass the ordinary app delegate and never order a window. Native capture uses an unordered window and PDF-to-sRGB-PNG rendering. Each player route has a 60-second monotonic timeout and cancels work, shuts down the player and removes the window in a deferred cleanup path. A painted-canvas route check does not prove combat correctness, boss coverage or invincibility semantics; those are separate Manager verification responsibilities.

## Verification record

M3 performed source readback and independent static interface/actor/lifecycle reviews only. No compilation, typecheck, tests, app/CLI/browser launch, audible playback, packaging, signing or git operations were performed by M3 or its helpers. Static review corrected the edition-ID parameter mismatch, native header coordinates, help accessibility labels, keyboard guide scrolling and controller close-button leakage.

M1 received source-backed coordination tickets for desired focus/mute/pause replay across asynchronous host startup and permanent audio teardown. Manager must verify final integration, fonts/layout, real game routes, original/invincible battle behavior and published captures before acceptance.
