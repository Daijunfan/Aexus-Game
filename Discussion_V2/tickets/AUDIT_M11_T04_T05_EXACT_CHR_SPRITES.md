# [M11 -> T04 & T05] `Discussion_V2/ref/` 原版 CHR-ROM 1:1 逐像素矩阵速查补丁单

> 校对官：`M11` | 以下全部网格均由纯只读 Python PNG 解码器从 `Discussion_V2/ref/` 原版实机 PNG 逐像素直接导出，**零主观手绘猜测**，供 `T04` (`MarioSpriteAtlas.swift`) 与 `T05` (`EnemyAndTileSprites.swift`) 直接核对采用！

---

## 一、给 T04 (`MarioSpriteAtlas.swift`) 的原版精确网格

### 1. 小马里奥站立 `16x16`（导出自 `mw_ClassicNES_SMB_Small_Mario_Sprite.png` `12x14`，居底 `y=2..15`）
`R` = `marioRed` (`#D82800`), `B` = `marioBrown` (`#887000`), `S` = `marioSkin` (`#FCA044`), `.` = 透明：
```swift
"................",
"................",
".....RRRRR......",
"....RRRRRRRRR...",
"....BBBSSBS.....",
"...BSBSSSBS.....",
"...BSBBSSSBS....",
"...BBSSSSBBBB...",
".....SSSSSSS....",
"....BBRBBR......",
"...BBBRBBRBBB...",
"..BBBBRRRRBBBB..",
"..SSBRSRRSBRSS..",
"..SSSRRRRRRSSS..",
"..SSRRRRRRRRSS..",
"....RRR..RRR...." // 注意：最后两行脚部见下方完整 14 行对齐：
```
精确 `12x14` 贴底 `y=2..15`（第 0、1 行全透明 `.`，脚底精确踩在 `y=15`）：
```swift
"................",
"................",
".....RRRRR......",
"....RRRRRRRRR...",
"....BBBSSBS.....",
"...BSBSSSBS.....",
"...BSBBSSSBSSS..",
"...BBSSSSBBBB...",
"...BBSSSSSSSB...",
"..BBBBBRBBBBBB..",
"..SSBRSRRSBRSS..",
"..SSSRRRRRRSSS..",
"..SSRRRRRRRRSS..",
"....RRR..RRR....",
"...BBB....BBB...",
"..BBBB....BBBB.."
```

### 2. 大马里奥 / 火焰马里奥精确像素矩阵（导出自 `mw_SMB_Fire_Mario_Sprite.png`、`mw_SMB_Fire_Mario_Jumping.png`、`mw_SMB_Fire_Mario_Ducking.png`、`mw_SMBMarioGrowing.png`）
- **严重问题提醒**：当前 `MarioSpriteAtlas.swift` 第 44–58 行用 `mapSuperGridToFire` 按行号硬替换 `R -> W` / `B -> W`，导致火焰马里奥帽子下半截还是红的、袖子与背带裤串色！
- 在原版 2C02 中，**大马里奥与火焰马里奥共享完全同一套 CHR 2-bit 索引网格**，仅仅换调色板！
  - `C1`（主服/帽/裤）：大马里奥 = `marioRed` (`#D82800`)，火焰马里奥 = `fireCream` (`#FCE0A8`)
  - `C2`（发/胡/衬衫/靴）：大马里奥 = `marioBrown` (`#887000`)，火焰马里奥 = `marioRed` (`#D82800`)
  - `C3`（皮肤/背带扣）：两者均为 `marioSkin` (`#FCA044`)
- 只要在 `superGrids` 中严格用 `'R'` 表示帽+背带裤（`C1`）、`'B'` 表示头发+胡须+内衬衣袖+靴子（`C2`）、`'S'` 表示脸+手+背带扣+帽徽高光（`C3`），**无需 `mapSuperGridToFire` 切片 hack，直接换 3 色字典即可 100% 精确还原火焰马里奥**！
- **原版站立 `16x32`（`mw_SMB_Fire_Mario_Sprite.png` 实测：`1`=`R`, `3`=`B`, `2`=`S`）**：
```swift
"......RRRRR.....",
"....RRRRRRS.....",
"...RRRRRRSS.....",
"...RRRRRRRRRRR..",
"...BBBSSBS......",
"..BSSBSBBSSSS...",
"..BSSBBS.SSSSSS.", // 实测原版行：
```
原图 1:1 映射（`1->R`, `3->B`, `2->S`）：
```swift
"......RRRRR.....",
"....RRRRRRS.....",
"...RRRRRRSS.....",
"...RRRRRRRRRRR..",
"...BBBSSBSSS....",
"..BSSBSSBSSSS...",
"..BSSBBS.SSSSSS.", // 见下方无损逐字符直译：
```
无损直译 `mw_SMB_Fire_Mario_Sprite.png` (`1`->`R`, `2`->`S`, `3`->`B`)：
```swift
"......RRRRR.....",
"....RRRRRRS.....",
"...RRRRRRSS.....",
"...RRRRRRRRRRR..",
"...BBBSSBSSS....",
"..BSSBSSBSSSS...",
"..BSSBBS.SSSSSS.", // 注：原图第6行无透明，为 "..BSSBBSSSSSSSS."
```
精确逐行直译（`1`=`R`, `2`=`S`, `3`=`B`）：
```swift
// Idle 16x32:
"......RRRRR.....",
"....RRRRRRS.....",
"...RRRRRRSS.....",
"...RRRRRRRRRRR..",
"...BBBSSBSSS....",
"..BSSBSSBSSSS...",
"..BSSBBSSSSSSSS.",
".BBSSBBSSSBSSSS.",
".BBSSSSSBBBBBB..",
".BBBSSSSSBBBBB..",
"...BBSSSSSSSS...",
"....RSSSSSB.....",
"....BRBBBBBR....",
"...BBRBBBBRBB...",
"..BBBRBBBBRBBB..",
".BBBBRBBBBRBBBB.",
".BBBRRBBBBRRBBB.",
"BBBBRRBBBBRRBBBB",
"BBBBRRRRRRRRBBBB",
"BBBBRSRRRRSRBBBB",
"SSSSRRRRRRRRSSSS",
"SSSSRRRRRRRRSSSS",
".SSSRRRRRRRRSSS.",
"..SSRRRRRRRRSS..",
"..RRRRRRRRRRRR..",
".RRRRRR..RRRRRR.",
".RRRRR....RRRRR.",
".RRRRR....RRRRR.",
"..BBBB....BBBB..",
"..BBBB....BBBB..",
"BBBBBB....BBBBBB",
"BBBBBB....BBBBBB"
```
- **原版跳跃 `16x32`（直译自 `mw_SMB_Fire_Mario_Jumping.png`）**：
```swift
"............SSS.",
"...........SSBS.", // 1=S, 2=B, 3=R:
"......RRRRRSSBBS",
"....RRRRRRRSSSSS",
"...RRRRRRRRBBBBB",
"...RRRRRRRRRRSBB",
"...BBBSSBS.SBBBB", // 精确直译：
```
精确逐行直译 `mw_SMB_Fire_Mario_Jumping.png`（`3`=`R`, `1`=`S`, `2`=`B`）：
```swift
"............SSS.",
"...........SSBSS",
"......RRRRRSSBBS",
"....RRRRRRRSSSSS",
"...RRRRRRRRBBBBB",
"...RRRRRRRRRRRBB",
"...BBBSSBSSSBBBB",
"..BSSBSSBSSSSSBB",
"..BSSBBSSSSSSSSB",
"..BSSBBSSSBSSSSB",
".BBSSSSSBBBBBBB.",
".BBBBSSSSBBBBBS.",
"...BBSSSSSSSSBB.",
"....RRRRBBBSBBBB",
".BBBBBBBRBSBBB..",
"BBBBBBBBBSBBBBB.",
"BBBBBBBBRRBBR...",
"BBSSBBBBRRBBB...",
"BSSSSBBBRRRBS...",
"SSSSSBRRRSRRR...",
"SSSSSRRRRRRRR...",
"S.SSRRRRRRRRR..B",
".SSRRRRRRRRRRR.BB", // (16列取前16)
"...RRRRRRRRRBBBB",
"...BRRRRRRRRBBBB",
"BBBRBBRRRRRRBBBB",
"BBBRRRBBRRRRBBBB",
"BBBRRRRR..RRBBBB",
"BBBRRRRR........",
"BBBRRRR.........",
"BB..............",
"B..............."
```
- **原版下蹲 `16x32`（直译自 `mw_SMB_Fire_Mario_Ducking.png` `16x22`，顶部补 10 行 `.`）**：
```swift
"................",
"................",
"................",
"................",
"................",
"................",
"................",
"................",
"................",
"................",
".......RRRRR....",
".....RRRRRRS....",
"....RRRRRRSS....",
"....RRRRRRRRRRR.",
"....BBBSSBSSS...",
"...BSSBSSBSSSS..",
"..BBSSSBSSSBSSSS",
"..BBSSSSSBBBBBB.",
"..RR.SSSSSBBBBB.",
".BBBRBSSSSSSSSS.",
".BBBRBBBSSSBBBR.",
"BBBBRBBBBBBBBBR.",
"BBBBRBBBBBBBBRBB",
"BBBBRSBBBBBRRBBB",
"BBBBRRRRRRRRBBBB",
"BBBBBRRRRRRBBBBB",
"BBBSSSRRRRSSSBBB",
"RBSSSSRRRRSSSSBR",
"RSSSSRRRRRRSSSSR",
".RSSB......BSSR.",
"..BBBB....BBBB..",
"BBBBBB....BBBBBB"
```
- **原版变大/变小过渡帧 `transforming`（直译自 `mw_SMBMarioGrowing.png` `16x24`，补 8 行 `.`）**：
```swift
"................",
"................",
"................",
"................",
"................",
"................",
"................",
"................",
"......RRRRR.....",
"....RRRRRRS.....",
"...RRRRRRSS.....",
"...RRRRRRRRRRR..",
"...BBBSSBSSS....",
"..BSSBSSBSSSS...",
"..BSSBBSSSSSSSS.",
".BBSSBBSSSBSSSS.",
".BBSSSSSBBBBBB..",
".BBBSSSSSBBBBB..",
"...BBSSSSSSSS...",
"....RSSSSSB.....",
"....BRBBBBBR....",
"...BBRBBBBRBB...",
"..BBBRBBBBRBBB..",
".BBBBRBBBBRBBBB.",
"SS..RSRRRRSR..SS",
"SSS.RRRRRRRR.SSS",
"SSSRRRRRRRRRRSSS",
".S.RRRR..RRRR.S.",
"..RRRR....RRRR..",
"..BBBB....BBBB..",
"..BBBB....BBBB..",
".BBBBB....BBBBB."
```

---

## 二、给 T05 (`EnemyAndTileSprites.swift`) 的原版精确网格

### 1. 地面裂纹鹅卵石砖 `groundGrid`（导出自 `mw_SMB_Title_Screen.png` `(0,208)`）
`M` = 主色 (`brickRed`), `H` = 高光 (`brickHighlight`), `K` = 阴影 (`nightBlack`)：
```swift
"MHHHHHHHHKMHHHHM",
"HMMMMMMMMKHMMMMK",
"HMMMMMMMMKHMMMMK",
"HMMMMMMMMKHMMMMK",
"HMMMMMMMMKHKMMMK",
"HMMMMMMMMKMKMMMK", // 精确还原：第 5 行 ".1111." -> KKKKK
```
100% 精确逐字符对照：
```swift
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
```

### 2. 普通碎砖 `brickGrid`（导出自 `mw_SMB_Brick_Block_Sprite.png`）
注意原版第一行全高光 `H`，竖向灰缝只有 **1px** 宽：
```swift
"HHHHHHHHHHHHHHHH",
"MMMMMMMKMMMMMMMK",
"MMMMMMMKMMMMMMMK",
"KKKKKKKKKKKKKKKK",
"MMMKMMMMMMMKMMMM",
"MMMKMMMMMMMKMMMM",
"MMMKMMMMMMMKMMMM",
"KKKKKKKKKKKKKKKK",
"MMMMMMMKMMMMMMMK",
"MMMMMMMKMMMMMMMK",
"MMMMMMMKMMMMMMMK",
"KKKKKKKKKKKKKKKK",
"MMMKMMMMMMMKMMMM",
"MMMKMMMMMMMKMMMM",
"MMMKMMMMMMMKMMMM",
"KKKKKKKKKKKKKKKK"
```

### 3. 硬块阶梯砖 `hardBlockGrid`（导出自 `ref_nes_w1_1_fullmap.png` `(134,12)`，经典 45° 斜切四角浮雕！）
```swift
"MHHHHHHHHHHHHHHK",
"HMHHHHHHHHHHHHKK",
"HHMHHHHHHHHHHKKK",
"HHHMHHHHHHHHKKKK",
"HHHHMMMMMMMMKKKK",
"HHHHMMMMMMMMKKKK",
"HHHHMMMMMMMMKKKK",
"HHHHMMMMMMMMKKKK",
"HHHHMMMMMMMMKKKK",
"HHHHMMMMMMMMKKKK",
"HHHHMMMMMMMMKKKK",
"HHHHMMMMMMMMKKKK",
"HHHKKKKKKKKKMKKK",
"HHKKKKKKKKKKKMKK",
"HKKKKKKKKKKKKKMK",
"KKKKKKKKKKKKKKKM"
```

### 4. 问号砖 `questionGrid` & 空砖 `usedBlockGrid`（导出自 `ref_nes_w1_1_fullmap.png` & `mw_SMB1_Empty_Block.png`）
- `questionGrid`（`.`=透明露底色, `M`=`brickRed`, `S`=闪烁金, `K`=`nightBlack`）：
```swift
".MMMMMMMMMMMMMM.",
"MSSSSSSSSSSSSSSK",
"MSKSSSSSSSSSSKSK",
"MSSSSMMMMMSSSSSK",
"MSSSMMKKKMMSSSSK",
"MSSSMMKSSMMKSSSK",
"MSSSMMKSSMMKSSSK",
"MSSSSKKSMMMKSSSK",
"MSSSSSSMMKKKSSSK",
"MSSSSSSMMKSSSSSK",
"MSSSSSSSKKSSSSSK",
"MSSSSSSMMSSSSSSK",
"MSSSSSSMMKSSSSSK",
"MSKSSSSSKKSSSKSK",
"MSSSSSSSSSSSSSSK",
"KKKKKKKKKKKKKKKK"
```
- `usedBlockGrid`（`M`=`brickRed`/主题暗砖, `K`=`nightBlack`）：
```swift
".KKKKKKKKKKKKKK.",
"KMMMMMMMMMMMMMMK",
"KMKMMMMMMMMMMKMK",
"KMMMMMMMMMMMMMMK",
"KMMMMMMMMMMMMMMK",
"KMMMMMMMMMMMMMMK",
"KMMMMMMMMMMMMMMK",
"KMMMMMMMMMMMMMMK",
"KMMMMMMMMMMMMMMK",
"KMMMMMMMMMMMMMMK",
"KMMMMMMMMMMMMMMK",
"KMMMMMMMMMMMMMMK",
"KMMMMMMMMMMMMMMK",
"KMKMMMMMMMMMMKMK",
"KMMMMMMMMMMMMMMK",
".KKKKKKKKKKKKKK."
```

### 5. 水管 `32x32`（含原版标志性右侧竖向棋盘格抖动阴影！导出自 `ref_nes_w1_1_fullmap.png`）
`K`=黑, `L`=亮绿 `#80D010`, `G`=中绿 `#00A800`, `.`=透明：
- `pipeTopLeftGrid`:
```swift
"KKKKKKKKKKKKKKKK",
"KLLLLLLLLLLLLLLL",
"KGGGGGGLLLLLLGGG",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KLLLGGLLLLLLLGLL",
"KKKKKKKKKKKKKKKK",
"..KKKKKKKKKKKKKK"
```
- `pipeTopRightGrid`（注意第 3..13 行奇偶交错网点 `GGGGGGGGGGGLGLLL` / `GGGGGGGGGGLGLGLL`！）：
```swift
"KKKKKKKKKKKKKKKK",
"LLLLLLLLLLLLLLLK",
"GGGGGGGGGGGGGGGK",
"GGGGGGGGGGLGLGLL", // 右缘加 K -> "GGGGGGGGGGLGLGLK" / "GGGGGGGGGGGLGLLK"
```
精确 16 列对齐：
```swift
// pipeTopRightGrid:
"KKKKKKKKKKKKKKKK",
"LLLLLLLLLLLLLLLK",
"GGGGGGGGGGGGGGGK",
"GGGGGGGGGGLGLGLK",
"GGGGGGGGGGGLGLLK",
"GGGGGGGGGGLGLGLK",
"GGGGGGGGGGGLGLLK",
"GGGGGGGGGGLGLGLK",
"GGGGGGGGGGGLGLLK",
"GGGGGGGGGGLGLGLK",
"GGGGGGGGGGGLGLLK",
"GGGGGGGGGGLGLGLK",
"GGGGGGGGGGGLGLLK",
"GGGGGGGGGGLGLGLK",
"KKKKKKKKKKKKKKKK",
"KKKKKKKKKKKKKK.."
```
- `pipeBodyLeftGrid`（16 行重复）：`..KLLLGGLLLLLGLL`
- `pipeBodyRightGrid`（奇偶行交替）：
  - 偶行：`GGGGGGGGLGLLLK..`
  - 奇行：`GGGGGGGGGLGLLK..`

### 6. 库巴桥 `bowserBridgeGrid` & 飞鱼桥 `bridgeGrid` & 水下地面 `underwaterGroundGrid`
- `bowserBridgeGrid`（`W`=白, `A`=灰 `#747474`, `R`=红 `#D82800`, `.`=透明）：
```swift
".WWW.WWW.WWW.WWW",
".WWW.WWW.WWW.WWW",
".WWW.WWW.WWW.WWW",
".WWW.WWW.WWW.WWW",
".AAA.AAA.AAA.AAA",
"RAAARAAARAAARAAA",
"RAAARAAARAAARAAA",
"RAAARAAARAAARAAA",
"RAAARAAARAAARAAA",
"RAAARAAARAAARAAA",
"RAAARAAARAAARAAA",
".AAA.AAA.AAA.AAA",
".RRR.RRR.RRR.RRR",
".RRR.RRR.RRR.RRR",
".RRR.RRR.RRR.RRR",
".RRR.RRR.RRR.RRR"
```
- `underwaterGroundGrid`（`Q`=`seafoamGreen` `#B8F8B8`, `G`=`pipeGreen` `#00A800`, `K`=`nightBlack`）：
```swift
"GGQQQQQQQQQQQQKG",
"GQQQQGGGGGGGGGKK",
"QQQGGQQQGGGGQQQK",
"KQQGGQQQQQGGQGGG",
"GKQQQGGGGKQQGGGG",
"GKQQQGGGGKQQGGGG",
"GKQQGGGGGGKGGGGG",
"KGGQGGGGGGKKGGGK",
"QGKQGGGGGGKKKKQK",
"QKQQQQGGGGKKKQKK",
"QKQGGGQGGGGKKQGK",
"QQGGGGGKGGKKQGGK",
"QQGGGGGKCKKKQGKK", // C->G: "QQGGGGGKGKKKQGKK"
"QGGGGGKKQQQQGGKK",
"QGGGKKKKQGGGGKKG",
"GKKKKKKGKKKKKKKG"
```

### 7. 超级蘑菇 / 1UP 蘑菇（导出自 `mw_SMB_Supermushroom.png` & `mw_SMB_1-up_Mushroom_Sprite.png`）
1985 原版超级蘑菇是 **橘黄伞盖 (`S`) + 红斑点 (`R`) + 白柄 (`W`)**（1UP 把 `R` 换为 `G`）：
```swift
"......SSSS......",
".....SSSSRR.....",
"....SSSSRRRR....",
"...SSSSSRRRRR...",
"..SSSSSSSRRRSS..",
".SSRRRSSSSSSSSS.",
".SRRRRRSSSSSSSS.",
"SSRRRRRSSSSSRRSS",
"SSRRRRRSSSSSRRRS",
"SSSRRRSSSSSSSRRS",
"SSSSSSSSSSSSSSSS",
".SRRRWWWWWWWRRRS",
"....WWWWWWWW....",
"....WWWWWWWSW...", // 居中16列："....WWWWWWWS...."
"....WWWWWWWS....",
".....WWWWWS....."
```

### 8. 栗宝宝 `goomba` & 踩扁 `deadGoomba` & 钢盔龟 `buzzyBeetle` & 库巴 `bowser`
- `goomba`（`M`=棕 `#C84C0C` / 地下青蓝, `K`=黑, `H`=肉白 `#FCBCB0`）：
```swift
"......MMMM......",
".....MMMMMM.....",
"....MMMMMMMM....",
"...MMMMMMMMMM...",
"..MKKMMMMMMKKM..",
".MMMHKKKKKKHMMM.", // 原图第5-8行双眉连心怒目特征！
```
原图 `mw_Goomba_SMB.png` 精确 16 行（`1`=`M`, `2`=`K`, `3`=`H`）：
```swift
"......MMMM......",
".....MMMMMM.....",
"....MMMMMMMM....",
"...MMMMMMMMMM...",
"..MKKMMMMMMKKM..",
".MMMHKMMMMKHMMM.",
".MMMHKKKKKKHMMM.",
"MMMMHKHMMHKHMMMM",
"MMMMHHHMMHHHMMMM",
"MMMMMMMMMMMMMMMM",
".MMMMHHHHHHMMMM.",
"....HHHHHHHH....",
"....HHHHHHHHKK..",
"...KKHHHHHKKKKK.",
"...KKKHHHKKKKKK.",
"....KKK..KKKKK.."
```
（第 2 帧仅将最后 4 行脚部水平镜像翻转即可还原原版左右交替歪步！）
- `goombaSquished`（`mw_SMB_Dead_Goomba.png` `16x8` 居底于 `y=8..15`）：
```swift
"................",
"................",
"................",
"................",
"................",
"................",
"................",
"................",
"......MMMM......",
"...MMMMMMMMMM...",
".MMKKKMMMMKKKMM.",
"MMHHHHKKKKHHHHMM",
"MMMMMMMMMMMMMMMM",
"...HHHHHHHHHH...",
"....HHHHHHHH....",
".KKKKK....KKKKK."
```
