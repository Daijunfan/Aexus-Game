# T04 Audit Report — `Sources/MarioSprites/MarioSpriteAtlas.swift` (Member M4)

## 一、原版实机与反汇编真值基准（Ground Truth）

1. **1985 NROM-256 CHR-ROM Pattern Table 0 (`$00..$9F`) + `smbdis.asm` `PlayerGraphicsTable` (`$EE17..$EEE8`)**：
   - 原版马里奥精灵严格使用 NES 2C02 硬件 2bpp 精灵平面：每个精灵仅含 **透明色 (`.`) + 3 个不透明色索引 (`1='R'`, `2='S'`, `3='B'`)**。
   - **索引 1 (`R`)**：帽子主体、背带裤主体。
   - **索引 2 (`S`)**：面部/手部肤色、大马里奥帽徽（Cap Patch）、背带裤两颗扣子。
   - **索引 3 (`B`)**：鬓角头发、胡子、眼睛、内衬长袖衫、皮靴。
2. **硬件调色板真值 (`PlayerColors` `$85D7..$85E2` & `CyclePlayerPalette` `$B288` / `GroundPaletteData` `$8CDB..$8CEA`)**：
   - **普通小/大马里奥 (`$85D7: $22, $16, $27, $18`)**：`R = $16 (#D82800 marioRed)`，`S = $27 (#FCA044 marioSkin)`，`B = $18 (#887000 marioBrown)`。
   - **火焰马里奥 (`$85DF: $22, $37, $27, $16`)**：**100% 纯硬件 PPU 调色板置换，像素网格与大马里奥完全同构**——`R = $37 (#FCE0A8 fireCream 奶米白帽与背带裤)`，`S = $27 (#FCA044 肤色与扣子)`，`B = $16 (#D82800 鲜红内衬衫/头发/胡子/战靴)`（与 `ref/mw_SMB_Fire_Mario_Sprite.png`、`mw_SMB_Fire_Mario_Jumping.png`、`mw_SMB_Fire_Mario_Ducking.png` 逐像素吻合）。
   - **无敌星 4 相闪烁 (`CyclePlayerPalette` `$B288`)**：每帧/双帧循环切换 OAM 精灵子调色板 `0..3`（火焰奶白红 / 翠绿纯白橙 / 鲜红纯白橙 / 纯黑浅桃砖红），绝无任何现代青蓝色臆造色。

## 二、旧版 `MarioSpriteAtlas.swift` 揪出的全部失真硬伤

1. **火焰马里奥 `mapSuperGridToFire` 暴力按行切分 Hack 导致配色大面积穿帮（原第 44–58 行）**：
   - 旧实现未采用 2bpp 硬件色盘置换，而是手写 `rowIndex >= 11 && rowIndex <= 27` 把 `'B'` 换成红、把 `'R'` 换成 `#FCFCFC` 纯白，不仅把 `$37 (#FCE0A8)` 暖米白错刷成刺眼纯白，更导致 `crouch`（下蹲高度下移）、`dead`（死亡居中）、`transforming`（变身 24px）以及靴子/帽檐行号偏移处的红白区域彻底串色颠倒。
2. **无敌星调色板伪造（原第 61–66 行）**：
   - 第 3 相使用了原版精灵表根本不存在的 `undergroundTeal` / `cloudCyan` 青蓝色，违背 1985 `GroundPaletteData` OAM 循环。
3. **小马里奥 (`16x16`) 全套手工臆造，五官与脚底/抓杆坐标全面失真**：
   - **五官缺失经典大鼻子**：旧版第 74–75 行 `...BSBSSSBS.....` 右侧鼻子被削平 3 像素（原版 CHR `$37` 为 `...BSBSSSBSSS...` / `...BSBBSSSBSSS..`）。
   - **步行第 3 帧 (`walk3`) 脚底悬空 1 像素**：旧版第 142 行最底行 `row 15` 全透明，导致小马里奥每迈三步就离地浮空 1px（原版 `$3B/$3C` 底行 `.....BBBB.......` 严丝合缝踩地）。
   - **抓旗杆/爬藤蔓 (`climb1`/`climb2`) 脱手悬空 4 像素**：旧版把身体画在中间，手脚最右仅到 `col 11`；而物理层 `mario.x = flagCol * 16 - 6` 使旗杆中心落在精灵局部 `col 13..14`，导致旧版马里奥抓旗下滑与底部翻身时手脚悬在半空。原版 CHR `$90..$93` 手脚紧贴 `col 13..15`，正向（左侧下滑 `x = flagCol*16 - 6`）与水平翻转（底部右侧停顿 `x = flagCol*16 + 6, facing = .left`）均精准扣住旗杆！
4. **大马里奥 / 火焰马里奥 (`16x32`) 比例臃肿且多姿态严重走形**：
   - **缺失帽徽 (`Cap Emblem`)**：原版 CHR `$01` / `$09` 在帽檐上方明确绘有肤色 `'S'` 帽徽，旧版全数漏画，头顶扁平呆板。
   - **急刹 (`skid`) 朝向与物理引擎反相**：`MarioPhysicsAndWorld` 在向右冲刺按左键急刹时保持 `facing = .right`（`NESFrameRenderer` 不翻转），必须将 CHR `$3D..$40` / `$18..$1F` 预镜像，使制动靴向前蹬在右侧（`col 9..15`）、头部扭向左侧（`col 0..8`）。
   - **跳跃 (`jump`) 脚底悬空 5 行、下蹲 (`crouch`) 高度错为 24px**：原版大马里奥跳跃 `$20..$27` 满幅 32px 高（左靴尖直抵 `row 31`），原版下蹲 `$08,$09,$58,$59,$5A` 为 `16x22` 像素紧贴底边 `rows 10..31`。
   - **死亡 (`dead`) 与变身帧 (`transforming`) 臆造**：原版无论大小马里奥死亡均使用 `$9E,$9E(H),$9F,$9F(H)` 16x16 经典仰面双手双脚朝天帧；变身过渡帧 (`$00,$01,$4C,$4D,$4E,$4E(H)`) 为 16x24 经典半蹲成长帧（100% 匹配 `mw_SMBMarioGrowing.png`）。

## 三、本轮 T04 重塑方案

1. 从 1985 NROM-256 原版 CHR-ROM Pattern Table 0 (`$00..$9F`) 按 `PlayerGraphicsTable` (`$EE17..$EEE8`)、`SwimKickTileNum` (`$EEE7`) 与 `ChkForPlayerAttrib` (`$F0E9`) **1:1 逐比特重建全部 15 个姿态 × 小/大两套网格（共 30 组零妥协 CHR 矩阵）**。
2. 彻底废除 `mapSuperGridToFire`，改用 100% 原版硬件 PPU 调色板映射（`normalPalette`、`firePalette` 与 4 相 `starPalettes`），静态预烘焙为常量 `[PixelSprite]` 数组，运行时 `O(1)` 零堆分配。
3. 完整保留 `public enum MarioSpriteAtlas` 与 `public static func sprite(form: MarioForm, pose: MarioPose, starPhase: Int?) -> PixelSprite` 签名，100% 通过 Swift 6 严格并发与 `ManagerEndToEndAuditTests.verifyDetailedPixelSprites` 校验。
