# Mario Combat — 马里奥战斗经典合集

A native macOS collection shell for six classic Flash-era action and combat games. Original SWF movies are preserved as separate resources and played locally by the bundled Ruffle player. Each edition has an unmodified original and a separately documented invincibility variant.

## Architecture

- **MarioCombatApp** — Swift 6 / AppKit collection lobby, native window and controls.
- **MarioCombatCore** — shared Codable catalog models, resource discovery and SHA-256 integrity validation.
- **mario-combat** — command-line catalog, verification, information, diagnostic and launch interface.
- **OriginalPlayer** — bundled Ruffle player, local host, controller mapping, audio bridge, catalog and per-edition SWF resources.
- **scripts/swf** — per-edition bytecode patch sources and patch records. Original movies are not modified in place.

The app is designed for macOS 14 or later. The six catalog IDs are:

- mario-combat
- mario-combat-deluxe
- super-smash-flash
- mario-remix-boss
- super-mario-rampage
- gangster-bros

## Controls

The native shell provides a collection lobby, an edition toolbar, original / invincibility mode selection, restart, mute and per-edition keyboard / controller guidance. Exact game controls are supplied by catalog metadata and may differ between editions. The right stick moves the virtual aim cursor; pressing it clicks Flash menus. In Gangster Bros., the right trigger fires. Two-controller key handoff and actual in-game pointer shots were verified using simulated GameController samples.

## CLI

    mario-combat list
    mario-combat list --json
    mario-combat verify --all
    mario-combat verify --json
    mario-combat info --edition mario-combat --mode original
    mario-combat info --edition mario-combat --mode invincible --json
    mario-combat self-test
    mario-combat snapshot --scene lobby --edition mario-combat --out /tmp/mario-lobby.png --scale 2
    mario-combat snapshot --scene gameplay --edition mario-combat --out /tmp/mario-gameplay.png --scale 2
    mario-combat render-icon --out /tmp/mario-icon.png --size 1024
    mario-combat play --edition mario-combat --mode original
    mario-combat play --edition mario-combat --mode invincible --mute

- list displays the editions in the bundled catalog.
- verify checks that every original and invincible SWF exists, is non-empty, and matches its recorded SHA-256 digest.
- info displays the selected edition's provenance, controls and chosen movie resource.
- self-test delegates to the bundled native app's silent headless diagnostic mode.
- snapshot delegates to the native offscreen lobby renderer or captures a verified, muted Ruffle gameplay frame at 2×.
- render-icon exports a square PNG from OriginalPlayer/artwork/icon-master.png or assets/AppIcon-1024.png.
- play opens the native collection and is the only CLI command that launches a game UI.

For source-tree diagnostics only, MARIO_COMBAT_RESOURCES may point to an alternate OriginalPlayer directory when accompanied by MARIO_COMBAT_DIAGNOSTIC=1. Installed release builds resolve resources from their own app bundle and do not depend on a source checkout.

## Build and packaging

The Manager-controlled packaging script builds the SwiftPM release products, stages a uniquely named app bundle, embeds the player resources and CLI, signs the staged bundle, and installs it at /Applications/Mario Combat.app with a ~/.local/bin/mario-combat launcher. It supports --stage-only for staging without installation. Members do not run builds, tests, packaging or app launches; those operations are reserved for the Manager's integration and verification pass.

## Provenance and variants

Each edition's OriginalPlayer/games/<id>/metadata.json and patch.json record its source and the transformation used to produce its invincibility variant. The catalog stores SHA-256 digests for both movie files. A variant is a separate SWF; original source files are not overwritten. All twelve shipping routes and all six damage differentials were verified. See [the actual gameplay evidence](docs/verification/README.md), [the selection and original releases](docs/research/collection-selection.md), and the three release-audit records in docs/verification/final/.
