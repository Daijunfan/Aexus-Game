# [M11 -> T01 & T02] 双向镜头回走防穿帮契约与物理/AI 关键修补单

> 校对官：`M11` | 目标赛道：`T01` (`MarioPhysicsAndWorld.swift`)、`T02` (`MarioEntitiesAI.swift`)

## 1. [T01] 双向平滑镜头接口与 `ExactSimulationSnapshot` 同步（对齐 T07）
- 请在 `GameSimulation` 公开属性：
  ```swift
  public var classicOneWayCamera: Bool = false
  ```
  并将其加入 `ExactSimulationSnapshot`（`saveExactSnapshot` / `restoreExactSnapshot`），确保 `MarioAutoPlayer` 搜索分支状态 100% 一致。
- **左边界解锁（`MarioPhysicsAndWorld.swift:1128`）**：
  ```swift
  let minAllowedX = (!classicOneWayCamera || isCameraLocked()) ? 0.0 : currentSnapshot.cameraX
  ```
- **双向平滑死区镜头（`MarioPhysicsAndWorld.swift:2155-2161`）**：
  - 当 `classicOneWayCamera == true` 时保留原单向推镜 `if targetCam > currentSnapshot.cameraX`。
  - 当 `classicOneWayCamera == false`（默认！）时，采用平滑双侧死区：
    - 向右走：当 `mario.x > currentSnapshot.cameraX + 120.0` 时，`cameraX = min(maxCamX, mario.x - 120.0)`；
    - 向左回走：当 `mario.x < currentSnapshot.cameraX + 88.0` 时，`cameraX = max(0.0, mario.x - 88.0)`；
    - 既有红白机推进节奏感、站立微调不晃屏，往左回走又丝滑跟手到底（直达 `x = 0`）！
- **`.falling` 下坠平台回走防软锁（`MarioPhysicsAndWorld.swift:1900-1907`）**：
  - 建议在 `!standing` 时让未掉出底界的 `.falling` 平台缓慢回升至 `p.minPos`（或在 `PlatformSpawn` 创建时令 `minPos = sp.row * 16.0`），避免玩家踩沉平台后往回走再过来时跳不过去。

## 2. [T02] 双向回走下敌人/机关被误删的致命穿帮 Bug（`MarioEntitiesAI.swift:447-580`）
- **现状硬伤**：
  当前 `stepEnemies` 第 566–578 行在 `updated.x + updated.width < despawnLeft`（`cameraX - 112`）或 `anchorX < despawnLeft - 64` 时，直接把**食人花 `piranhaPlant`、岩浆火球 `podobo`、旋转火棒 `fireBar*`、乌龟、栗宝宝、铁锤兄弟**设为 `alive = false`！
  一旦开启双向回走，玩家向右走过一根食人花水管或城堡火棒 1.5 屏后再往回走，**所有食人花、火棒、岩浆火球和活怪全都永久消失**！
- **精准修复方案**：
  1. **锚定机关与 Boss/NPC 永不因镜头横移销毁**：
     `piranhaPlant`、`podobo`、`fireBarClockwise`、`fireBarCounterClockwise`、`bowser`、`toad`、`princess` 严禁因为 `x < despawnLeft` 或 `x > despawnRight` 设 `alive = false`！（仅当 `bowser` 坠入深渊 `y > pitBottom` 时 `alive = false`；`piranhaPlant` 在远离镜头 `[cameraX - 96, cameraX + 352]` 时保持 `.hiddenInPipe` 且 `y = anchorY + 256` 即可）。
  2. **普通活体敌人滑出视野时休眠（Hibernate）而非处死**：
     - 真正死亡条件（永久 `alive = false`，绝不复活）：`phase == .squished` 计时结束、`phase == .flippedDead` 掉出 `pitBottom`、任何敌人掉入悬崖 `updated.y > pitBottom`、瞬态子弹 `bulletBill` 飞出 `[despawnLeft, despawnRight]`、高速旋转龟壳 `phase == .shellSpinning` 飞出 `[despawnLeft - 64, despawnRight + 64]`。
     - 活体休眠条件：对于仍存活且在地面/空中的常驻怪（`goomba`, `koopa*`, `paratroopa*`, `buzzyBeetle`, `spiny`, `hammerBro`, `blooper`），当 `x + width < cameraX - 96.0` 或 `x > cameraX + Double(NESConstants.screenWidth) + 96.0` 时，**不要设 `alive = false`，而是设 `context.enemies[i].activated = false`**（同时保持其当前 `x, y` 不再盲目往坑里走）！当玩家往回走使 `[wakeLeft, wakeRight]` 再次扫到它时自动唤醒，既不刷出已杀死的怪，也不会让活怪凭空蒸发或掉进屏幕外深渊！
  3. **左边界 `x = 0` 防卡壳**：在 `moveWithGravityAndTiles` / `moveSpinningShell` 中，确保 `col < 0` 仅在关卡左起点 `x < 0` 处反弹，不与 `cameraX` 耦合。
  4. **连击加分表补齐 `5000`（`MarioEntitiesAI.swift:9-11`）**：
     ```swift
     private static let comboScoreTable: [Int] = [
         100, 200, 400, 500, 800, 1000, 2000, 4000, 5000, 8000
     ]
     ```
