# OLD_GAMES_SPEC.md — Old Games Plug-and-Play Container Protocol (v1.0)

`Old Games.app` (`/Applications/Old Games.app` + `~/.local/bin/old-games`) automatically discovers, showcases, builds, launches, and tracks every native macOS retro game located under `/Users/djf/develop/CS/Aexus-Game/`.

No SDK dependency, login, network call, or core-game code modification is ever required. Any subfolder dropped into `/Users/djf/develop/CS/Aexus-Game/<game-slug>/` (except `old-games-hub` and hidden/temporary directories) becomes immediately visible via real-time `FSEvents` hot-reload.

---

## 1. Zero-Configuration Discovery Levels

A game directory under `/Users/djf/develop/CS/Aexus-Game/<game-slug>/` is recognized automatically at two tiers:

### Tier A — Zero-Config Convention (Works Out of the Box)
Without adding any manifest file, `Old Games` inspects:
1. **Packaging Script (`scripts/package_app.sh`)**:
   - Extracts `APP_NAME` or `APP_BUNDLE_NAME` (e.g. `"Super Mario Bros.app"`, `"Fireboy and Watergirl.app"`), `DEST_APP` (`/Applications/<App>.app`), `CLI_DEST` (`~/.local/bin/<cli>`), `CFBundleIdentifier` (e.g. `com.oldgames.*`), `CFBundleVersion`, and `LSApplicationCategoryType`.
2. **Installed Bundle Check (`/Applications/<App>.app` & `~/Applications/<App>.app`)**:
   - If `Contents/MacOS/<Executable>` exists and is executable, the game is marked **Installed (`PLAY`)**, and its native `Contents/Resources/AppIcon.icns` is loaded directly.
   - If the `.app` bundle is not yet installed in `/Applications`, but `scripts/package_app.sh` (or `Package.swift`) exists locally, the game is marked **Ready to Build (`BUILD & PLAY`)** and can be compiled and installed in one click in the background without touching source files.
3. **SwiftPM `Package.swift` & `README.md` Metadata Extraction**:
   - Parses `# Title`, lead summary paragraph, `## Architecture` bullet highlights, `## Controls` table/list, `## CLI Reference` examples, linked hardware frameworks (`Metal`, `GameController`, `AVFoundation`, `sqlite3`), and frame-rate capabilities (`60.0988Hz`, `120Hz`).

### Tier B — Optional `old-game.json` Manifest (Override / Custom Enrichment)
Any future game (Swift, Rust, C++, Metal) may optionally place `old-game.json` at its repository root to customize presentation:

```json
{
  "id": "pac-man",
  "title": "Pac-Man",
  "subtitle": "1980 Namco Arcade Maze Classic",
  "tagline": "Pixel-exact Z80 timing, Namco 3-voice WSG audio, and 60.61Hz Metal CRT display.",
  "releaseYear": 1980,
  "version": "1.0.0",
  "developer": "Old Games Studio",
  "category": "arcadeAction",
  "playersBadge": "1–2 Players Alternating",
  "frameRateBadge": "60.61 Hz",
  "engineBadge": "Swift 6 · Metal · Namco WSG",
  "controllerSupport": true,
  "accentHex": "#FFD60A",
  "secondaryAccentHex": "#00E5FF",
  "appBundleName": "Pac-Man.app",
  "bundleIdentifier": "com.oldgames.pacman",
  "cliExecutableName": "pac-man",
  "packageScript": "scripts/package_app.sh",
  "coverImage": "assets/cover.png",
  "heroImage": "assets/hero.png",
  "screenshots": ["assets/shot1.png", "assets/shot2.png"],
  "controls": [
    { "action": "Move", "keyboard": "Arrow Keys / WASD", "controller": "D-Pad / Left Stick" },
    { "action": "Pause", "keyboard": "Esc / P", "controller": "Menu" }
  ]
}
```

---

## 2. Build, Launch & Headless Contracts

1. **One-Click Background Build**:
   - Runs `/bin/zsh <game-dir>/scripts/package_app.sh` asynchronously in a clean environment, streaming step progress (`[1/6] ... [6/6]`) into the container UI.
   - Upon exit `0`, verifies `/Applications/<AppBundleName>` and refreshes state to `Installed` automatically.
2. **Standard Headless & Icon Flags (Recommended for All Games)**:
   - `<AppExecutable> --self-test`: Silent headless health check (`NSApplication.ActivationPolicy.prohibited`, exit `0`, zero GUI window).
   - `<cli> render-icon --out <path.png> --size 1024`: Generates 1024px master icon PNG.
   - `<cli> snapshot --scene <name> --out <path.png> --scale 2`: Renders @2x offscreen gameplay preview PNG.
3. **Playtime & Telemetry**:
   - Container launches installed `.app` via `NSWorkspace` and observes process lifecycle (`NSRunningApplication`) to log accurate session playtime in `~/Library/Application Support/OldGamesHub/hub.sqlite3` without injecting any code into the game.
