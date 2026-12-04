# T08 深度自主找茬与不还原硬伤清单（M8 — LevelBuilder & World 1–5 全 20 关 + 双向回走无死角审计）

对照 1985 红白机《超级马里奥兄弟》原版实机截图（`Discussion_V2/ref/ref_nes_w1_1_fullmap.png`、`mw_SMB_World_1-1_Bonus_Area.png`、`mw_SMB_Warpzone.png`、`mw_SMB_W1-4_Fake_Bowser_Screenshot.png`、`mw_Mushroom_Retainer_SMB1_W1-4_rescued.png`、`mw_SMB_Fortress_Screenshot.png`、`mw_SMB_NES_World_2-2_Screenshot.png`、`mw_SMBWarpPipeForked.png`）及 `Discussion_V2/snapshots/baseline/` 离屏基线图，逐像素、逐列排查 `LevelBuilder.swift`、`World1And2Levels.swift`、`World3To5Levels.swift` 中的全部失真与双向回走死锁隐患：

---

## 一、`Sources/MarioLevels/LevelBuilder.swift`（全仓 32 关共享构造器核心失真）

1. **终点小城堡画成 7 层瘦高楼（第 167–182 行，对照 `ref_nes_w1_1_fullmap.png` `cols 202..206` & `baseline/flagpole.png`）**
   - **现状硬伤**：`addGoalFlagAndCastle` 在 `row 8..12` 叠了 5 层砖块，又在 `row 6..7` 叠了 2 层顶楼，变成 `5×7`（`112px` 高）的畸形高塔，几乎与旗杆齐平。
   - **1985 原版真值修复**：原版小城堡严格为 **`5×5` 格（`80×80px`，`castleCol...castleCol+4`，`row 8..12`）**：
     - `row 8`：`castleCol + 1 ... castleCol + 3` 为 `.castleBattlement`（两侧 `castleCol`、`castleCol + 4` 保持蓝天 `.empty`）；
     - `row 9`：`castleCol + 1` = `.castleWindowLeft`，`castleCol + 2` = `.castleBrick`，`castleCol + 3` = `.castleWindowRight`；
     - `row 10`：外侧 `castleCol` 与 `castleCol + 4` 为镂空城垛 `.castleBattlement`，内侧 `castleCol + 1 ... castleCol + 3` 为实心 `.castleBrick`（防止 `castleBattlementGrid` 顶部透明垛口在城堡墙体内部漏出蓝天破洞）；
     - `row 11`：`castleCol...castleCol+4` 铺 `.castleBrick`，中间 `castleCol + 2` 设为 `.castleDoorTop`；
     - `row 12`：`castleCol...castleCol+4` 铺 `.castleBrick`，中间 `castleCol + 2` 设为 `.castleDoorBottom`。

2. **库巴决战桥与奇诺比奥/公主救人大厅严重失真（第 185–200 行，对照 `mw_SMB_W1-4_Fake_Bowser_Screenshot.png` & `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png` & `baseline/bowser.png` / `ending.png`）**
   - **硬伤 A（决战房与结局屏顶部天花板缺失）**：`1-4`、`2-4` 等关卡在决战区未铺 `row 2` 顶部城砖，导致 `bowser.png` 和 `ending.png` 顶部整排黑洞，缺少原版标志性 `row 2` 灰白石砖顶边。
   - **硬伤 B（斧头上方缺少悬垂石拱门、桥头墩下陷 1 格）**：原版 `axeCol..axeCol+1` 在 `rows 3..5` 有 3 层悬垂城砖拱门、在 `rows 10..14` 有与 `row 10` 吊桥齐平的 2 列桥头石墩（中间留出 `rows 6..9` 共 `64px` 净空放置 `row 8` 斧头）；原代码没有上拱门且地板下陷到 `row 11`。
   - **硬伤 C（救人房间地面抬高了 2 层，挤压对话空间）**：原版走过 `axeCol..axeCol+1` 桥墩后，奇诺比奥/公主房间的地板位于 **`rows 13..14`**（NPC 站在 `row 11..12`），上方 `rows 3..10` 为宽敞纯黑空间展示三行经典英文台词；原代码把 `rows 11..14` 全填成砖块，导致地面过厚违和。

3. **山丘/草丛/树木/栅栏跨深渊半空悬浮穿帮（第 251–292 行）**
   - **现状硬伤**：`addStandardOverworldScenery()` 与 `addTreesAndFencesScenery()` 按 48 列周期盲铺装饰物，在 `5-1`（`col 115` 树飘在 `114..115` 坑上）、`5-2`（`col 144` 大山丘飘在 `144..146` 坑上）等多处出现地面景物悬空飘在无底坑上的山寨穿帮。
   - **根治方案**：在 `LevelBuilder.build()` 中统一对所有贴地装饰物（`hill*`、`bush*`、`fence`、`tree*`）按其真实列宽（`1..5` 列）检查下方 `row 13` 是否全部具备坚实地面支撑，凡跨断崖或熔岩坑者自动剔除，一次性保护全仓 32 关零悬空景物。

---

## 二、`Sources/MarioLevels/World1And2Levels.swift`（World 1-1 ～ 2-4 原版复刻与双向回走硬伤）

1. **所有地下金币室与出水横管连接处存在 2px 黑缝 + 入口头顶封砖（第 24–126 行，对照 `mw_SMB_World_1-1_Bonus_Area.png` & `mw_SMBWarpPipeForked.png`）**
   - **硬伤 A**：`1-1` 金币室（`layoutVariant == 0`）原代码在 `cols 1..11, row 2` 铺满顶砖，堵住了马里奥从 `col 2` 顶部下落的通道；原版 `mw_SMB_World_1-1_Bonus_Area.png` 顶砖严格仅在 **`cols 4..10, row 2`**（与下方 `4..10` 砖台对齐），`cols 1..3` 为畅通落井！`1-2`/`2-1` 金币室（`layoutVariant == 1`）中层金币应为 `cols 3..10, row 8`（满 8 枚对齐下方砖条）。
   - **硬伤 B**：右侧横管与竖管交汇处（`cols 14..15, rows 11..12`）误用了顶部带 2 行透明像素的 `.sidePipeTopRight`，导致竖管井筒在 `row 10` 与 `row 11` 之间断裂出一条 2px 黑缝！修正为 `col 13` 管口（`.sidePipeTopLeft`/`BottomLeft`）直接嵌入一路贯通至 `row 12` 的竖管井筒（`cols 14..15` `.pipeBodyLeft`/`Right` `rows 2..12`），100% 还原原版 T 型叉管无缝衔接。

2. **World 1-2 跳关区（Warp Zone）文字压墙、HUD 顶栏漏画蓝砖、且开启双向回走后终点倒退露馅（第 376–430 行，对照 `mw_SMB_Warpzone.png` & `baseline/warp.png`）**
   - **硬伤 A（HUD 背景漏砖）**：第 424 行 `b.fillRect(.brick, colRange: 190...195, rowRange: 0...14)` 把砖块铺进了 HUD 顶栏所在的 **`rows 0..1`**，导致 `baseline/warp.png` 右上角 `TIME` 数字背后叠着刺眼的青蓝砖块！全关卡严禁在 `rows 0..1` 放置任何固体砖。
   - **硬伤 B（`WELCOME TO WARP ZONE!` 压在右侧砖墙上）**：`baseline/warp.png` 中文字从 `col 177, row 5` 起笔（长达 10.5 列），直接撞上右墙；对照 `mw_SMB_Warpzone.png`，横幅应位于 **`row 6`** 且居中置于宽敞黑腔内，管道数字 `" 4"`、`" 3"`、`" 2"` 居中位于 `row 8`。
   - **硬伤 C（双向回走镜头穿帮）**：原先跳关区与地面终点区仅隔 6 列砖墙（`190..195`）；当 `T01` 开启双向镜头（左侧视野 `cameraLeftPullAnchorX = 88px = 5.5 列`）后，玩家在地面出口管往左走到墙根时，镜头会向左越过隔墙拍到地下跳关室内部！现扩建为 **12 列全隔离缓冲带**（`rows 2..14`，顶部 `rows 0..1` 纯净），彻底杜绝双向回走镜头穿帮。

3. **World 2-1 云端奖励关左缘踏空与第 130 列 5 格高管回走卡手（第 840、892–947 行）**
   - `makeCloudSkyBonusArea` 起始云台原先从 `col 1` 开始（`col 0` 悬空），玩家落地稍按左键即坠落；补齐 `col 0...6` 起始云台。
   - 主图第 130 列食人花水管原设 `height: 5`（`80px`），从右侧平地往左回跳几乎卡极限；按原版 `2-1` 水管阵高度规律修正为 `height: 4`（`64px`），左右双向起跳丝滑顺畅。

4. **World 2-2 隔墙污染 HUD 顶栏 + 横竖叉管接缝 + 双向回走隔离不足（第 1051–1076 行）**
   - 第 1070 行 `rowRange: 0...14` 同样污染 `rows 0..1` HUD 区域；改为 `rowRange: 2...14` 并加宽水下与陆地终点岛之间的隔离带至 12 列，同时修复 `col 189..191` 水下出口叉管接缝。

---

## 三、`Sources/MarioLevels/World3To5Levels.swift`（World 3-1 ～ 5-4 原版复刻与双向回走死锁清零）

1. **World 3-1 两处 6 格高（`96px`）单向垂直断崖彻底封死往回走（第 323–325、344–346 行）**
   - 马里奥平地最大冲刺跳跃高度为 `80.3px`（5 格）。第 323 行 `addAscendingStairs(startCol: 136, height: 6)` 紧接 `142..143` 深坑，以及第 345 行 `col 175` `rowRange: 7...12`（6 格高墙），导致玩家一旦跳到右侧平地就 **100% 无法往左跳回**！
   - **修复**：对照原版 `L_GroundArea5` 将第 136 列阶梯修正为 4 阶平顶台（`height: 4, topLandingExtraCols: 2`），将 `col 174..176` 修正为 `3 格 -> 4 格 -> 2 格` 双向对称阶梯柱，并将云端出口 `fallExitCol` 移至平坦无怪的 `163.0`。

2. **World 3-3 第 66 列单次下坠平台（`.falling`）导致双向回走断桥死锁（第 526–544 行）**
   - 第 66 列跨 8 格深渊仅靠一个踩踏即下沉的 `.falling` 平台连接，玩家跳过后若往左回走，平台已沉底导致 8 格上坡深渊无法回跳！修正为永不沉没的 `.oscillatingVertical` 升降台并优化两侧树冠跨度至 6 格安全间距。

3. **World 4-2 两根 6 格超高食人花管顶死天花板 + 跳关区 HUD 漏砖与隔离不足（第 899、977、981–1018、1067–1091 行）**
   - 第 78 列与第 180 列在 `row 2` 地下砖顶下放置了 `height: 6`（管顶 `row 7`）的食人花管，食人花钻出时紧贴天花板，大马里奥极易必伤，且第 180 列右侧紧邻 `182..183` 深坑形成 6 格单向绝壁！全部修正为原版标准 `height: 4`（`rows 9..12`）。
   - 修复 `col 186` 横竖叉管接缝；将 `Warp Zone 5` 横幅对齐至 `row 6`、管道数字居中为 `" 5"`（`vineWarpZone` 同步居中 `" 8"`、`" 7"`、`" 6"`）；将 `rowRange: 0...14` 修正为 `2...14` 并建立 12 列双向镜头隔离带。

4. **World 4-3 两处巨型红蘑菇高差断层封死往回走（第 1122–1126、1185–1186 行）**
   - `col 30 (row 9)` 到 `col 38 (row 12)` 往左需跨 7 列空隙同时上跳 3 格（中间 `34..36` 高悬于 `row 4` 够不到）；`col 139..142 (row 6)` 到 `col 144 (row 12)` 高差达 **6 格（`96px`）**，从右侧往左完全跳不上去！
   - **修复**：按原版重叠双层蘑菇伞造型，在 `cols 33..36 (row 11)` 与 `cols 140..143 (row 9)` 增设下层过渡蘑菇台，实现双向顺畅攀爬。

5. **World 5-2 第 68–70 列 6 格高墙回走死锁与水下叉管接缝（第 1461–1462、1558–1560 行）**
   - 主图第 69–70 列 `rowRange: 7...12`（6 格高）右侧无垫脚，往回走完全封死；修正为 `col 68 (4格) -> col 69 (5格) -> col 70 (3格)` 双向阶梯台，并修复水下子区域 `col 60` 出口叉管。

6. **World 5-3 两处高空树冠 6~8 格落差断层封死往回走（第 1627–1630、1684–1687 行）**
   - `col 44..50 (row 4)` 跳下 `col 53..57 (row 12)` 落差达 **8 格（`128px`）**，往左回走彻底绝路；`col 118..126 (row 7)` 跳下 `col 129..132 (row 12)` 落差 5 格加 2 列深渊同样无法左跳返回！
   - **修复**：在 `cols 46..50 (row 9)` 增设双层下树冠，并将 `cols 129..132` 树冠抬升至 `row 10`（金币移至 `row 9`），彻底打通高空树冠双向通路。

7. **World 3-4 / 4-4 / 5-4 决战房救人地面覆盖恢复（第 695、1299、1808 行）**
   - 移除各城堡在 `addBowserArena` 之后多余覆盖的 `rowRange: 11...14` 厚地板代码，统一由升级后的 `LevelBuilder.addBowserArena` 生成原版 `row 2` 顶砖 + `axeCol..axeCol+1` 悬垂石拱门 + `rows 13..14` 奇诺比奥皇家大厅。
