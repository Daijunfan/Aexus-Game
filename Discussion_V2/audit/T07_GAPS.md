# T07 (MarioApp: Window, Metal Pixel Scaling, Native Menu & Input) 深度自主找茬报告 — Member M7

审计范围：
- `Sources/MarioApp/GameWindowAndMenu.swift`
- `Sources/MarioApp/MetalPixelView.swift`
- `Sources/MarioApp/InputAndGamepadManager.swift`
- `Sources/MarioApp/main.swift`

对照 1985 NES 原版《超级马里奥兄弟》实机体验、macOS 原生窗口渲染管线与 `OLD_GAMES_SPEC.md` 容器规范，共揪出 **12 项核心硬伤与粗糙失真点**：

---

## 一、Metal 像素采样偏移与非等比黑边硬伤（导致“画面发糊 / 像素不均 / 拉伸宽黑边”）

1. **【致命像素偏移与锯齿抖动】`MetalPixelView.swift:74-77` 片段着色器公式与采样器失配**：
   - 现状：`float2 snapped = floor(texCoord) + clamp((fract(texCoord) - 0.5) / fw + 0.5, 0.0, 1.0);` 后接 `.nearest` 采样器 `frameTex.sample(nearestSampler, (snapped + 0.0001) / texSize)`。
   - 根因：经典亚像素锐化公式要求先减去半像素偏移（`p = texCoord - 0.5`，使边界落在整数纹素交界处、中心落在 `k + 0.5`）并配合 **`.linear`** 采样器做单设备像素接缝抗锯齿。原实现漏掉了 `- 0.5` 且喂给 `.nearest` 采样器并加 `+ 0.0001`，导致**每个 NES 像素的右半边/下半边（`fract > 0.5`）全部越界采样到相邻下一像素**！全屏画面整体向左上错位半个 NES 像素，最左列与最顶行被裁掉一半，非整数缩放时出现 5px/7px 宽窄不一的像素列抖动。
   - 修复：整数倍视口缩放时直接走纯净零偏移纹素中心精确最近邻采样（100% 刀割级硬像素）；非整数自由拖拽缩放时采用精确 `p = texCoord - 0.5` + `(floor(p) + 0.5 + clamp((fract(p) - 0.5) / fw + 0.5, 0.0, 1.0)) / texSize` 配合双采样器（`.nearest` + `.linear`），彻底消除半像素偏移、模糊与卷轴水波纹。

2. **【窗口自由拉伸产生巨幅怪异黑边】`GameWindowAndMenu.swift:122-148` 未锁定 `contentAspectRatio`**：
   - 现状：窗口带 `.resizable` 但未设置 `win.contentAspectRatio = NSSize(width: 256, height: 240)`，玩家拖拽窗口边缘可拉成任意扁宽/细长比例，两侧或上下出现大块突兀黑边；退出全屏后也未恢复比例约束。
   - 修复：在窗口模式下严格锁定 `contentAspectRatio = NSSize(width: 256, height: 240)`，并在 `windowDidExitFullScreen` 自动恢复；全屏模式下自动居中 256:240 视口并用纯黑清屏。同时根据主屏幕 `visibleFrame` 自适应默认整数倍尺寸（大屏 4x `1024×960` / 常规屏 3x `768×720`），确保绝不超出屏幕。

3. **【标题栏与顶部 HUD 零遮挡保障】`GameWindowAndMenu.swift:131-148`**：
   - 严禁启用 `.fullSizeContentView`，显式设置 `titlebarAppearsTransparent = false`，保证 `contentView` 完整位于系统标题栏正下方，顶部 `MARIO / WORLD / TIME`（y=16..31）拥有完整 16 NES 像素天际留白，绝不被红黄绿交通灯或标题栏遮挡 1px。

4. **【软件回退层缩放与 CRT 扫描线硬编码 3x】`MetalPixelView.swift:276-280` & `78-84`**：
   - 现状：CoreGraphics 回退路径硬编码 `scale: 3`，且 Metal CRT 扫描线采用生硬阈值阶跃 `rowPhase > 0.68 ? 0.76 : 1.0`，在非整数缩放时会出现扫描线摩尔纹（Moiré条纹）。
   - 修复：Metal 扫描线改为与 240 行扫描相位对齐的平滑余弦荧光粉衰减曲线（高倍率清晰、低倍率自动柔和防摩尔纹），CoreGraphics 回退动态匹配当前视图整数倍率。

---

## 二、破坏原版沉浸感的默认设置与山寨 UI 覆盖问题

5. **【默认开启幽灵残影污染原版画面】`GameWindowAndMenu.swift:46` (`ghostShadowEnabled = true`)**：
   - 现状：`ghostShadowEnabled` 默认设为 `true`！一旦玩家通关过一次（或本地库已有回放），再次游玩 1-1 时画面上默认一直飘着一个半透明青蓝色幽灵马里奥，严重破坏 1985 红白机纯净原版观感。
   - 修复：将 `ghostShadowEnabled` **默认改为 `false`（OFF）**！仅在玩家通过菜单栏 `View -> Ghost Shadow`（`⌘G`）或像素设置菜单主动开启时才显示竞速残影。

6. **【暂停即弹出满屏 9 行现代设置框遮挡画面】`GameWindowAndMenu.swift:423-441, 649-662`**：
   - 现状：1985 原版按 `Start` 暂停时只有清脆四音提示与纯净定格画面；当前一按暂停就强行遮暗全屏并弹出 236×162 的 9 行大菜单，且在游戏进行中按 `Enter / Return`（NES `Start` 键）竟然完全无法暂停！
   - 修复：
     - **支持两段式纯净暂停体验**：在正常游玩/爬藤时按 `Return / Enter`（原版 `Start` 键）或 `P` 进入**经典 1985 纯净定格暂停**（播放暂停音效、静音 BGM、向 `simulation.pauseMenuItems` 传入空数组 `[]` 保持画面干净无遮挡，再按 `Return / P` 立即恢复游玩）；按 `Esc` / `Tab`（或在暂停态按方向键/`Tab`，或菜单栏选择 `Retro Options Menu`）呼出精简像素选项菜单！
     - 同时确保无论 T06 的 `NESFrameRenderer` 是否区分空 `pauseMenuItems`，像素菜单条目都精简干练、全大写红白机风格，无截断越界。

7. **【缺失“1985 单向镜头锁定”可选开关 & 原生选关子菜单】`GameWindowAndMenu.swift:166-256`**：
   - 现状：菜单栏没有 `1985 One-Way Camera Lock` 开关，没有原生 32 关（World 1-1..8-4）快速选关子菜单，且所有开关菜单项（Scale 2x/3x/4x/5x、CRT Scanlines、Ghost Shadow、Mute）均无 `✓` 勾选状态反馈（未实现 `NSMenuItemValidation` / 状态同步）。
   - 修复：
     - 新增 **“1985 One-Way Camera Lock”**（快捷键 `⌘K` 及像素选项 `CAMERA: FREE / 1985`），**默认关闭（`false`，即默认丝滑双向自由回走）**，并与 T01 `GameSimulation.classicOneWayCamera` 双向同步。
     - 在 `Game` 菜单下新增 `Select Stage` 二级菜单（按 `World 1`..`World 8` 分组列出全部 `1-1`..`8-4` 关卡并实时勾选当前关），在 `View` 菜单补齐 `2x (512×480)` / `3x (768×720)` / `4x (1024×960)` / `5x (1280×1200)`，所有开关项实时显示原生 `✓` 勾选标记。
     - 修复 `⌘M` 与系统最小化快捷键潜在冲突（保留 `Mute / Unmute Audio` `⌘M` 的同时在 `Window` 菜单提供标准窗口控制）。

---

## 三、操控手感、吞键与系统报错音（Beep）硬伤

8. **【未绑定按键与长按快捷键触发系统 `NSBeep()` 咚咚报错音】`MetalPixelView.swift:347-352` & `InputAndGamepadManager.swift:95, 163`**：
   - 现状：玩家误触任意未绑定键、在暂停态按 `X/J/Backspace`、或长按 `⌘S` 触发自动连发（`event.isARepeat` 返回 `false`）时，`MetalPixelView.keyDown` 调用 `super.keyDown(with: event)`，直接触发 macOS 刺耳的系统警告音 `NSBeep()`！
   - 修复：在 `MetalPixelView.keyDown` 中对所有非系统菜单组合键一律静默吞掉，**绝不调用 `super.keyDown` 触发 `NSBeep()`**；暂停态支持按 `Backspace / X / J` 返回或取消暂停。

9. **【小于 16.6ms 的快速点按跳跃/发射火球被吞键】`InputAndGamepadManager.swift:167-181`**：
   - 现状：仅用 `heldKeyCodes` 集合记录当前按下键。在 120Hz ProMotion 屏幕或帧间微抖动时，玩家快速轻点跳跃键（`keyDown` 与 `keyUp` 落在同一个 16.64ms NES tick 之前），`keyUp` 提前把键删掉，导致 `pollFrameInput` 完全漏掉这次起跳！
   - 修复：引入帧内脉冲锁存 `latchedKeyCodesThisTick`，任何非重复 `keyDown` 同时写入 `heldKeyCodes` 与 `latchedKeyCodesThisTick`，`keyUp` 仅移除 `heldKeyCodes`，每推进一帧物理采样 `heldKeyCodes.union(latchedKeyCodesThisTick)` 后清空锁存，实现 **0% 吞键率**，小跳（Short Hop）极其跟手灵敏！

10. **【左右反向急停 SOCD 同时归零导致转身卡顿】`InputAndGamepadManager.swift:198-200`**：
    - 现状：键盘右跑切左急停时，右手尚未完全抬起、左手已按下（重叠 1~3 帧），原代码 `buttons.remove([.left, .right])` 把左右输入同时清零变成空档滑行，吃掉急停（Skid）响应帧！
    - 修复：为键盘水平/垂直方向实现 **后按优先（Last-Input-Wins SOCD）** 栈追踪：右跑按左立即输出 `.left` 触发丝滑急停转身，松开左键若右键仍按住则无缝恢复 `.right`！

11. **【打开顶部菜单栏或切换应用导致方向键卡死一直往前跑】`GameWindowAndMenu.swift:106`**：
    - 现状：仅监听了 `windowDidResignKey`，未监听 `applicationDidResignActive`、`windowWillMiniaturize` 与 `NSMenu.didBeginTrackingNotification`。玩家按住右键跑步时点击顶部菜单栏，`keyUp` 被菜单追踪吞掉，角色松手后仍自动狂奔掉坑！
    - 修复：全覆盖监听应用失活、窗口失焦、最小化及 `NSMenu` 打开/结束通知，自动清空按住状态并重置帧计时器 `lastFrameTimestamp` 防卡顿补帧暴冲。

12. **【暂停恢复音频衔接与无头自检增强】`GameWindowAndMenu.swift:423-441, 786-859`**：
    - 现状：从暂停恢复时需等下一帧才恢复曲目，暂停菜单选关未保持状态提示清理；`--self-test` 未覆盖双向镜头切换、输入锁存与像素缩放校验。
    - 修复：完善暂停/恢复音效与曲目无缝切换，强化 `--self-test` 100% 静默后台验证（严格保持 `NSApplication.ActivationPolicy.prohibited`，零窗口、零发声、退出码 0）。
