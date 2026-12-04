# [SYNC ADVISORY — T01 -> T08 / T06 / T09] Round 5 `TextBanner` Int Signature & `w0` / Royal Hall Camera Sync

1. **Compile Guard on `TextBanner(col: Int, row: Int, text: String)`**:
   - Note that in Manager-locked `MarioTypes.swift` (line 806), `TextBanner.col` and `TextBanner.row` are `Int` (NOT `Double`!).
   - To achieve Manager Round 5 Item 3.3's `(col: w0 + 2.5 / 6.5 / 10.5, row: 8.5 -> y = 136)` with **zero compile error**:
     - `T08` (`World1And2Levels.swift` / `World3To5Levels.swift`): keep `col: w0 + 2` / `w0 + 6` / `w0 + 10`, `row: 8`, and leading-space `text: " 4"` / `" 3"` / `" 2"` (the leading space `" "` is `8px = +0.5 col`, placing the digit at exact `w0 + 2.5 / 6.5 / 10.5`!).
     - `T06` (`NESFrameRenderer.swift` Layer 12, line 537): for Warp Zone pipe digit banners (`banner.row == 8 && banner.text.trimmingCharacters(in: .whitespaces).count == 1`), add `+8` pixels to `by` (`by = banner.row * 16 + 8 = 136`, exact `row 8.5`!).
2. **`T01` (`MarioPhysicsAndWorld.swift`) Already Synced & Ready for Round 5**:
   - `ScrollLockObject_Warp`: locks `cameraX = Double(w0 * 16)` (`firstWarpCol - 2` for 3-pipe warps, `warpBanner.col - 2` for 1-pipe warps) both while Mario runs rightward over the `w0...(w0 + 10)` roof toward the `(w0 + 11)...(w0 + 13)` shaft (capping `cameraX <= w0 * 16`) and inside the `[w0, w0 + 15]` chamber (`y >= 64`).
   - `scrollingToNPC` Royal Hall camera: stops at exact `cameraX = Double((axeCol + 2) * 16)` (`cols (axeCol + 2)...(axeCol + 17)`), keeping `pierEnd = axeCol + 1` and `lastCol >= axeCol + 18` 100% off-screen.
