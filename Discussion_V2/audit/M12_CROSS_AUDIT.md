# M12 全仓编译器级静态审计、像素真值核验与 32 关双向回走软锁排查报告

- **席位**：`M12`（全域交叉校对官 / 编译与测试守门员）
- **核验范围**：实时追踪 `T01`–`T10` 已落盘改动与 `Tests/MarioTests/*.swift` 全部门禁断言，执行无损 PNG RGBA 解码对账与全 32 关地形回走可逆性扫描。

## 一、全仓已落盘代码编译与门禁测试静态核验结论
1. **括号/定界符/冲突标记扫描**：全仓 `Sources/**/*.swift` 与 `Tests/**/*.swift` 100% 通过括号、字符串与注释平衡校验，零冲突标记。
2. **跨模块 API 契约核验**：
   - `T01` (`GameSimulation.classicOneWayCamera` / `setClassicOneWayCamera(_:)`) 与 `T07` (`GameWindowAndMenu.swift`) 及 `ManagerEndToEndAuditTests.swift:82,122` 签名 100% 匹配。
   - `T03` (`NESBitmapFont.glyphRows(for: "0")` / `glyphRows(for: "×")` / `SMBTitleAndEndingArt.titleLogoBanner()`) 100% 满足 `ManagerEndToEndAuditTests.swift:35-44` 字节与 3 色约束。
   - `T04` (`MarioSpriteAtlas.swift`) 全部 15 组 `smallGrids` 与 15 组 `superGrids` 行宽严格为 16，且受检姿态字符集严格为 `{'.', 'R', 'B', 'S'}`（3 种不透明色 + 透明 `0`），100% 满足 `ManagerEndToEndAuditTests.swift:54` 的 `unique.count == 4` 严格断言。
   - `MarioSprites/*.swift` 全部 `PixelSprite.fromGrid` 调用行宽一致、零未映射字符（避免出现透明破洞）。

## 二、新抓获的现网代码实锤偏差（已同步下发精准补丁单）
1. **`T06` (`NESFrameRenderer.swift:356`) 标题页 `TOP- 000000` 纵坐标偏上 8px**：
   - 现网代码写成了 `y: 176`（Row 22）；经无损解包 `mw_SMB_Title_Screen.png` 逐行扫描，Row 22 (`y=176`) 仅有左侧小山 `cols 3..6`，而 **`TOP- 000000` 精确位于 Row 23 (`x = 96, y = 184`, `cols 12..22`)**。
2. **`T06` (`NESFrameRenderer.swift:1492-1494`) 移动平台 `girderSegmentSprite` 内槽误涂实心黑 `K`**：
   - 现网代码将钢梁内槽写成了 `"SSKKKKSS"` / `"SKKKKKRS"`（含实心黑 `nightBlack`，变成 4 色精灵）；经无损解包 `mw_SMBPlatform.png` RGBA 通道，内槽像素为 **`alpha = 0` 全透明 `"."`**！涂成实心黑会导致 `1-3`、`3-3`、`4-3`、`5-3`、`8-2` 晴空关的升降台内部出现违和黑块而非透出 `#5C94FC` 蓝天。
3. **`T08` & `T09` 开启双向回走后遗漏的 2 处 `height == 6 (96px)` 单向断崖（“往回走回不去”）**：
   - 除 `M9` 已指出的 `3-1` (`col 136`) 与 `5-1` (`col 189`) 外，全 32 关扫描新发现：
     - **`World 4-2` (`World3To5Levels.swift:977-978`, `T08`)**：`addPipe(col: 180, height: 6)` 紧接 `cutPit(cols: 182...183)`，玩家跳至右侧 `col 184..185` 后若想往左回走去爬 `col 173..177` 顶棚跳关区，面对 6 格（`96px > 最大跳跃 80.3px`）高管壁 + 2 格深坑被 100% 封死。
     - **`World 8-3` (`World6To8Levels.swift:1174`, `T09`)**：`addAscendingStairs(startCol: 275, height: 6)` 右侧 `cols 281..289` 无任何实体垫脚块，跳下 `col 281+` 后无法往左翻回 `col 280` 的 96px 垂直高墙。
