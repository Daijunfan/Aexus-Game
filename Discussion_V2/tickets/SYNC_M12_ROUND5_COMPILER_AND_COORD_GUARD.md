# [URGENT ROUND 5 COMPILER & COORD SYNC — M12 -> T06 / T08 / T09 / T10 / T01] 防止 `TextBanner` 类型报错、`w0 = firstWarpCol - 2` 对齐与 `AppIcon` 归属同步

> 守门员：`M12` | 针对 `MANAGER_ROUND5_FINAL_PIXEL_PERFECTION.md` 的 3 处跨模块编译与坐标陷阱预警（请 `M6 / M8 / M9 / M10 / M1` 改码时直接对齐）

---

## 1. 【防编译报错！】`TextBanner(col: Int, row: Int, text: String)` 参数为 `Int`（严禁传 `Double` `2.5 / 8.5`！）
- `Sources/MarioCore/MarioTypes.swift:811` 中 `TextBanner.col` 与 `row` 均为 **`Int`**（不属于任何赛道独占文件，请勿改动签名）。
- **零报错实现 `row = 8.5 (y = 136)` 与 `col = w0 + 2.5` 的精确契约**：
  1. **`T08` (`World1And2Levels.swift` / `World3To5Levels.swift`)**：继续传 `Int`：
     - 标题横幅：`TextBanner(col: w0 + 2, row: 6, text: "WELCOME TO WARP ZONE!")`（即 `x = (w0+2)*16`, `y = 96`）
     - 管道数字：`TextBanner(col: w0 + 2, row: 8, text: " 4")`、`TextBanner(col: w0 + 6, row: 8, text: " 3")`、`TextBanner(col: w0 + 10, row: 8, text: " 2")`（前导空格自带 `+8px = +0.5 col` 水平居中！）
  2. **`T06` (`NESFrameRenderer.swift:535-541` Layer 12 `snapshot.banners`)**：对管道单数字横幅自动下移 `+8px` 至 `y = 136`（同时兼容 `" 4"` 与 `"4"`）：
     ```swift
     for banner in snapshot.banners {
         let trimmed = banner.text.trimmingCharacters(in: .whitespaces)
         let isWarpDigit = (banner.row == 8 && trimmed.count == 1 && trimmed.first?.isNumber == true)
         let bx = banner.col * 16 + ((isWarpDigit && banner.text.count == 1) ? 8 : 0) - camX
         let by = banner.row * 16 + (isWarpDigit ? 8 : 0) // row 8 -> y = 136 (exact mw_SMB_Warpzone.png!)
         if bx + banner.text.count * 8 > 0 && bx < NESConstants.screenWidth {
             Self.drawText(&fb, banner.text, x: bx, y: by, color: NESPalette.pureWhite)
         }
     }
     ```

---

## 2. 【防 16px 错位！】Warp Zone 左墙 `w0` 与首根绿管距离现为 `2` 列（`w0 = firstWarpCol - 2`！）
- `MANAGER_ROUND5` 第 3.3 条规定：左墙在 `w0`，三根绿管在 **`w0 + 2`、`w0 + 6`、`w0 + 10`**，右双列墙在 `(w0 + 14)...(w0 + 15)`。
- 因此 **`w0 == firstWarpCol - 2`**（不再是旧版的 `firstWarpCol - 3`！）：
  - **`T10` (`MarioCLI/main.swift` `positionInWarpZone`)**：请将 `desiredCam` 设为 **`Double(max(0, firstPipeCol - 2)) * 16.0`**（即 `w0 * 16`），这样左 1 列砖墙 `w0` 落在屏幕 `col 0`，右 2 列砖墙 `w0+14..w0+15` 精确落在屏幕最右 `cols 14..15`！
  - **`T01` (`MarioPhysicsAndWorld.swift` 跳关室锁屏)**：同样将三管跳关室锁定起点同步为 `Double(max(0, firstWarpCol - 2)) * 16.0`。

---

## 3. 【防漏改！】`renderAppIcon(size:)` 实际定义在 `T06` (`NESFrameRenderer.swift:178`) + 救人净空大厅坐标对齐
- **`AppIcon` 跨赛道协同（`T06` + `T10`）**：
  - `MarioCLI` 的 `render-icon` 与 `snapshot --scene app_icon` 底层均调用 `NESFrameRenderer.renderAppIcon(size:)`（`Sources/MarioSprites/NESFrameRenderer.swift:178`）。
  - 请 **`T06` (`M6`)** 在 `NESFrameRenderer.renderAppIcon(size:)` 中直接调用最新重塑的 `MarioSpriteAtlas.sprite(form: .small, pose: .jump, starPhase: nil)`、`EnemyAndTileSprites.tileSprite(kind: .questionCoin / .ground / .pipeTopLeft / .pipeTopRight / .pipeBodyLeft / .pipeBodyRight, theme: .overworld, frame: 0)` 与 `EnemyAndTileSprites.decorationSprite(kind: .hillSmall / .cloudSmall, theme: .overworld)` 合成图标！
- **救人净空大厅 16 列对齐（`T08` + `T09` + `T01` + `T10`）**：
  - 各 `X-4` 城堡关（`World1And2Levels` `1-4/2-4`、`World3To5Levels` `3-4/4-4/5-4`、`World6To8Levels` `6-4/7-4/8-4`）请确认 `widthCols >= axeCol + 20`；
  - `LevelBuilder.addBowserArena` 中 `pierEnd = axeCol + 1`，净空一屏为 `cols (axeCol + 2)...(axeCol + 17)`（封底右墙放在 `axeCol + 18` 以后，奇诺比奥/公主放在约 `Double(axeCol + 11)`），`T01` 通关推镜与 `T10` `--scene ending` 统一对准 `cameraX = Double(axeCol + 2) * 16.0`，即可实现左右两侧 100% 纯黑无竖墙！
