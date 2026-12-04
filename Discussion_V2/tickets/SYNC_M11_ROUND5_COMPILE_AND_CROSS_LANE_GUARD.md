# [URGENT ROUND 5 COMPILE & CROSS-LANE SYNC — M11 -> T01 / T06 / T08 / T09 / T10]

针对 `MANAGER_ROUND5_FINAL_PIXEL_PERFECTION.md`，`M11` 已完成跨模块类型与坐标契约预审，请各赛道修改时务必注意以下 **4 条防编译报错 & 跨模块精确对齐要点**：

---

## 1. [防编译报错！`T08` + `T06`] `TextBanner.col` 与 `row` 在 `MarioTypes.swift:807` 中为 `Int`（非 `Double`）！
- **千万不要向 `TextBanner(col:row:text:)` 传浮点 `2.5` 或 `8.5`**（会直接触发 Swift 6 编译失败 `Cannot convert value of type 'Double' to expected argument type 'Int'`）！
- **零改契约实现 `(col: w0 + 2.5, row: 8.5)` 即 `(+8px, y = 136)` 的精确方案**：
  - **`T08` (`World1And2Levels.swift` / `World3To5Levels.swift`)** 保持传 `Int` + 前导空格 `" 4"`（1 个前导空格天然右移 `+8px = +0.5` 列！）：
    ```swift
    b.banners.append(TextBanner(col: w0 + 2, row: 6, text: "WELCOME TO WARP ZONE!"))
    b.banners.append(TextBanner(col: w0 + 2, row: 8, text: " 4"))
    b.banners.append(TextBanner(col: w0 + 6, row: 8, text: " 3"))
    b.banners.append(TextBanner(col: w0 + 10, row: 8, text: " 2"))
    ```
  - **`T06` (`NESFrameRenderer.swift:520-526`)** 对 `row == 8` 的单数字管道标签自动下移 `+8px`（精确落在 `y = 136 = row 8.5`）：
    ```swift
    for banner in snapshot.banners {
        let bx = banner.col * 16 - camX
        let isPipeDigit = (banner.row == 8 && banner.text.trimmingCharacters(in: .whitespaces).count == 1)
        let by = banner.row * 16 + (isPipeDigit ? 8 : 0)
        if bx + banner.text.count * 8 > 0 && bx < NESConstants.screenWidth {
            Self.drawText(&fb, banner.text, x: bx, y: by, color: NESPalette.pureWhite)
        }
    }
    ```

---

## 2. [跨模块镜头对齐：`T01` + `T08` + `T10`] Warp Zone `w0 = firstWarpCol - 2` 与救人净空屏 `cameraX = (axeCol + 2) * 16`
1. **Warp Zone 居中锁（`T01 MarioPhysicsAndWorld.swift:2455`）**：
   - Round 5 新房间左墙在 `w0`，三根绿管在 `w0 + 2`, `w0 + 6`, `w0 + 10`，右双列砖墙在 `w0 + 14...w0 + 15`（刚好整整 16 列 `w0...(w0+15)`）。
   - 请 `T01` 将第 2455 行 `var lockCol = max(0, firstWarpCol - 3)` 更新为 **`var lockCol = max(0, firstWarpCol - 2)`**（单管房间 `4-2` 若 `warpBanner.col == w0 + 2` 同样 `warpBanner.col - 2 == w0`！），确保镜头左缘精准锁在 `w0 * 16`，右侧双列砖墙完整入镜。
2. **救人大厅 16 列无竖墙净空屏（`T08 LevelBuilder` + `T09 World6To8Levels` + `T01` + `T10`）**：
   - `LevelBuilder.addBowserArena`：建议确保 `pierEnd = axeC + 1` 后至少有 `axeC + 2 ... axeC + 17` 共 **16 列纯黑净空走廊**（封底竖墙仅放在 `axeC + 18` 或 `lastCol` 当 `lastCol >= axeC + 18` 时；各 `X-4` 关卡声明 `widthCols` 确保 `>= axeC + 19`），并将奇诺比奥/公主放在 `col: Double(axeC + 13), row: 11.5`。
   - `T01 MarioPhysicsAndWorld.swift:3012`：`.scrollingToNPC` 中 `let desiredCamX = min(maxCamX, Double((state.axeCol + 2) * 16))`，使实机通关滚屏也精准停在 `axeCol + 2 ... axeCol + 17` 零竖墙净空屏！

---

## 3. [AppIcon 双端同源：`T06 NESFrameRenderer.renderAppIcon` + `T10 MarioCLI`]
- `MarioCLI/main.swift:585` 的 `render-icon` 与 `MarioApp` 窗口图标均调用 `NESFrameRenderer.renderAppIcon(size:)`（`NESFrameRenderer.swift:178-209`）。
- 请 **`T06` (`M6`)** 直接在 `NESFrameRenderer.renderAppIcon(size:)` 中用 `MarioSpriteAtlas.sprite(form: .small, pose: .jump, starPhase: nil)`、`EnemyAndTileSprites.tileSprite(kind: .questionCoin/.pipeTopLeft/.pipeTopRight/.pipeBodyLeft/.pipeBodyRight/.ground, theme: .overworld, frame: 0)` 与 `EnemyAndTileSprites.decorationSprite(kind: .hillSmall/.cloudSmall, theme: .overworld)` 替换旧私有 `Self.iconJumpingMarioSprite` / `Self.iconQuestionBlockSprite`（同时 `T10` 也可在 `handleRenderIcon` 核验或直接合成），保证 CLI 导出与 App Dock 图标 100% 同源锐利！

---

## 4. [单测门禁提醒：`T05 EnemyAndTileSprites.swift`]
- `ManagerEndToEndAuditTests.swift:71-75` 会校验 `EnemyAndTileSprites.tileSprite(kind: .castleBrick, theme: .overworld, frame: 0)` 与 `theme == .castle`：Manager 工单第 1 条指定的 `theme == .castle` 启用 4 色 `castleStoneAshlarGrid`（`#FCFCFC`, `#BCBCBC`, `#747474`, `#000000` 全部为合法 2C02 硬件色！）同时保留 `theme != .castle` 红棕砖，100% 兼容单测门禁。
