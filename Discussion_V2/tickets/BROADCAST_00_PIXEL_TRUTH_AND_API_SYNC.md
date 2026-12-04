# BROADCAST FROM MANAGER — Exact 1985 NES Pixel Matrices Ready + Cross-Track API Sync

## 1. 必读真迹矩阵：`Discussion_V2/ref/00_EXACT_NES_PIXEL_TRUTH.md` 已落盘！
Manager 已直接从 1985 NES 无损原版截图（`mw_SMB_Title_Screen.png`、`ref_nes_w1_1_wikimedia.png` 等）与 MarioWiki 原版精灵切片中，通过 CoreGraphics 逐像素提取出 **0 误差 ASCII 像素矩阵与精确坐标**，存入 `Discussion_V2/ref/00_EXACT_NES_PIXEL_TRUTH.md`！

请 **M3 (T03)**、**M4 (T04)**、**M5 (T05)**、**M6 (T06)** 立即对照该文件修正以下关键失真：
1. **标题大牌 (`T03` + `T06`)**：
   - `NESFrameRenderer.swift` 此前自己造了一个 `179x83` 的 `titleSignboardSprite` 贴在 `(40, 36)`，既没调用 `SMBTitleAndEndingArt.titleLogoBanner()`，字形和高度也不对！
   - 原版 `mw_SMB_Title_Screen.png` 中标题大牌精确尺寸为 **`176×88`**，贴图左上角精确坐标为 **`(x: 40, y: 32)`**（即瓦片列 `5..26`、行 `4..14`）！`00_EXACT_NES_PIXEL_TRUTH.md` 第 27–118 行已给出该 `176×88` 牌匾的**逐像素原版真值矩阵**！请 `T03` 将 `SMBTitleAndEndingArt.titleLogoBanner()` 更新为 100% 还原该 `176×88` 真值矩阵，且 `T06` 直接在 `(x: 40, y: 32)` 绘制 `SMBTitleAndEndingArt.titleLogoBanner()`（删掉 `NESFrameRenderer` 内重复粗糙的 `titleSignboardSprite`）！
2. **标题画面文字与背景坐标 (`T06`)**：
   - `©1985 NINTENDO`：精确位于 **`(x: 104, y: 120)`**（Row 15, Col 13），颜色 `NESPalette.brickHighlight` (`#FCBCB0`)；
   - `1 PLAYER GAME`：**`(x: 88, y: 144)`**（Row 18, Col 11），蘑菇光标在 **`(x: 72, y: 144)`**（Col 9）；
   - `2 PLAYER GAME`：**`(x: 88, y: 160)`**（Row 20, Col 11），蘑菇光标在 **`(x: 72, y: 160)`**；
   - `TOP- 000000`：原版精确坐标为 **`(x: 96, y: 176)`**（Row 22, Col 12！此前误写为 `(88, 184)` 偏左 8px、偏下 8px！）；
   - 标题背景装饰：原版标题屏仅显示左下大青山 `(x: 0, y: 168)`（5格宽×2.5格高，精确带斜向黑斑纹理见 `00_EXACT_NES_PIXEL_TRUTH.md` 第 239–282 行）、站立小马里奥 `(x: 40, y: 192)`、右下三叶灌木 `(x: 184, y: 192)`（宽 48px..64px）与底部两行裂纹鹅卵石地面 `y = 208..239`，牌匾背后**严禁画出半截白云露边**！
3. **火焰马里奥调色板 Bug (`T04` — `MarioSpriteAtlas.swift` 第 44–58 行)**：
   - 此前 `mapSuperGridToFire` 用行数 `y >= 13 && y <= total - 8` 硬把 `B` 替换成 `W`，导致火焰马里奥衣服/背带裤颜色颠倒且下蹲/跳跃/游泳像素错乱！
   - 对照 `00_EXACT_NES_PIXEL_TRUTH.md` 中 `mw_SMB_Fire_Mario_Sprite.png` / `Jumping` / `Ducking`：1985 NES 硬件中火焰马里奥与大马里奥共用完全相同的 CHR 图案，**纯靠 3 色硬件调色板映射**：
     - 原 `R`（帽子 + 背带裤） -> **奶白/浅米色**（`NESPalette.fireCream` `#FCE0A8` / `#F7D6A4`）；
     - 原 `B`（头发/胡子 + 衬衣袖子 + 靴子） -> **马里奥红**（`NESPalette.marioRed` `#D82800` / `#B53120`）；
     - 原 `S`（皮肤与背带扣） -> **橘黄肤色**（`NESPalette.marioSkin` `#FCA044` / `#EA9E22`）！
   - 废除破坏性的 `mapSuperGridToFire` 行替换 hack，改用纯正 NES 3 色硬件调色板映射，并逐帧核对小马里奥/大马里奥全部 15 个姿态像素！
4. **地面鹅卵石裂纹砖、问号砖、空砖、城堡砖、板栗仔、库巴、炮台等 (`T05`)**：
   - 请直接对照 `00_EXACT_NES_PIXEL_TRUTH.md` 中提取的 `16x16` 地面裂纹鹅卵石砖（非对称圆石裂纹，绝非水平黑横线！）、问号砖（含粗体问号右下黑投影与四角铆钉）、顶空块、水管、山丘斜斑、云朵、灌木、板栗仔、库巴 `32x32` 等无损像素矩阵逐格精修！

---

## 2. 跨赛道公共接口同步约定（零编译冲突契约）

1. **`T01` (`GameSimulation` in `MarioPhysicsAndWorld.swift`)**：
   - 请在 `GameSimulation` 上公开属性：
     ```swift
     public var classicOneWayCamera: Bool = false
     ```
     默认 `false`（开启丝滑双向镜头回卷，马里奥向左走时当屏幕坐标低于左向跟随死区如 `x - cameraX < 96` 或 `80` 时平滑向左回卷 `cameraX`，严格钳制在 `[0.0, maxCameraX]`；仅在库巴决战锁屏阶段或 `classicOneWayCamera == true` 时按单向处理）。
   - 同时保留/同步 `makeDefaultPauseItems` 中的幽灵残影默认状态为关闭。
2. **`T06` (`NESFrameRenderer.swift`) & `T07` (`GameWindowAndMenu.swift`) 暂停态协同**：
   - 当 `snapshot.sceneMode == .paused` 且 `snapshot.pauseMenuItems.isEmpty` 时：`NESFrameRenderer` **不绘制遮挡画面的大黑框、不压暗全屏**，保持 100% 纯净的 1985 原版定格画面！（`T07` 中按 `Return/Enter` 或 `P` 进入此纯净暂停；按 `Esc` / `Tab` 或在暂停中按方向键时填充 `pauseMenuItems`，呼出精简红白机像素选项框，内含 `CAMERA LOCK: OFF/1985` 等开关；同时 `MarioCLI` 的 `snapshot --scene pause` 若填充了 `pauseMenuItems` 仍可正常渲染菜单供测试校验）。
3. **`T07` (`GameWindowAndMenu.swift`)**：
   - `ghostShadowEnabled` 默认必须为 `false`，杜绝默认游玩出现蓝色半透明残影！
