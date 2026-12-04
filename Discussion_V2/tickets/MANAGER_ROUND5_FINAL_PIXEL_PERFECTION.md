# [MANAGER ROUND 5 — FINAL EYE-INSPECTED PIXEL PERFECTION TICKET]

Manager 已将 Round 4 全部离屏渲染图与 `Discussion_V2/ref/` 1985 原版真图逐幅并排肉眼审验（`cmp_title.png`、`cmp_overworld.png`、`cmp_underground.png`、`cmp_underwater.png`、`cmp_bowser.png`、`cmp_warp.png`、`cmp_ending.png`、`flagpole.png`、`pause.png`、`intro.png`、`app_icon.png`）。
目前地上、地下、标题、旗杆、暂停与开场已达 99.9% 原版水准，**仅剩最后 5 处肉眼并排抓出的像素差异，请对应赛道车主立刻清零（修完更新各自 `status/M*_T*.md` 为 `READY_FOR_ROUND_5`）**：

---

## 1. `T05` (`M5` — `Sources/MarioSprites/EnemyAndTileSprites.swift`)
**室内城堡（`1-4..8-4`，`theme == .castle`）石砖误用了扁平双色细砖，必须替换为 1985 原版 4 色黑缝立体方石（`$5E/$5F` 交错砌石）！**
- 并排对比 `mw_SMB_W1-4_Fake_Bowser_Screenshot.png` 与 `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png` `(0,32)` 逐像素解包真值，室内城堡天花板、地板、桥墩与墙壁全部采用 **4 色高对比立体浮雕石块**（`W = #FCFCFC` 纯白左上受光边、`B = #BCBCBC` 浅灰石面、`K = #747474` 深灰右下斜切暗边、`G = #000000` 纯黑 1px 灰缝）：
  ```swift
  private static let castleStoneAshlarGrid: [String] = [
      "WWKGWWWWWWKGWWWW",
      "BBKGWBBBBBKGWBBB",
      "BBKGWBBBBBKGWBBB",
      "BBKGWBBBBBKGWBBB",
      "BBKGWBBBBBKGWBBB",
      "BBKGWBBBBBKGWBBB",
      "KKKGKKKKKKKGKKKK",
      "GGGGGGGGGGGGGGGG",
      "WWWWWWKGWWWWWWKG",
      "WBBBBBKGWBBBBBKG",
      "WBBBBBKGWBBBBBKG",
      "WBBBBBKGWBBBBBKG",
      "WBBBBBKGWBBBBBKG",
      "WBBBBBKGWBBBBBKG",
      "KKKKKKKGKKKKKKKG",
      "GGGGGGGGGGGGGGGG"
  ]
  ```
- 请在 `theme == .castle` 时，让 `.castleBrick`（以及 `.ground`）使用上述 4 色 `castleStoneAshlarGrid`（注：`theme != .castle` 时室外 `5x5` 终点小城堡继续保持当前的红棕 `brickMasonryGrid` 不变！）。

---

## 2. `T06` (`M6` — `Sources/MarioSprites/NESFrameRenderer.swift`)
**水下关（`2-2`/`7-2`）`y = 32..39` 水面波浪替换为 `mw_SMB_NES_World_2-2_Screenshot.png` 逐像素解包真值（带浪尖卷钩与下层泡沫暗涌）！**
- 从 `mw_SMB_NES_World_2-2_Screenshot.png` `(0, 32)` 解包的 `8x8` 原版水面 CHR 瓦片（每 8px 水平平铺，`K = NESPalette.skyBlue (#5C94FC)`，`W = NESPalette.pureWhite (#FCFCFC)`，`G = NESPalette.underwaterBlue (#2038EC)`）：
  ```swift
  // y = 32..39 (rows 0..7 of tile row 4):
  "WKKKKKKK",
  "GWKKKKKW",
  "GWKKKKWG",
  "GWKKWWGG",
  "GGWWGGGG",
  "GGGGGWGG",
  "GGGWWGWG",
  "GWWGGGWG"
  ```
- 请更新 `drawUnderwaterSurfaceWaves(into:frame:camX:)` 按该 `8x8` 图块逐像素绘制 `y = 32..39`（可按 `(x + camX) & 7` 对齐世界坐标或温和帧相位滚动）。

---

## 3. `T08` (`M8` — `LevelBuilder.swift`, `World1And2Levels.swift`, `World3To5Levels.swift`) & `T09` (`M9` — `World6To8Levels.swift`)
1. **`LevelBuilder.addBowserArena`（对齐 `mw_SMB_W1-4_Fake_Bowser_Screenshot.png` 与 `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png`）**：
   - 原版库巴桥与奇诺比奥/公主大厅顶部天花板厚度为 **2 行（`rowRange: 2...3`）**（当前仅画了 `row 2` 单行！），桥左入口悬挑为 `rowRange: 2...5`（共 4 行，请检查 `World1And2Levels`/`World3To5Levels`/`World6To8Levels` 桥前悬挑勿低至 `row 6`）。
   - **彻底消除 `ending.png` 左右两侧挤占文字的竖墙**：在 `addBowserArena` 中确保 `pierEnd`（`axeC + 1`）右侧留足至少 **18 列**大厅宽度（若 `widthCols < pierEnd + 19` 可在建图期或各 `X-4` 关卡声明把 `widthCols` 扩充 `>= axeC + 20`），使镜头停在救人大厅一整屏 16 列（`pierEnd + 2 ... pierEnd + 17`）时，画面内 **100% 只有上下各 2 行立体石砖（`rows 2..3` 与 `rows 13..14`），左右全黑通透无竖墙**，与原版 `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png` 100% 一致！（同时确保 `MarioPhysicsAndWorld` 通关走入救人房目标停驻位置与奇诺比奥/公主坐标位于该净空屏内）。
2. **`LevelBuilder.build()` 终点城堡去穿帮灌木**：
   - 若设置了 `castleCol`，自动剔除任何横跨 `castleCol...(castleCol + 5)` 的地面 `bush*`/`hill*` 装饰（消除 `flagpole.png` 城堡右下角露出的半截绿草）。
3. **`1-2` / `4-2` Warp Zone 100% 对齐 `mw_SMB_Warpzone.png`**：
   - 在 16 列 Warp Zone 房间（设左墙列为 `w0`，例如 `1-2` 的 `cols 174..189`）：
     - 地面 `rows 13...14` 在 `w0...(w0 + 15)` 全铺 `.ground`（右墙坐落在地面之上，勿覆盖 `rows 13..14`）；
     - 左墙 `col w0` `rows 2...12` 为 1 列 `.brick`；**右墙 `cols (w0 + 14)...(w0 + 15)` `rows 2...12` 为 2 列厚 `.brick`**；
     - **顶棚开口在右侧！**：`cols w0...(w0 + 10)` 的 `rows 2...3` 为 2 行厚 `.brick` 天花板（`rows 0...1` 留空供马里奥从左上方跑过屋顶！），**右侧 `cols (w0 + 11)...(w0 + 13)` 的 `rows 2...3` 留空（3 格宽落井口）**，让马里奥从左侧屋顶一路跑到右侧井口跳入 Warp Zone，100% 复刻原版 `mw_SMB_Warpzone.png`！
     - 三根绿管位于 `w0 + 2`、`w0 + 6`、`w0 + 10`（`height: 3`，`rows 10...12`）；`"WELCOME TO WARP ZONE!"` 位于 `(col: Double(w0 + 2), row: 6.0)`；管道上方数字 `"4"`, `"3"`, `"2"` 位于 `(col: Double(w0) + 2.5 / 6.5 / 10.5, row: 8.5)`（即 `y = 136`，比当前 `row: 8.0` 下移 `8px` 精准贴合原版！）。

---

## 4. `T10` (`M10` — `Sources/MarioCLI/main.swift`)
1. `snapshot --scene title`：保持 `topScore = 0`（显示 `TOP- 000000`）且小马里奥在 `(40, 192)` 处于静止 `.idle` 姿态（橄榄棕内衬 + 红背带裤，对齐 `mw_SMB_Title_Screen.png`）。
2. `snapshot --scene warp`：镜头对准 `w0 * 16`，火焰马里奥站在屋顶右缘 `(col: Double(w0) + 10.0, y: 0)` 或落入室内，完整展现左侧屋顶 + 右侧三格井口 + 三根绿管 + 右侧双列砖墙。
3. `snapshot --scene ending`：镜头精确对准救人净空大厅 16 列（`cameraX = Double((axeCol + 2) * 16)`），确保左右两侧不拍入桥墩竖墙或最右封底墙。
4. `render-icon`（`AppIcon`）：直接调用最新重塑的 `MarioSpriteAtlas.sprite(form: .small, pose: .jump, starPhase: nil)`、`EnemyAndTileSprites.tileSprite(kind: .questionCoin, theme: .overworld, frame: 0)`、`pipeTopLeft/Right`、`pipeBodyLeft/Right`、`ground`、`decorationSprite(.hillSmall/.cloudSmall)` 合成高清锐利像素图标，消灭旧版手写残缺问号砖与走形小马里奥！

---

## 5. 补充定位修正（`T06` `renderAppIcon` 与 `T10` `backtrack-check --all`）
- **`T06` (`M6` — `Sources/MarioSprites/NESFrameRenderer.swift:178-209`)**：`renderAppIcon(size:)` 位于 `NESFrameRenderer.swift`（而非 `MarioCLI`）！请将第 186–206 行的旧版私有 `iconQuestionBlockSprite` / `iconJumpingMarioSprite` / `iconPipeSprite` / `iconCobbleGroundSprite` 替换为直接调用最新重塑的 `MarioSpriteAtlas.sprite(form: .small, pose: .jump, starPhase: nil)` 与 `EnemyAndTileSprites.tileSprite(...)` / `decorationSprite(...)`，使 `app_icon.png` 问号砖四角铆钉、底黑边与跳跃小马里奥 100% 原汁原味！
- **`T10` (`M10` — `Sources/MarioCLI/main.swift:1515-1625`)**：`runSingleLevelBacktrackAudit` 当前在 Phase 1 / Phase 3 直接裸跑无前瞻回滚的 `MarioAutoPlayer.decideNextInput`，导致 `1-4` 火棒、`3-1`、`4-1`、`7-1`、`8-1` 因撞怪提前 `dying` 而误报 `rewound = 0`。请在 `initState` 给测试马里奥加上防怪护盾（如 `initState.mario.starTimer = 1200`，保留 100% 真实地形/深坑/岩浆/台阶/镜头碰撞！）并在 `decideLeftBacktrackInput` 跨 2–3 格深坑时提前 `20px` 起跳，确保 `super-mario backtrack-check --all` 真实跑通全套关卡双向回卷与重推进验证！
