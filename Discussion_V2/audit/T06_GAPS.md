# T06 (`NESFrameRenderer.swift`: 256×240 帧合成、32×30 Nametable HUD、场景图层与去山寨 UI) 深度找茬报告 — Member M6

审计文件：`Sources/MarioSprites/NESFrameRenderer.swift`
对标基准：`Discussion_V2/ref/` 原版 1985 NES 256×240 实机真图（`ref_nes_w1_1_wikimedia.png`、`ref_nes_gameplay_wikimedia.png`、`ref_nes_w1_1_fullmap.png`、`mw_SMB_NES_World_2-2_Screenshot.png`、`mw_Mushroom_Retainer_SMB1_W1-4_rescued.png`、`mw_SMBPlatform.png`、`mw_SMB_Coin_Heaven_Lift.png`、`mw_SMBMarioGrowing.png`、`mw_SMB_Warpzone.png`）与 `Discussion_V2/snapshots/baseline/*.png`。

共自主挖出 **11 项破坏 1985 红白机原版质感的硬伤与像素级偏差**：

---

### 1. 标题画面招牌错用简陋自绘字模且纵向坐标偏下 4px（`lines 366-382, 1317-1782`）
- **问题**：`renderTitleScreen` 未使用 `SMBTitleAndEndingArt.titleLogoBanner()`（176×88 精细像素牌匾），而是画了一个自建的 `179×83` 简陋方块字 `titleSignboardSprite`，导致第二行 `"MARIO BROS."` 右侧留出 18px 空旷砖红板，且放置在 `y = 36`（非 8×8 Nametable 行对齐）；同时 `"TOP- 000000"` 放在 `x = 88, y = 184` 与原版 `col 12, row 22 (x = 96)` 存在列偏移。
- **修复**：统一接入 `SMBTitleAndEndingArt.titleLogoBanner()` 并严格按 1985 Nametable `col 5, row 4`（`x = 40, y = 32`，高度 `88px` 恰好落于 `y = 119`）绘制，紧接 `row 15 (x = 104, y = 120)` 绘制 `#FCBCB0` 色 `"©1985 NINTENDO"`；`1 PLAYER GAME`（`x = 88, y = 144`）、`2 PLAYER GAME`（`x = 88, y = 160`）、蘑菇光标（`x = 72`）、`TOP- 000000`（`x = 96, y = 176`）100% 落在 8×8 Nametable 整格坐标上。

### 2. 顶部 HUD 倒计时山寨粉红闪烁、符号字模失真与回退字库为 IBM BIOS 6px 字形（`lines 560-586, 1264-1313`）
- **问题**：
  1. `drawHUD` 在 `hurryUp == true` 时将右上角倒计时数字闪烁成粉肉色 `NESPalette.brickHighlight`（`lines 580-582`），而 1985 原版 PPU 背景调色板中 HUD 全程保持纯白 `#FCFCFC`，粉红闪烁属于典型模拟器魔改山寨感。
  2. 对照 `ref_nes_w1_1_wikimedia.png` 逐像素提取 `y = 16..31` 实机位图：原版 `col 11 (x = 88, y = 24)` 金币图标为 `8×8` 圆润立面硬币配右侧/底部 1px 纯黑投影与右下 `#C84C0C` 暗金折角；`col 12 (x = 96, y = 24)` 乘号 `×` 为纤细锐利的 1px 对角交叉（`[0x00, 0x00, 0x44, 0x28, 0x10, 0x28, 0x44, 0x00]`），而非臃肿的 2px 粗叉；连字符 `-`（`1-1` 与 `TOP-`）为 2px 厚横杠（`rows 3..4: 0x7E, 0x7E`）。
  3. `NESFrameRenderer.fallbackGlyphRows` 使用了 DOS/IBM 6px 窄体字模（如 `M=0x63`、`0` 带反斜杠），与任天堂 7px 街机字模不符。
- **修复**：移除 `hurryUp` 粉红变色保持纯白 `#FCFCFC`；按 `ref_nes_w1_1_wikimedia.png` 实机提取的精确像素重写 HUD 金币动画帧、1px 锐利乘号与 1985 任天堂 7px CHR-ROM 回退字库，四栏坐标严格锁定 `MARIO (24,16)`、`000000 (24,24)`、`[coin]×00 (88..119,24)`、`WORLD (144,16)`、`1-1 (152,24)`、`TIME (200,16)`、`400 (208,24)`。

### 3. 黑屏过渡页（`levelIntro` / `timeUp` / `gameOver`）未对齐 8×8 Nametable 网格且空格数偏差（`lines 391-425`）
- **问题**：
  1. `levelIntro` 输出 `"WORLD 1-1"`（单空格 9 字符，居中落在半格 `x = 92`），而 1985 原版为**双空格** `"WORLD  1-1"`（10 字符，严格对齐 `col 11, row 10 -> x = 88, y = 80`）。
  2. 小马里奥图标与 `×` 放在 `y = 113`（非 8px 整倍数）；`TIME UP`（`x = 100, y = 116`）与 `GAME OVER`（`x = 92, y = 116`）全部偏离 8×8 瓦片网格 4px；且 `timeUp` 屏原版不显示残余倒计时数字。
- **修复**：严格对齐 32×30 Nametable：`levelIntro` 绘制 `"WORLD  \(world)-\(stage)"` 于 `(x = 88, y = 80)`，小马里奥于 `(x = 96, y = 104)`，`×` 于 `(x = 120, y = 112)`，生命数于 `(x = 136, y = 112)`；`TIME UP` 对齐 `(x = 96, y = 120)`，`GAME OVER` 对齐 `(x = 88, y = 120)`，过渡黑屏统一隐藏右上角倒计时数字。

### 4. 水下关卡（World 2-2 / 7-2 / 8-4 水道）缺失顶部晴空带与真实白浪分界线（`lines 430-442, 615-625`）
- **问题**：对照 `Discussion_V2/ref/mw_SMB_NES_World_2-2_Screenshot.png` 逐行色值提取：1985 原版水下关顶部 HUD 区域 `y = 0..31`（前 4 行瓦片）背景为**地上晴空蓝 `#5C94FC`**（水面之上的空气层），`y = 32..39`（第 5 行瓦片）为白色起伏波浪分割线，波浪上方为 `#5C94FC`、波浪下方 `y = 33..239` 才是深海蓝 `#2038EC`！旧实现把整屏 `y = 0..239` 全涂成 `#2038EC` 只画了 2px 细线，水下画面一眼失真。
- **修复**：水下主题渲染时先铺设 `y = 0..31` 晴空蓝 `#5C94FC` 与 `y = 32..239` 深海蓝 `#2038EC`，并在 `y = 32..39` 按原版 8px 周期正弦/阶梯波峰绘制上晴空蓝、中 2px 纯白浪花 `#FCFCFC`、下深海蓝的动态海面分界层。

### 5. 暂停画面山寨全屏半透明压暗 + 236×194 巨框遮死画面（`lines 954-1031`，联动 `SYNC_T07_CAMERA_AND_PAUSE.md`）
- **问题**：`drawPauseOverlay` 将全屏所有像素乘以 `140/256` 产生大量非 2C02 脏暗色，并弹出 `236×194` 巨型框体把游戏画面遮死，完全破坏红白机暂停纯净感。
- **修复**：与 `T07` 精确联动：
  1. 当 `snapshot.pauseMenuItems.isEmpty`（玩家按 `Start/Return` 或 `P` 触发原版暂停）时，**100% 保持原汁原味的 1985 定格画面**（零压暗、零遮挡框、纯正 2C02 色值）！
  2. 当 `!snapshot.pauseMenuItems.isEmpty`（玩家按 `Esc/Tab` 呼出像素选项菜单或 CLI `--scene pause` 快照）时，取消全屏半透明压暗，改为居中绘制紧凑、严格对齐 8×8 瓦片的纯正红白机黑底双线像素窗口（`boxW = 184`，紧凑 11px 行距，顶部保留完整 HUD 与蓝天，四周保留清晰游戏场景，纯 2C02 调色板零脏色）。

### 6. 竞速幽灵残影（Ghost Shadow）青蓝半透明混色违和（`lines 500-513`）
- **问题**：当用户开启竞速残影时，`blitSpriteAlpha(..., coolTint: true)` 产生现代 RGB 半透明青蓝混合色，且与马里奥重合时污染主角像素。
- **修复**：仅在 `snapshot.ghostSample != nil` 且与当前马里奥错开距离时，采用经典红白机 PPU 棋盘格点阵抖动（`((x + y + frame) & 1) == 0` 纯色网点透明，100% 保持 2C02 原生硬件调色板零杂色）绘制低调残影，平时默认关闭（配合 T07 `ghostShadowEnabled = false`），彻底杜绝现代半透明违和感。

### 7. 移动升降平台桁架与云朵飞毯贴图失真（`lines 777-793, 1786-1804`）
- **问题**：对照 `mw_SMBPlatform.png`（48×8）与 `mw_SMB_Coin_Heaven_Lift.png`（48×8）：
  1. 原版升降台是由 `8×8` 圆角黑槽铆接橙红白立体钢梁（顶行纯白高光 `#FCFCFC`、次行 `#D82800`、中部 `#FCA044` 包裹 `4×3` 纯黑内槽配右侧暗红阴影），旧代码画成了大金刚式的斜交叉 `X` 铁架。
  2. `cloudRide` 飞毯原版为 `8px` 高的 6 朵白底金边小云台（`mw_SMB_Coin_Heaven_Lift.png`），旧代码画成了 `16px` 厚云砖。
- **修复**：1:1 按 `mw_SMBPlatform.png` 与 `mw_SMB_Coin_Heaven_Lift.png` 逐像素重绘 `girderSegmentSprite` 与 `cloudLiftSegmentSprite`（均为精准 8×8 单元无缝拼接），并精修平衡桥滑轮绳索像素细节。

### 8. 马里奥吃蘑菇/受伤缩水过渡帧粗糙拉伸 & 吃火花错误缩成小人（`lines 879-900`）
- **问题**：
  1. 变大/缩水中间态 `24px` 帧原本用 `verticalScaleNearest` 对 32px 大马里奥强行抽行压缩，导致五官眼睛断层变形。
  2. 当大马里奥吃火花变成火焰马里奥（`mario.form == .fire`）进入 `.transformFreeze` 时，旧代码 `step == 0` 竟然把大马里奥画成 16px 小马里奥跳变！原版吃火花是在 `16×32` 原尺寸下高速循环 4 套无敌星/火焰调色板！
- **修复**：对照 `mw_SMBMarioGrowing.png`（16×24）逐像素内嵌原版 `16×24` 成长中间帧精灵；小变大/大变小走原版 `16px ↔ 24px ↔ 32px` 经典抽动序列，大马里奥吃火花走 `16×32` 四色调色板闪烁序列。

### 9. 城堡救出奇诺比奥 / 公主结局文字排版未还原 1985 左对齐与行距（`lines 541-550`）
- **问题**：对照 `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png` 实机提取：
  - 第 1 行 `"THANK YOU MARIO!"` 位于 `col 8, row 10`（`x = 64, y = 80`）；
  - 第 2 行 `"BUT OUR PRINCESS IS IN"` 间隔 4 个瓦片行位于 `col 5, row 14`（`x = 40, y = 112`）；
  - 第 3 行 `"ANOTHER CASTLE!"` **与第 2 行左对齐**于 `col 5, row 16`（`x = 40, y = 128`），而非居中！旧代码把所有行全部居中挤在 `y = 72, 88, 104`。
- **修复**：按 1985 原版 Nametable 精确排版 `1-4..7-4` 奇诺比奥对话（`y = 80` 居中标题 + `x = 40, y = 112 / 128` 左对齐正文）与 `8-4` 碧奇公主通关寄语，全部严格锁定 8px 瓦片网格。

### 10. 旗杆三角旗压盖旗杆左边缘、进城堡黑门无前景门框遮挡、城堡升旗短杆悬空（`lines 448-453, 478-483, 515-518`）
- **问题**：
  1. 对照 `ref_nes_w1_1_fullmap.png` 实机提取，旗杆主杆位于 `flagpoleCol * 16 + 7..9`，旧代码 `fx = flagpoleCol * 16 - 8` 使 16px 宽三角旗最右列覆盖了旗杆第 7 列边框。
  2. 马里奥滑下旗杆走进终点城堡黑门（`castleCol + 2`）时，原版利用 PPU 背景优先级让马里奥走进黑门并被右侧城墙砖（`castleCol + 3..4`）自然遮挡步入城内，旧代码马里奥一直浮在城墙表面直到突兀消失。
  3. 胜利星旗升到 `y = 80` 时若城堡顶垛口有透明凹槽，旗杆下端需延伸进城垛内部避免视觉悬空；且烟花特效未复用 `SMBTitleAndEndingArt.fireworkSprite(stage:)`。
- **修复**：修正三角旗坐标为 `flagpoleCol * 16 - 9` 紧贴旗杆左侧不压杆；在 `flagpoleSequence` 步入城门阶段按原版 PPU 遮挡规则重绘门洞右侧城墙砖实现丝滑入城；补齐胜利星旗延长旗杆并统一调用 `SMBTitleAndEndingArt.fireworkSprite`。

### 11. 飘字微缩数字缺失 `3/6/7/9` 变 `0` & `AppIcon` 存在非 2C02 渐变条与半透明黑影（`lines 178-296, 1250-1262`）
- **问题**：
  1. `microGlyph(for:)` 漏掉了字符 `"3"`、`"6"`、`"7"`、`"9"`，落入 `default` 全部被画成 `"0"`！
  2. `renderAppIcon` 顶部画了非 2C02 渐变浅蓝条 `#74ACFC`、给跳跃马里奥加了半透明灰黑投影且小马里奥精灵混入黑色像素（违背 3 色精灵规范）、底部地面用了普通砖墙而非 1985 经典非对称裂纹鹅卵石地面 + 绿水管元素。
- **修复**：补全 `0-9` 全部紧凑高辨识度 NES 飘字字模（纯净白字配 1px 清晰轮廓防亮背景撞色）；重塑 `renderAppIcon(size:)` 64×64 核心画布为 100% 纯正 2C02 配色 World 1-1 微缩实景（`#5C94FC` 晴空、笑脸白云、带眼青山、裂纹鹅卵石地面、立体绿水管口、金色铆钉问号砖、跃出旋转金币与严格 3 色跳跃小马里奥），外覆 4×4 超采样圆润 macOS 超椭圆遮罩。
