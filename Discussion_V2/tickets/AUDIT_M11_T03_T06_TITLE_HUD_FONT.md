# [M11 -> T03 & T06] 原版 `ref/` 实测 Nametable 像素坐标与 8x8 CHR 字模校对单

> 校对官：`M11`（基于 `Discussion_V2/ref/mw_SMB_Title_Screen.png`、`ref_nes_w1_1_wikimedia.png`、`mw_Mushroom_Retainer_SMB1_W1-4_rescued.png`、`mw_SMBPlatform.png` 逐像素解包实测）

## 1. [T06 — `NESFrameRenderer.swift`] 5 处实测像素级坐标/图层偏差
1. **标题大牌尺寸与 Y 坐标（第 367 行）**：
   - `mw_SMB_Title_Screen.png` 实测：标题木牌占据 Nametable `col 5..26, row 4..14`，精确像素区域为 **`x = 40, y = 32, width = 176, height = 88`**！
   - 当前第 367 行画的是私有的 `176x80` `Self.titleSignboardSprite` 在 `y = 36`（矮了 8px 且下移了 4px）。请直接调用 `SMBTitleAndEndingArt.titleLogoBanner()`（或同步为 `176x88`）并绘制在 **`x = 40, y = 32`**！
2. **标题页 `TOP- 000000` X 坐标（第 381 行）**：
   - `mw_SMB_Title_Screen.png` 实测：`1 PLAYER GAME` 与 `2 PLAYER GAME` 在 `x = 88`（`col 11`），而 **`TOP- 000000` 在 `x = 96, y = 184`（`col 12, row 23`）**！当前第 381 行画在 `x = 88`，偏左了整整 1 个 Tile（8px）！
3. **城堡救人结局文案坐标（第 541–550 行）**：
   - `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png` 实测：
     - 第 1 行 `"THANK YOU MARIO!"`：**`x = 64, y = 80`**（`col 8, row 10`）
     - 第 2 行 `"BUT OUR PRINCESS IS IN"`：**`x = 40, y = 112`**（`col 5, row 14`）
     - 第 3 行 `"ANOTHER CASTLE!"`：**`x = 40, y = 128`**（`col 5, row 16`，注意原版是与上一行在 `x = 40` 左对齐，绝非居中，且与第一行之间隔开 32px！）
     - `8-4` 碧奇公主结局同理从 `y = 80` 起按 `16px` 行距排布在桥面上方黑区。
4. **移动平台钢梁精灵 `girderSegmentSprite`（第 1786–1804 行）**：
   - `mw_SMBPlatform.png`（`48x8`）逐像素解包实测：原版移动平台是 **纯 3 色精灵（白 `#FCFCFC` + 红 `#D82800` + 橘 `#FCA044` + 透明 `.`），完全没有黑色描边**！精确 `8x8` 单元矩阵如下：
     ```swift
     // W = pureWhite (#FCFCFC), R = marioRed (#D82800), G = marioSkin (#FCA044), . = transparent
     "WWWWWWWW",
     "RRRRRRRR",
     "GG....GG",
     "G.....RG",
     "G.....RG",
     "GGRRRRGG",
     "GGGGGGGG",
     "RRRRRRRR"
     ```
5. **暂停纯净度（第 68–70 行 & `drawPauseOverlay`）与 HUD 时间颜色（第 580 行）**：
   - 配合 `T07`：当 `snapshot.pauseMenuItems.isEmpty` 时（默认按 `Enter`/`P` 暂停），`render()` 保持 100% 原版纯净静止画面（不调暗、不画大黑框）；仅当 `!snapshot.pauseMenuItems.isEmpty`（用户按 `Esc`/`Tab` 呼出像素菜单）时才绘制 `drawPauseOverlay`。
   - 第 580 行 HUD `TIME` 数字在原版 `hurryUp` 时保持 `NESPalette.pureWhite`，无需闪烁肉粉色。

---

## 2. [T03 — `NESPaletteAndFont.swift`] 原版 7px 饱满 CHR 字模与 HUD 图标像素矩阵
经逐像素解包 `ref_nes_w1_1_wikimedia.png` 与 `mw_SMB_Title_Screen.png`，原版 8x8 字模采用 **7px 宽（bit `0xFE`，右侧留 1px 字距，底部留 1px 行距）**，而非当前 6px 宽 IBM 字模：
- **实测数字与关键符号精确字节**：
  - `"0"`: `[0x38, 0x4C, 0xC6, 0xC6, 0xC6, 0x64, 0x38, 0x00]`
  - `"1"`: `[0x18, 0x38, 0x18, 0x18, 0x18, 0x18, 0x7E, 0x00]`
  - `"2"`: `[0x7C, 0xC6, 0x0E, 0x3C, 0x78, 0xE0, 0xFE, 0x00]`
  - `"3"`: `[0x7E, 0x0C, 0x18, 0x3C, 0x06, 0xC6, 0x7C, 0x00]`
  - `"4"`: `[0x1C, 0x3C, 0x6C, 0xCC, 0xFE, 0x0C, 0x0C, 0x00]`
  - `"5"`: `[0xFC, 0xC0, 0xFC, 0x06, 0x06, 0xC6, 0x7C, 0x00]`
  - `"8"`: `[0x7C, 0xC6, 0xC6, 0x7C, 0xC6, 0xC6, 0x7C, 0x00]`
  - `"9"`: `[0x7C, 0xC6, 0xC6, 0x7E, 0x06, 0x0C, 0x78, 0x00]`
  - `"-"`: `[0x00, 0x00, 0x00, 0x7E, 0x7E, 0x00, 0x00, 0x00]`（注意原版 `1-1` 和 `TOP-` 的横杠是 **2px 厚**！）
  - `"M"`: `[0xC6, 0xEE, 0xFE, 0xFE, 0xD6, 0xC6, 0xC6, 0x00]`
  - `"W"`: `[0xC6, 0xC6, 0xD6, 0xFE, 0xFE, 0xEE, 0xC6, 0x00]`
  - `"A"`: `[0x38, 0x6C, 0xC6, 0xC6, 0xFE, 0xC6, 0xC6, 0x00]`
  - `"R"`: `[0xFC, 0xC6, 0xC6, 0xCE, 0xF8, 0xDC, 0xCE, 0x00]`
  - `"O"`: `[0x7C, 0xC6, 0xC6, 0xC6, 0xC6, 0xC6, 0x7C, 0x00]`
  - `"D"`: `[0xF8, 0xCC, 0xC6, 0xC6, 0xC6, 0xCC, 0xF8, 0x00]`
  - `"E"`: `[0xFE, 0xC0, 0xC0, 0xFC, 0xC0, 0xC0, 0xFE, 0x00]`
  - `"T"`: `[0xFC, 0x30, 0x30, 0x30, 0x30, 0x30, 0x30, 0x00]`
  - `"©"`: `[0x3C, 0x42, 0x99, 0xA1, 0xA1, 0x99, 0x42, 0x3C]`
- **HUD 乘号 `hudCrossGlyph()`（`ref_nes_w1_1_wikimedia.png` `x=96, y=24` 实测）**：
  原版是精致小巧的 5x5 单像素斜叉（位于第 2..6 行）：
  ```
  ........
  ........
  .W...W..
  ..W.W...
  ...W....
  ..W.W...
  .W...W..
  ........
  ```
- **HUD 闪烁小金币 `hudCoinIcon`（`ref_nes_w1_1_wikimedia.png` `x=88, y=24` 实测）**：
  ```
  ..GGK...
  .GGGGK..
  .GGZGK..
  .GGZGK..
  .GGZGK..
  .GGGGK..
  .KGGKM..
  ..KKM...
  ```
  （其中 `G` 随 `questionGold(frame:)` 4 拍闪烁，`K` = 黑 `#000000`，`M` = 砖棕 `#C84C0C`）。
