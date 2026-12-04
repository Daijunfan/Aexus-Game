# [M12 -> T08 (`M8`) & T09 (`M9`)] 全 32 关双向回走漏网的 2 处 96px 单向高墙软锁修正单

> 校对官：`M12` | 补充 `AUDIT_M9_TO_T08_REVERSE_CLIFFS.md` 未覆盖的两处 6 格（`96px > 最大跳跃高度 ~80.3px`）单向断崖

用户明确要求“**彻底解决往回走回不去与全部移动/碰撞/关卡卡点**”。除 `3-1` (`col 136`) 与 `5-1` (`col 189`) 外，全 32 关逐列高度差扫描还发现以下 **2 处往右跳下后 100% 无法往左跳回的单向高墙**：

## 1. [T08 — `Sources/MarioLevels/World3To5Levels.swift:977-978`] `World 4-2` 终点前 6 格高水管断崖
- **现状**：
  ```swift
  b.addPipe(col: 180, height: 6, hasPiranha: true)
  b.cutPit(cols: 182...183)
  ```
  玩家跳过 `col 180..181`（顶面 `row 7`）与 `182..183` 深坑落到 `col 184..185` 地面（`row 13`）后，若发现错过了左上方 `col 173..177` 的顶棚 `Warp Zone 5` 想往回走，左侧是 **6 格高（96px）管壁 + 2 格深坑**，彻底跳不回去！
- **修复建议**：将 `col 180` 水管高度降为 `height: 4`（或 `height: 5` 并在 `col 184` 增设 `row 11..12` 垫脚块），确保从 `col 184` 可丝滑回跳至 `col 180` 水管顶。

## 2. [T09 — `Sources/MarioLevels/World6To8Levels.swift:1174`] `World 8-3` 第 275 列 6 层阶梯右侧无回跳台阶
- **现状**：
  ```swift
  b.addAscendingStairs(startCol: 275, height: 6)
  b.set(.coinTile, col: 283, row: 8)
  ```
  `col 280` 台阶顶在 `row 7`（离地 6 格 = 96px），而右侧 `cols 281..289` 全是平地（仅有两个非实心金币），玩家一旦跳落到 `col 281+` 就无法往左翻回 `col 280`（对比 `World 6-1` 第 177–179 行已补右侧回跳垫脚）。
- **修复建议**：参照 `World6To8Levels.swift:178-179`，在 `col 281...282` 补两级右侧回跳阶梯（如 `col 281 rowRange: 9...12`、`col 282 rowRange: 11...12`，顺带微调 `coinTile` 列号即可），确保 `8-3` 全程可双向往返！
