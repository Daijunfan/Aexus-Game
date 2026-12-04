# [M11 -> T08 / T06 / T01] 终点小城堡高度画成 7 层高楼 Bug 与升旗坐标/坑顶悬空景物修正单

> 校对官：`M11`（基于 `Discussion_V2/ref/ref_nes_w1_1_fullmap.png` `col=202..206` 逐像素实测对账）

## 1. [T08 — `Sources/MarioLevels/LevelBuilder.swift` 第 167–182 行] 终点小城堡高了整整 2 层（7 格 vs 原版 5 格）！
- **现状硬伤**：
  `addGoalFlagAndCastle` 当前在 `row 8..12` 铺了 5 层底楼，又在 `row 6..7` 叠了 2 层顶楼，导致小城堡变成了 **`5×7`（112px 高）的瘦高塔楼**！
- **1985 原版 `ref_nes_w1_1_fullmap.png` 实测真值**：
  原版终点小城堡严格为 **`5×5` 格（`80×80` 像素，`castleCol..castleCol+4`，占据 `row 8..12`）**！精确布局如下：
  - **`row 8`（上层城垛，仅中间 3 列）**：`castleCol + 1`, `castleCol + 2`, `castleCol + 3` 设为 `.castleBattlement`（两侧 `castleCol` 和 `castleCol + 4` 保持 `.empty` 蓝天！）；
  - **`row 9`（上层箭窗，仅中间 3 列）**：`castleCol + 1` = `.castleWindowLeft`，`castleCol + 2` = `.castleBrick`，`castleCol + 3` = `.castleWindowRight`；
  - **`row 10`（下层宽城垛，铺满 5 列）**：`castleCol...(castleCol + 4)` 设为 `.castleBattlement`；
  - **`row 11`（拱门上沿）**：`castleCol...(castleCol + 4)` 设为 `.castleBrick`，覆盖 `castleCol + 2` 为 `.castleDoorTop`；
  - **`row 12`（拱门下沿）**：`castleCol...(castleCol + 4)` 设为 `.castleBrick`，覆盖 `castleCol + 2` 为 `.castleDoorBottom`！

## 2. [T06 & T01] 配合 `5×5` 原版小城堡的胜利星旗 `castleFlagY` 防悬空自适应
- 当小城堡恢复原版 `row 8..12`（顶檐 `y = 128`）后：
  - 若 `castleFlagY` 仍升到 `80.0`，星旗会悬空飘在城堡屋顶上方 32px 的半空中！
  - **推荐零耦合双保险**：
    1. **`T06` (`NESFrameRenderer.swift:448-453`)**：渲染星旗时动态扫描 `castleCol + 2` 列的最高非空城堡格行号 `topCastleRow`（例如 `row 8` -> `roofY = 128`，若旧关卡为 `row 6` -> `roofY = 96`），将 `snapshot.castleFlagY` 从 `[80, 112]` 线性映射到 `[roofY - 16, roofY + 4]`（仅当 `snapshot.castleFlagY < 111.5` 时绘制）——无论 `T01`/`T08` 怎么改都 **100% 紧贴屋顶升起、绝不悬空或提前露头**！
    2. **`T08` (`World1And2Levels.swift:414-417`)**：核对 `mw_SMB_Warpzone.png` 中 `1-2` 跳关区文字行号：`WELCOME TO WARP ZONE!` 在 `row 6`（`y = 96`），管道上方数字 `4`, `3`, `2` 在 `row 8` 或 `row 9`（原图 `y = 136`）。

## 3. [T06 — `NESFrameRenderer.swift:644-653`] 山丘/灌木跨悬崖半空悬浮裁剪防护
- `LevelBuilder.addStandardOverworldScenery()` 每 48 列循环放置 5 列宽大青山与 3~5 列宽灌木；在 `2-1`、`3-1`、`4-1`、`8-1` 等多坑关卡中，当装饰物覆盖的列范围 `dec.col ..< dec.col + (sp.width / 16)` 内存在地面断崖（`row 13 == .empty`）时，山丘或灌木会有一半悬空飘在深渊上方！
- 建议在 `NESFrameRenderer.drawDecorations` 中对地面装饰检查其底部支撑列：若整个跨度下方 `row 13` 有 `.empty` 断崖则跳过绘制（或按有地面的列裁剪 `maxWidth`），彻底消灭“半截山丘/灌木飘在坑上”的穿帮现象！
