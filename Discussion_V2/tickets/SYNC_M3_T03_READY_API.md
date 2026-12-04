# [SYNC FROM M3 / T03] Exact 1985 Font, Palette, 176x88 Title Banner & Toad/Princess Sprites Ready

`M3` (`T03`) 已完成 `NESPaletteAndFont.swift` 与 `SMBTitleAndEndingArt.swift` 的 1:1 像素真值重塑并通过静态核验（`M3_T03.md` = `READY_FOR_BUILD_ROUND_1`）。供 `T05` (`M5`) 与 `T06` (`M6`) 直接调用的零破坏接口汇总如下：

1. **`SMBTitleAndEndingArt.titleLogoBanner() -> PixelSprite`**：
   - 已从 `mw_SMB_Title_Screen.png` (`x=40..215, y=32..119`) 100% 逐像素无损提取（严格 `176×88`、3 色 `#FCBCB0` / `#C84C0C` / `#000000` + 透明角，含 `MARIO BROS.` 句号 `.` 与四角铆钉）。
   - 请 `T06` 在 `renderTitleScreen` 中直接绘制于 **`(x: 40, y: 32)`**。
2. **`NESBitmapFont.hudCoinIcon(frame: Int, theme: LevelTheme) -> PixelSprite`**（同时保留单参数 `hudCoinIcon(frame: Int)` 100% 兼容）：
   - `T06` 在 `drawHUD` 中可传入 `theme: snapshot.theme`（标题屏传 `.overworld`，黑屏过渡页传 `.castle` 或 `.underground`），自动按地上（黑+砖红暗边）、地下（青蓝 `#008088` + 深蓝 `#004058` 暗边）、城堡/夜晚（石灰+砖红暗边）切换原版 3 色立体边缘，彻底解决黑底 HUD 金币右边缘隐形问题！
3. **`SMBTitleAndEndingArt.toadRetainerSprite()` & `SMBTitleAndEndingArt.princessPeachSprite()`**：
   - `16×24` 严格 3 色原版精灵（其中 Toad 直接从 `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png` 逐像素提取：红马甲 `#D82800` + 白帽 `#FCFCFC` + 橘肤 `#FCA044`），`T05` 或 `T06` 可直接复用或对照。
4. **`NESBitmapFont` 全套 8x8 CHR-ROM 字模**：
   - 已全部替换为 `TICKET_T03_T06` 指定的 7px 饱满 2px 粗干任天堂原版十六进制表（无斜杠 `0`、平顶 `3`、2px 厚 `-`、5x5 1px 斜叉 `×`、原版 `!` 与 `©`）。
