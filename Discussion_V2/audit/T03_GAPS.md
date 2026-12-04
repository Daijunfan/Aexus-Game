# T03 深度自查差距清单（NES 2C02 调色板、8x8 CHR-ROM 字库与 1985 标题/结局像素艺术）

- **认领成员**：`M3`
- **负责赛道**：`T03`
- **独占文件**：
  1. `Sources/MarioSprites/NESPaletteAndFont.swift`
  2. `Sources/MarioSprites/SMBTitleAndEndingArt.swift`
- **对标真图**：`Discussion_V2/ref/mw_SMB_Title_Screen.png`、`mw_SMB_NES_World_1-1_Screenshot.png`、`mw_SMB-World1-2-UndergroundJump.png`、`mw_SMB_Warpzone.png`、`mw_Mushroom_Retainer_SMB1_W1-4_rescued.png`、`mw_SMB_W1-4_Fake_Bowser_Screenshot.png`

---

## 一、自主挖出的核心不还原硬伤（共 7 大项）

### 1. 【严重山寨感】8x8 字库误用 IBM PC CGA/BIOS 字体而非 1985 任天堂 NES CHR-ROM 字库（`NESPaletteAndFont.swift:194-264`）
- **现状缺陷**：
  - 数字 `0` 使用了带内部斜杠的 IBM DOS 字形 `[0x3C, 0x66, 0x6E, 0x76, 0x66, 0x66, 0x3C, 0x00]`，导致顶部 HUD 的 `000000`、`×00` 与标题页 `TOP- 000000` 一眼假。
  - 字母 `M` (`0x63...`)、`W` (`0x63...`) 使用了 1px 细竖腿且占用了第 7 列（bit 0 = 1），导致 `MARIO`、`WORLD`、`TIME` 字重发虚且字符间距粘连不均；其余大部分字母仅 6px 宽（列 1..6），与原版 7x7 饱满 2px 粗干体（列 0..6，列 7 固定留空 1px 字距）完全不符。
  - 数字 `3` 使用了圆顶 `0x3C, 0x66`，而非原版标志性的平顶折角 `3` (`[0x7E, 0x0C, 0x18, 0x3C, 0x06, 0xC6, 0x7C, 0x00]`)。
  - 连字符 `-` (`1-1`、`TOP-`) 仅 1px 薄横线 `[..., 0x7E, 0x00, ...]`，原版 CHR `$28` 为饱满 2px 厚横线 `[0x00, 0x00, 0x00, 0x7E, 0x7E, 0x00, 0x00, 0x00]`。
  - 乘号 `×` (`×00`、过渡页 `× 3`) 画成了臃肿的 6x5 粗叉且纵向偏高 1px，原版 CHR `$29` 为精致的 5x5 单像素对角叉 `[0x00, 0x00, 0x44, 0x28, 0x10, 0x28, 0x44, 0x00]`，底边与数字基线第 6 行严丝合缝对齐。
  - 感叹号 `!` (`WARP ZONE!`、`THANK YOU MARIO!`) 底点偏上，原版 CHR `$2B` 为 `[0x18, 0x3C, 0x3C, 0x3C, 0x18, 0x18, 0x00, 0x18]`。
- **修复方案**：直接从 `Discussion_V2/ref/` 原版 256x240 截图中逐位提取全部 `0-9`、`A-Z`、`-`、`×`、`!`、`©` 的真实 CHR-ROM 8x8 位图写入 `NESBitmapFont`。

### 2. 【严重失真】`SMBTitleAndEndingArt.titleLogoBanner()` 手绘山寨字形、缺句号 `.`、混入非法颜色且未被渲染器调用（`SMBTitleAndEndingArt.swift:144-233`）
- **现状缺陷**：
  - 原 `titleBannerRows` 为手工拼凑：右侧留出 5px 假阴影导致牌匾缩水，`SUPER` 仅 16px 高，`MARIO BROS` 竖画瘦弱，且**漏掉了 `BROS.` 末尾标志性的句号 `.`**！
  - 混入了 `#FCFCFC` 纯白与 `#7C2400` 暗红等 5 种颜色，违反 NES 背景子调色板严格 3 色硬件约束（原版木牌仅由 `#FCBCB0` 浅桃高光、`#C84C0C` 砖红底、`#000000` 纯黑阴影 3 色构成）。
  - 同时发现 `T06`（`NESFrameRenderer.swift:367, 1317`）另起炉灶写了私有的 `titleSignboardSprite`（`176x80` 贴在 `y=36`），也并非原版 `176x88`（`x=40..215, y=32..119`，Nametable 行 4..14）。
- **修复方案**：直接从 `mw_SMB_Title_Screen.png` (`x=40..215, y=32..119`) 1:1 无损提取 1985 任天堂原版 `176x88` 标题大牌全部 `15,488` 像素，严格锁定 3 色硬件调色板，并向 `T06` 发送协同单切换至 `SMBTitleAndEndingArt.titleLogoBanner()`（绘制于 `x=40, y=32`）。

### 3. 【像素违和】HUD 闪烁小金币 `hudCoinIcon` 形状歪斜、混用 4 色且在地下/城堡黑底下边缘隐形（`NESPaletteAndFont.swift:286-318`）
- **现状缺陷**：
  - 现有 `hudCoinFrames` 使用了白、金、铜、黑 4 种不透明色（违反 2C02 3 色铁律），底部 `...KKK..` 歪向右侧，且在纯黑背景（`underground`、`castle`、黑屏过渡页）下右侧与底部 `#000000` 描边彻底消失。
- **修复方案**：对照 `mw_SMB_Title_Screen.png` 与 `mw_SMB-World1-2-UndergroundJump.png` 的 `(tx=11, ty=3)` 原版瓦片，重绘精确 8x8 金币矩阵，并提供 `hudCoinIcon(frame:theme:)`（默认 `.overworld` 保持零破坏兼容）：地上用黑+砖红立体暗边，地下用深海军蓝 `#004058` + 青蓝 `#008088` 暗边，城堡/夜晚用石灰暗边，确保黑底下依然立体分明！

### 4. 【闪烁节奏失真】问号砖与 HUD 金币闪烁周期过于急促（`NESPaletteAndFont.swift:166-175`）
- **现状缺陷**：原实现每 8 帧等长切换（`32` 帧一轮，亮金仅停 8 帧），视觉上像急促频闪灯；原版 `smbdis.asm` 在亮金色停留时间显著长于暗部过渡，且需与 `NESFrameRenderer` 的 64 帧缓存分桶 `(frame / 4) % 16` 严格整除对齐。
- **修复方案**：升级为无缓存别名的 64 帧呼吸周期（40 帧亮金 `#FCA044` -> 8 帧暖橙 `#E45C10` -> 8 帧暗铜 `#AC7C00` -> 8 帧暖橙 `#E45C10`），同时 100% 满足单元测试 `0..<96` 三色覆盖断言。

### 5. 【标题页蘑菇光标失真】`cursorMushroom()` 菌柄画成三道竖条纹且混用 4 色（`NESPaletteAndFont.swift:348-366`）
- **现状缺陷**：第 6 行写成 `.BSBSBS.` 像条形码，且混用红、白、肤、棕 4 色。
- **修复方案**：对照 `mw_SMB_Title_Screen.png` `(tx=9, ty=18)` 原版 CHR `$CE` 瓦片，1:1 还原经典三色圆顶红褐伞盖 + 浅桃菌柄 + 黑边轮廓蘑菇光标。

### 6. 【地下与结局调色板偏差】2C02 地下青砖色值与奇诺比奥/公主原版结局素材缺失（`NESPaletteAndFont.swift:112-121`、`SMBTitleAndEndingArt.swift`）
- **现状缺陷**：
  - `undergroundTeal` / `undergroundCyan` 未严格对齐 2C02 `$1C` (`#008088`) 与 `$3C` (`#9CFCFC`)，且缺少按 `LevelTheme` 查询 2C02 标准 3 色背景子调色板的结构化接口。
  - `SMBTitleAndEndingArt` 缺少 1985 原版救援结局的奇诺比奥（Mushroom Retainer，原版为红马甲+白帽红点+橘肤 3 色，绝非现代蓝马甲！）与碧奇公主（Princess Toadstool `16x24` 3 色精灵）权威像素图。
- **修复方案**：校准全部 2C02 扩展色值（100% 保留单元测试锁定的 11 个核心色值常量不变），新增 `SubPalette3` 主题调色板查询接口，并从 `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png` 1:1 提取 `16x24` 奇诺比奥精灵与原版 `16x24` 公主精灵、3 帧 3 色烟花精灵及精修版 `AppIcon` 像素画。

### 7. 【跨赛道关键实证同步（供 T05 / T06 对齐）】
- 经对 `mw_SMB_Title_Screen.png` 逐像素测量：
  - 标题大牌 `176x88` 精确坐标为 `(x: 40, y: 32)`（即列 5..26，行 4..14）；
  - `©1985 NINTENDO` 精确坐标为 `(x: 104, y: 120)`，颜色为 `NESPalette.brickHighlight` (`#FCBCB0`)；
  - 蘑菇光标在 `(x: 72, y: 144 / 160)`，菜单文字在 `(x: 88, y: 144 / 160)`；
  - **`TOP- 000000` 原版精确 X 坐标为 `x = 96`（列 12，行 23 `y = 184`）**，而非 `x = 88`！
