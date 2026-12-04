# M11 全域交叉审计与 `ref/` 逐像素解包差距总表（覆盖 T01–T10）

> 审计人：`M11`（全域交叉审计与像素/物理校对官）
> 数据源：纯只读 Python PNG 逐像素解包 `Discussion_V2/ref/*.png`（含 `mw_SMB_Title_Screen.png`、`ref_nes_w1_1_wikimedia.png`、`ref_nes_w1_1_fullmap.png`、`mw_Mushroom_Retainer_SMB1_W1-4_rescued.png`、`mw_SMB_Warpzone.png`、`mw_SMB_NES_World_2-2_Screenshot.png` 及 24 张独立精灵原图）对账全仓 Swift 源码。

---

## 1. T01 (`MarioPhysicsAndWorld.swift`) & T02 (`MarioEntitiesAI.swift`)
1. **单向镜头死锁导致“往回走回不去”**：
   - `MarioPhysicsAndWorld.swift:1128` `let minAllowedX = isCameraLocked() ? 0.0 : currentSnapshot.cameraX` 与 `:2158` `if targetCam > currentSnapshot.cameraX` 将玩家硬卡在当前镜头左缘。
   - **修复要求**：在 `GameSimulation` 暴露 `public var classicOneWayCamera: Bool = false`（并纳入 `ExactSimulationSnapshot`），默认启用双向平滑死区跟随（如向右推镜阈值 `cameraX + 120`，向左回卷阈值 `cameraX + 88`，钳制于 `[0, maxCamX]`；`minAllowedX = (!classicOneWayCamera || isCameraLocked()) ? 0.0 : currentSnapshot.cameraX`）。
2. **双向回卷下敌人被永久误杀（穿帮核心隐患！）**：
   - `MarioEntitiesAI.swift:566-578` 中，当 `updated.x + updated.width < despawnLeft`（`cameraX - 112`）或 `anchorX < despawnLeft - 64` 时，直接将**食人花、火焰球 Podoboo、旋转火棒 FireBar、栗宝宝、乌龟、铁锤兄弟**设为 `alive = false`！一旦玩家向右走一屏再往左回走，身后的食人花、火棒、岩浆火球和活怪全部凭空消失！
   - **修复要求**：固定机关型实体（`piranhaPlant`、`podobo`、`fireBarClockwise`、`fireBarCounterClockwise`、`bowser`、`toad`、`princess`）绝不可因离开屏幕左/右侧而 `alive = false`；普通活体敌人在未掉坑（`y <= pitBottom`）且未被击杀时，滑出活跃窗口（如 `[cameraX - 96, cameraX + 352]`）应进入休眠（`activated = false`，食人花归位 `.hiddenInPipe`），唯有真正被踩死/火球打死/掉坑（`y > pitBottom`）或瞬态弹体（`bulletBill`、飞远的高速 `shellSpinning`）才设 `alive = false`。
3. **下坠平台（`.falling`）回走死锁**：`MarioPhysicsAndWorld.swift:1900-1907` 下坠平台被踩沉后若玩家往左回走，平台无法恢复初始高度（建议离开视野或玩家落地离开后缓慢回升至初始 `anchorY`/`minPos`）。
4. **连续踩怪/踢壳分数表漏档**：`MarioEntitiesAI.swift:10` 当前为 `[100, 200, 400, 500, 800, 1000, 2000, 4000, 8000]`，对照 `00_COLLABORATION_SPEC.md` 漏掉了 `5000` 档（`100, 200, 400, 500, 800, 1000, 2000, 4000, 5000` 后接 `1UP` 或 `8000 -> 1UP`）。

## 2. T03 (`NESPaletteAndFont.swift` / `SMBTitleAndEndingArt.swift`) & T06 (`NESFrameRenderer.swift`)
1. **8x8 字模宽度与笔画失真**：
   - 经解包 `ref_nes_w1_1_wikimedia.png` HUD 像素，1985 原版 CHR 字模为 **7px 宽饱满街机字形**（如数字 `0` 为 `0x38, 0x4C, 0xC6, 0xC6, 0xC6, 0x64, 0x38`，连字符 `-` 为第 3、4 行双行厚横杠 `0x7E, 0x7E`，乘号 `×` 为 1px 锐利斜叉 `0x00, 0x00, 0x44, 0x28, 0x10, 0x28, 0x44, 0x00`），而当前 `NESBitmapFont.swift` 用的是 6px 宽 IBM BIOS 细扁字体。
2. **标题画面木牌高度与坐标偏差**：
   - 经解包 `mw_SMB_Title_Screen.png`，原版 `SUPER MARIO BROS.` 铭牌精确占据 Nametable `col 5..26, row 4..14`（即 **`x = 40, y = 32, width = 176, height = 88`**）。
   - 当前 `NESFrameRenderer.swift:367` 未使用 `SMBTitleAndEndingArt.titleLogoBanner()`，而是调用私有的 `176x80` `Self.titleSignboardSprite` 画在 `y = 36`！
3. **标题画面 `TOP- 000000` 横坐标错位 8px**：
   - `mw_SMB_Title_Screen.png` 实测 `TOP- 000000` 位于 **`x = 96, y = 184`**（`col 12, row 23`），当前 `NESFrameRenderer.swift:381` 画在 `x = 88`。
4. **标题光标小蘑菇配色与造型偏差**：
   - `mw_SMB_Title_Screen.png` `(72, 144)` 实测：标题页光标属于背景 Nametable 图块，使用牌匾同一属性色板（砖红伞盖 `#C84C0C` + 肉粉菌柄 `#FCBCB0` + 黑底边 `#000000`），而非精灵色板。
5. **城堡救人结局文字排版严重错位**：
   - `mw_Mushroom_Retainer_SMB1_W1-4_rescued.png` 实测：`THANK YOU MARIO!` 在 **`x = 64, y = 80`**；`BUT OUR PRINCESS IS IN` 在 **`x = 40, y = 112`**；`ANOTHER CASTLE!` 左对齐在 **`x = 40, y = 128`**（而非居中挤在 `y = 72/88/104`！）。
6. **移动平台钢梁（Girder）与 HUD 时间闪烁**：
   - `mw_SMBPlatform.png` 实测：原版移动平台钢梁为纯 3 色精灵（白顶边 `#FCFCFC` + 红横梁 `#D82800` + 橘黄斜撑 `#FCA044` + 透明镂空），无黑边；原版 HUD `TIME` 数字在 Hurry Up 时保持纯白 `#FCFCFC` 不闪烁。
7. **暂停遮罩去山寨化**：
   - 默认按 `Enter`/`P` 暂停应保持 1985 原版纯净画面定格（`pauseMenuItems.isEmpty` 时不画黑框遮罩），仅在 `Esc`/`Tab` 呼出选项菜单时绘制像素框。

## 3. T04 (`MarioSpriteAtlas.swift`) & T05 (`EnemyAndTileSprites.swift`)
经逐像素解包 `Discussion_V2/ref/` 原版 CHR 图块，当前手写网格存在大量“简笔画失真”：
1. **小马里奥 / 大马里奥 / 火焰马里奥 (`MarioSpriteAtlas.swift`)**：
   - 原版小马里奥站立帧高 `14px`（`12x14` 居底于 `16x16` 格内，顶部留 2 行透明），当前画满 16 行导致小马里奥偏胖偏高；
   - 原版大马里奥站立帧高 `25-28px`（顶部留透明行），且 `mapSuperGridToFire` 字符串替换导致火焰马里奥帽檐与胸口分色断层，应直接使用 `ref/mw_SMB_Fire_Mario_Sprite.png`、`mw_SMB_Fire_Mario_Jumping.png`、`mw_SMB_Fire_Mario_Ducking.png`、`mw_SMBMarioGrowing.png` 精确像素矩阵！
2. **地面裂纹鹅卵石砖 (`groundGrid`)**：已从 `mw_SMB_Title_Screen.png` 提取 100% 原版 `16x16` 像素矩阵（见 `tickets/AUDIT_M11_T04_T05_EXACT_CHR_SPRITES.md`）。
3. **普通碎砖 (`brickGrid`)**：原版灰缝为 1px 宽（第 1-2 行在 col 7, 15；第 4-6 行在 col 3, 11），当前画成了 2px 宽 `KK`。
4. **硬块阶梯砖 (`hardBlockGrid`)**：原版为 **45° 斜角切边四角浮雕块**，当前画成了平顶方框加 4 个黑点。
5. **问号砖 (`questionGrid`) 与空砖 (`usedBlockGrid`)**：原版底边第 15 行为完整 16px 黑线，问号带右下立体黑阴影。
6. **水管 (`pipeTop*` / `pipeBody*`)**：原版右侧管身具有标志性的**奇偶行交错竖向网点阴影（Checkerboard Vertical Dither）**，当前是死板的纯色竖条。
7. **库巴断桥 (`bowserBridgeGrid`) & 飞鱼木桥 (`bridgeGrid`)**：原版库巴桥是 4 根竖排白顶灰身红底圆柱锁链桥；原版木桥自带绿色绳索护栏与双圆木横截面，当前均画成了扁平薄板。
8. **超级蘑菇 / 1UP 蘑菇 (`mw_SMB_Supermushroom.png`)**：1985 原版受 3 色精灵色板限制，超级蘑菇为**橘黄底伞盖 + 红斑点 + 白脸**，1UP 为**橘黄底伞盖 + 绿斑点 + 白脸**！
9. **水下地面 (`underwaterGroundGrid`)**：原版 `2-2` 水下地面为青绿高光扇贝岩纹（非陆地鹅卵石换色）。

## 4. T07 (`MarioApp/*`)
1. `MetalPixelView.swift:74-77`：片段着色器 `snapped` 加 `0.5` 后再喂给 `nearestSampler` 导致 **0.5 纹素提早跳变偏移**，应改为线性采样器配 `fwidth` 抗锯齿或纯 `(floor(texCoord) + 0.5) / texSize` 最近邻采样。
2. `GameWindowAndMenu.swift:46`：`ghostShadowEnabled` 默认必须改为 `false`，避免正常游玩出现半透明青色幽灵残影破坏 1985 纯净画面！
3. 键盘映射补充红白机直觉键位：`Z = B (加速/火球)` 或保留兼容的同时确保 `X / Space / K` 与 `Z / Shift / J` 顺畅无按键报警音。

## 5. T08 & T09 (`MarioLevels/*` & `MarioAutoPlayer.swift`)
1. `World1And2Levels.swift:414`：`1-2` Warp Zone 横幅在 `mw_SMB_Warpzone.png` 中 `WELCOME TO WARP ZONE!` 位于 `row 6` (`y=96`), 管道上方数字 `4`, `3`, `2` 位于 `row 8.5` (`y=136`)。
2. 开启双向镜头回走后，核查 `1-2` 升降梯井、跳关区顶棚落点、`4-4`/`7-4`/`8-4` 迷宫回环检查点（`passedMazeCols` 在玩家向左走退回检查点左侧时已通过 `filter { $0 <= marioCol }` 自动重装，需确保回退刷怪不重刷库巴）。
