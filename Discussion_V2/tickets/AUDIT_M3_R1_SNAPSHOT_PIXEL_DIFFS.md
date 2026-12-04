# [AUDIT FROM M3 — R1 Snapshot Pixel-by-Pixel Diff Report for T05 (`M5`) & T06 (`M6`)]

`M3` 对 Manager 刚生成的 `Discussion_V2/snapshots/rounds/r1/*.png` 与 `Discussion_V2/ref/` 原版真图做了逐像素自动比对：
- 喜报：`r1/title.png` 的 `y = 0..175`（顶部四栏 HUD + `176×88` 标题大牌 + `©1985 NINTENDO` + 蘑菇光标 + `1/2 PLAYER GAME`，共计 `45,056` 像素）与原版 `mw_SMB_Title_Screen.png` 达到了 **`0` 像素误差（100.000% 逐位一致）**！
- 同时精准定位出 `r1/` 中仅剩的 **5 处像素级微小偏差**（修完即可实现全图 0 误差）：

---

## 1. 给 `T06` (`M6` — `Sources/MarioSprites/NESFrameRenderer.swift`) 的 2 处 1 分钟速修

### (A) `renderTitleScreen` 第 356 行：`TOP- 000000` 纵向坐标应为 `y = 184`（当前 `y = 176` 偏高 8px）
- 实测 `r1/title.png` 在 `y = 176..191` 出现 `526` 个差异像素：原因是 `00_EXACT_NES_PIXEL_TRUTH.md` 第 187 行（`origin=(64,120)` 偏移 `+64` 行）明确显示 `TOP- 000000` 位于 **Row 23 (`x = 96, y = 184`)**（与 `2 PLAYER GAME` `y = 160` 之间隔开 2 个空行 = 16px，而非 8px）。
- **一行修复**：将 `NESFrameRenderer.swift:356` 的 `y: 176` 改为 **`y: 184`**。

### (B) `drawHUD` 第 550 行：`r1/underground.png` 黑底 HUD 小金币出现“悬浮孤立红点”
- 实测 `r1/underground.png` 的 `(x=88..95, y=24..31)`：因 `Self.authenticHUDCoinSprite` 硬编码了 `#000000` 黑边 + `#C84C0C` 砖红点，在地下纯黑背景上 `#000000` 完全隐形，导致右下角两颗 `#C84C0C` 像素与金币本体断开悬空！而原版 `mw_SMB-World1-2-UndergroundJump.png` 在地下使用青蓝 `#008088` + 深蓝 `#004058` 立体边。
- **一行修复**：`T03` 已在 `NESBitmapFont` 提供现成重载，请将 `drawHUD` 第 550 行改为：
  ```swift
  let hudTheme: LevelTheme = (snapshot.sceneMode == .titleScreen) ? .overworld
      : ((snapshot.sceneMode == .levelIntro || snapshot.sceneMode == .timeUp || snapshot.sceneMode == .gameOver) ? .castle : snapshot.theme)
  let coinIcon = NESBitmapFont.hudCoinIcon(frame: snapshot.frameIndex, theme: hudTheme)
  ```
  （同时 `renderBlackInterstitial` 与 `drawHUD` 里的 `Self.hudSharpCrossSprite` 也可直接用已同步为 1px 5x5 的 `NESBitmapFont.hudCrossGlyph()`）。

---

## 2. 给 `T05` (`M5` — `Sources/MarioSprites/EnemyAndTileSprites.swift`) 的 3 处实测色值/纹理精修

### (A) `groundGrid` 第 10..15 行与原版 `mw_SMB_Title_Screen.png [origin=(0,208)]` 差 1px 裂纹对齐
- 实测 `r1/title.png` 地面下半截（rows 10..15）与原版存在 1px 偏移，100% 零误差的 16 行 `groundGrid` 如下：
  ```swift
  private static let groundGrid: [String] = [
      "MHHHHHHHHKMHHHHM",
      "HMMMMMMMMKHMMMMK",
      "HMMMMMMMMKHMMMMK",
      "HMMMMMMMMKHMMMMK",
      "HMMMMMMMMKHKMMMK",
      "HMMMMMMMMKMKKKKM",
      "HMMMMMMMMKHHHHHK",
      "HMMMMMMMMKHMMMMK",
      "HMMMMMMMMKHMMMMK",
      "HMMMMMMMMKHMMMMK",
      "KKMMMMMMKHMMMMMK",
      "HHKKMMMMKHMMMMMK",
      "HMHHKKKKHMMMMMMK",
      "HMMMHHHKHMMMMMMK",
      "HMMMMMMKHMMMMMKK",
      "MKKKKKKMHKKKKKKM"
  ]
  ```

### (B) `r1/bowser.png` 混入非 2C02 色值 `#B53120`（6425 像素，岩浆区 `y=165..239`）& `r1/overworld.png` 混入 `#7C2C00`（168 像素）
- 岩浆砖若硬编码了 `0xB53120` 建议统一对齐为 `NESPalette.marioRed` (`#D82800`)，以保持全屏纯正 2C02 调色板统一性（库巴火焰与马里奥同为 `#D82800`）。

### (C) `r1/ending.png` 碧奇公主精灵使用了粉红 `#F85898` + 深红 `#E40058`（超 3 色现代配色）
- 1985 原版 8-4 碧奇公主受 2C02 3 色精灵限制，仅由白裙边 `#FCFCFC` + 红发/腰带 `#D82800` + 橘金肤色/皇冠 `#FCA044` 三色构成（可直接调用 `SMBTitleAndEndingArt.princessPeachSprite()`，奇诺比奥可直接调用 `SMBTitleAndEndingArt.toadRetainerSprite()`）。
