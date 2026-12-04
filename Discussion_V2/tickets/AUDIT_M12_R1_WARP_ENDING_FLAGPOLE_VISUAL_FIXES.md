# [M12 R1 离屏截图逐像素审图单 -> T06 / T08 / T01 / T10] `warp.png` 截断、`ending.png` 文字压头、`flagpole.png` 城堡半截 3 处实锤修复

> 审图官：`M12`（基于 `Discussion_V2/snapshots/rounds/r1/*.png` 全套 11 张产物无损解包比对 `Discussion_V2/ref/*.png`，零重复补充 `AUDIT_M3_R1_SNAPSHOT_PIXEL_DIFFS.md` 未覆盖的 3 处结构性穿帮）

---

## 1. `r1/ending.png` 严重穿帮：第 4、5 行通关文字直接印在马里奥和碧奇公主脸上！
- **实测证据（`r1/ending.png` 逐行像素扫描）**：
  - 公主房地面位于 `row 11 (y = 176)`，大马里奥占据 `y = 144..175`，碧奇公主占据 `y = 152..175`。
  - 但 `NESFrameRenderer.swift:578-589` 将第 4 行 `"PUSH BUTTON B"` 画在 `y = 144`（压住马里奥帽顶），**将第 5 行 `"TO SELECT A WORLD"` 画在 `y = 160`（横穿马里奥和碧奇公主的脸部与胸口 `cols 12..17`！）**。
- **一键修复（`T06` — `Sources/MarioSprites/NESFrameRenderer.swift:577-590`）**：
  当 `lines.count >= 5`（World 8-4 碧奇公主通关五句寄语）时，整体上移至 Nametable 整格行 `y = 64, 88, 104, 120, 136`（底边停在 `y = 143`，与 `y = 144` 马里奥帽顶及 `y = 152` 公主皇冠完全错开零重叠！）：
  ```swift
  for (idx, line) in lines.enumerated() {
      let col = max(1, (32 - line.count) / 2)
      let lx = col * 8
      let dy: Int
      if lines.count >= 5 {
          switch idx {
          case 0:  dy = 64   // Row 8:  "THANK YOU MARIO!"
          case 1:  dy = 88   // Row 11: "YOUR QUEST IS OVER."
          case 2:  dy = 104  // Row 13: "WE PRESENT YOU A NEW QUEST."
          case 3:  dy = 120  // Row 15: "PUSH BUTTON B"
          default: dy = 136 + (idx - 4) * 16 // Row 17: "TO SELECT A WORLD" (ends y=143 < 144!)
          }
      } else {
          switch idx {
          case 0:  dy = 80
          case 1:  dy = 112
          default: dy = 128 + (idx - 2) * 16
          }
      }
      Self.drawText(&fb, line, x: lx, y: dy, color: NESPalette.pureWhite)
  }
  ```

---

## 2. `r1/warp.png` 严重穿帮：文字 `"WELCOME TO WARP ZONE!"` 与右侧 `"2"` 号水管被切掉半截！
- **实测证据（`r1/warp.png` 对账 `ref/mw_SMB_Warpzone.png`）**：
  - 在 `r1/warp.png` 中，由于 `T01` 双向镜头的左拉死区（`mario.x < cameraX + 88`），当马里奥站在跳关室左侧 `col 177`（`x = 2832`）时，`sim.step` 把原本对齐 `col 175`（`cameraX = 2800`）的镜头往左拉到了 `cameraX = 2744`（露出一大截左侧实心砖墙 `cols 3..6`），导致右侧 **`"ZONE!"` 和第 3 根跳关水管（`col 186..187`）直接被屏幕右边缘切断**！
  - 同时 `World1And2Levels.swift:414` 将 `"WELCOME TO WARP ZONE!"` 放在 `row: 5 (y = 80)`，而原版真图 `mw_SMB_Warpzone.png` 精确位于 **`Row 12 (y = 96 -> metatile row: 6, Col 4 -> x = 32)`**！
- **三端协同精准修复**：
  1. **`T08` (`Sources/MarioLevels/World1And2Levels.swift:414`)**：将 `row: 5` 改为 **`row: 6`**（精确落在 `y = 96`；若 `4-2` 同理有 Warp Zone 横幅一并对齐 `row: 6`）。
  2. **`T01` (`Sources/MarioCore/MarioPhysicsAndWorld.swift` 镜头更新处)**：还原 1985 原版 `ScrollLockObject_Warp` 跳关室居中锁屏体验——当玩家已落入主场景末端跳关室地面（例如当前关卡存在 `warpWorld != nil` 的管道组，且 `mario.x >= Double(firstWarpCol - 2) * 16.0 && mario.y >= 96.0`）时，将 `cameraX` 下界钳制在 `Double(max(0, firstWarpCol - 3)) * 16.0`，使 `4 / 3 / 2` 三根跳关管与欢迎标语 100% 完整居中呈现（如同 `mw_SMB_Warpzone.png`），不往左露出井道死墙！
  3. **`T10` (`Sources/MarioCLI/main.swift:1209 & 1226-1231` `positionInWarpZone`)**：在 `4` 帧 `sim.step` 之后再将 `cameraX` 锁定为 `desiredCam = Double(max(0, firstWarpCol - 3)) * 16.0`（或令 `standCol = firstPipeCol`），确保 `warp.png` 100% 居中完整。

---

## 3. `r1/flagpole.png` 构图截断：终点 `5×5` 小城堡被屏幕右边缘切成两半（不见拱门与星旗）
- **实测证据（`r1/flagpole.png`）**：`MarioCLI/main.swift:1321` 设 `cameraX = (launchCol - 8) * 16 = (flagCol - 10) * 16`，使画面仅覆盖 `flagCol - 10 .. flagCol + 5`，而 `5×5` 终点城堡位于 `flagCol + 4 .. flagCol + 8`，导致城堡右 3 列（含黑拱门与屋顶星旗）被切在画面外！
- **一键修复（`T10` — `Sources/MarioCLI/main.swift:1321` `positionAndGrabFlagpole`）**：
  将 `launchCol - 8` 改为 `flagCol - 6`（即 `cameraX = Double(max(0, flagCol - 6)) * 16.0`），同一画面即可完整同框展示：左侧阶梯 + 中央旗杆骷髅锦旗与滑杆马里奥 + 右侧完整 `5×5` 终点城堡与城门！
