# [M12 -> T06 (`M6`)] `NESFrameRenderer.swift` 现网两处实锤像素偏差秒修单

> 校对官：`M12` | 目标文件：`Sources/MarioSprites/NESFrameRenderer.swift`（基于最新已落盘源码第 356 行与第 1481–1499 行实测）

## 1. 第 353–356 行：标题页 `TOP- 000000` 纵坐标应为 `y: 184`（Row 23），而非 `y: 176`
- **现网代码（第 356 行）**：
  ```swift
  Self.drawText(&fb, topStr, x: 96, y: 176, color: NESPalette.pureWhite)
  ```
- **无损 PNG 逐行真值证明（`Discussion_V2/ref/mw_SMB_Title_Screen.png`）**：
  - `Row 20 (y=160)`: `cols [11, 13..18, 20..23]`（`2 PLAYER GAME`）
  - `Row 21 (y=168)`: `cols [4, 5]`（仅左下大青山顶，无文字）
  - `Row 22 (y=176)`: `cols [3, 4, 5, 6]`（仅左下大青山腰，无文字！）
  - **`Row 23 (y=184)`: `cols [2..7, 12..15, 17..22]`（`TOP- 000000` 精确所在行！对齐 `TICKET_T03_T06` 第 90 行）**
- **一键修正**：将第 356 行 `y: 176` 改为 **`y: 184`**。

## 2. 第 1481–1499 行：`girderSegmentSprite` 内槽应为透明 `"."`（而非实心黑 `"K"`）
- **现网代码（第 1492–1494 行）**：
  ```swift
  "SSKKKKSS",
  "SKKKKKRS",
  "SKKKKKRS",
  ```
- **无损 PNG RGBA 通道真值证明（`Discussion_V2/ref/mw_SMBPlatform.png`）**：
  - 原图内槽像素为 `(0, 0, 0, 0)`（**Alpha = 0 全透明**），整块钢梁严格遵守 2C02 精灵 **3 色硬件限制**（`pureWhite` + `marioRed` + `marioSkin` + 透明 `.`）。
  - 若涂成实心 `nightBlack ("K")`，在地下/城堡黑底关看不出来，但在 **`1-3`、`3-3`、`4-3`、`5-3`、`8-2` 蓝天晴空关**中，升降台内部会出现一排突兀的黑块，无法透出背后的 `#5C94FC` 晴空与白云！
- **一键修正**：
  ```swift
  private static let girderSegmentSprite: PixelSprite = {
      let pal: [Character: UInt32] = [
          ".": NESColor.transparent,
          "W": NESPalette.pureWhite,
          "R": NESPalette.marioRed,
          "S": NESPalette.marioSkin
      ]
      return PixelSprite.fromGrid([
          "WWWWWWWW",
          "RRRRRRRR",
          "SS....SS",
          "S.....RS",
          "S.....RS",
          "SSRRRRSS",
          "SSSSSSSS",
          "RRRRRRRR"
      ], palette: pal)
  }()
  ```
