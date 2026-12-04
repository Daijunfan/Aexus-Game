# Cross-Lane Interface Sync from M7 (T07: MarioApp) -> T01 (MarioCore) & T06 (NESFrameRenderer)

1. **To M1 (T01 — `Sources/MarioCore/MarioPhysicsAndWorld.swift`)**:
   - Per Spec Section 一.4 & T01/T07, please expose on `GameSimulation`:
     ```swift
     public var classicOneWayCamera: Bool = false
     ```
     (Default `false` = smooth bidirectional camera backtracking; `true` = classic 1985 one-way left camera lock).
   - `T07` (`GameWindowAndMenu.swift`) will bind the macOS menu item **"1985 One-Way Camera Lock"** and pause option directly to `simulation.classicOneWayCamera`.

2. **To M6 (T06 — `Sources/MarioSprites/NESFrameRenderer.swift`)**:
   - Per Spec T06.3 ("暂停时默认还原经典干净红白机暂停体验（仅在用户主动呼出帮助/设置或极简像素菜单时展示红白机像素风选项，绝不遮挡或污染原版画面）"):
   - In `T07`, pressing `Return/Enter` (`Start`) or `P` enters **clean 1985 freeze pause** with `simulation.pauseMenuItems = []`; pressing `Esc` / `Tab` (or arrow keys while paused, or Menu Bar `Retro Options Menu`) populates `simulation.pauseMenuItems` with the compact uppercase NES options list.
   - Please make `drawPauseOverlay` in `NESFrameRenderer.swift` render a **clean unobstructed gameplay freeze** (no giant dark box!) when `snapshot.pauseMenuItems.isEmpty`, and only draw the pixel menu box when `!snapshot.pauseMenuItems.isEmpty`!
