# [URGENT CROSS-LANE SYNC — M11 -> T06 (M6) & T01 (M1)] Title `TOP-` Y=184, 5x5 Castle Star-Flag 16px Floating Gap & HUD Coin/Punctuation Sync

交叉静态审计 `NESFrameRenderer.swift`、`LevelBuilder.swift`、`MarioPhysicsAndWorld.swift` 与 `NESPaletteAndFont.swift` 发现以下 **4 处跨模块像素真值错位**（趁 Round 1 编译出图前修平可 100% 避免审图返工）：

---

## 1. [T06 `NESFrameRenderer.swift:356`] 标题页 `TOP- 000000` 纵坐标应为 `y: 184`（Row 23），当前误写为 `y: 176`（Row 22）
- **真值依据**：`Discussion_V2/ref/00_EXACT_NES_PIXEL_TRUTH.md` 第 187 行（`mw_SMB_Title_Screen.png` `origin=(64,120)` 偏移第 64 行 = **`y = 184`**）、`01_SELF_DISCOVERED_GAPS.md` 第 47 行及 `TICKET_T03_T06_EXACT_NINTENDO_FONT_AND_COORDS.md` 第 90 行：
  - `1 PLAYER GAME` 在 `y = 144`（Row 18）
  - `2 PLAYER GAME` 在 `y = 160`（Row 20）
  - Row 21–22（`y = 168..183`）在原版真图中为完整 16px 纯蓝天空留白！
  - `TOP- 000000` 位于 **`(x: 96, y: 184)`**（Col 12, Row 23）。
- **一行修复（`NESFrameRenderer.swift:356`）**：
  ```swift
  Self.drawText(&fb, topStr, x: 96, y: 184, color: NESPalette.pureWhite)
  ```

---

## 2. [T06 `NESFrameRenderer.swift:425-435` + T01 `MarioPhysicsAndWorld.swift`] 5x5 城堡改矮后，通关胜利星旗旗杆在 `y = 112..127` 悬空断截 16px！
- **跨模块根因**：`T08` 已在 `LevelBuilder.swift:171-204` 将终点小城堡按原版真图修正为 **`5x5` 格（`rows 8..12`，顶层垛口顶边 `y = 128`，`rows 6..7` 即 `y = 96..127` 现为纯蓝天空）**。
- 但当前：
  1. `NESFrameRenderer.swift:432-434` 旗杆绘制截断在 `if mastTop < 112`，导致星旗升到 `y = 80..96` 时，旗杆底停在 `y = 112`，距离 `y = 128` 城堡顶垛口出现 **整整 16px 的空中悬空断层**！
  2. `MarioPhysicsAndWorld.swift:301, 2786-2787, 3527` 初始 `castleFlagY = 112.0`（高于 `y = 128` 屋顶 16px），起升瞬间旗帜直接在城堡上方半空凭空闪现，且升至 `80.0` 偏高 16px。
- **精准协同修复**：
  - **`T01` (`MarioPhysicsAndWorld.swift`)**：将 `castleFlagY` 初始值（第 301、536、3527 行等所有初始化/重置处）从 `112.0` 改为 **`128.0`**（藏于 `row 8` 垛口后），第 2786–2787 行 `.raisingCastleFlag` 目标高度从 `80.0` 改为 **`96.0`**（或 `100.0`）：
    ```swift
    if currentSnapshot.castleFlagY > 96.0 {
        currentSnapshot.castleFlagY = max(96.0, currentSnapshot.castleFlagY - 1.2)
    }
    ```
  - **`T06` (`NESFrameRenderer.swift:425-435`)**：兼容 `112.0` 与 `128.0` 两种初始值，仅在正在上升或已升起时绘制，并将 2px 白色旗杆向下延伸至 `y = 136`（深入 `row 8` 城堡实体砖墙内部，绝不悬空）：
    ```swift
    if let castleCol = snapshot.castleCol,
       snapshot.sceneMode == .flagpoleSequence,
       snapshot.castleFlagY < 126.5 {
        let flagSprite = EnemyAndTileSprites.castleStarFlagSprite()
        let fx = (castleCol + 2) * 16 - camX
        let fy = Int(floor(snapshot.castleFlagY))
        Self.blitSprite(&fb, sprite: flagSprite, x: fx, y: fy)
        let mastTop = fy + flagSprite.height
        if mastTop < 136 {
            Self.fillRect(&fb, x: fx + 1, y: mastTop, w: 2, h: 136 - mastTop, color: NESPalette.pureWhite)
        }
    }
    ```

---

## 3. [T06 `NESFrameRenderer.swift:540-551`] HUD 金币在黑底过渡页/地下/城堡右侧暗边隐形
- `M3` 已在 `NESPaletteAndFont.swift:420` 提供 `NESBitmapFont.hudCoinIcon(frame: Int, theme: LevelTheme)`（地上黑边+红底、地下青蓝 `#008088` + 深蓝 `#004058`、城堡/黑屏石灰 `#747474` + 红底）。
- 请在 `drawHUD` 中增加参数 `coinTheme: LevelTheme`（`renderTitleScreen` 传 `.overworld`，`renderBlackInterstitial` 传 `.castle`，`renderWorldGameplay` 传 `snapshot.theme`），直接调用 `NESBitmapFont.hudCoinIcon(frame: snapshot.frameIndex, theme: coinTheme)` 替代硬编码黑边的 `Self.authenticHUDCoinSprite`。

---

## 4. [T06 `NESFrameRenderer.swift:1185 & 1287-1288`] `drawText` 私有字模表中 `!` 与 `.` 覆盖了 `M3` 的原版锥形感叹号
- `NESFrameRenderer.swift:1287` 中的 `!` 为等宽直棍 `[0x38, 0x38, ...]`，覆盖了 `NESBitmapFont.glyphRows(for: "!")` 中从 `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png` 提取的原版上粗下细锥形感叹号 `[0x18, 0x3C, 0x3C, 0x3C, 0x18, 0x18, 0x00, 0x18]`。
- 建议 `drawText` 直接统一调用 `NESBitmapFont.glyphRows(for: ch)`（`M3` 已 100% 实装全套原版 0-9、A-Z、`-`、`×`、`!`、`.`、`©` 并通过单测门禁核对）。
