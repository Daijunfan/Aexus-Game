# Track T10 深度自查差距报告（M10：`MarioAudio` + `MarioCLI`）

基于对 1985 原版《超级马里奥兄弟》（Ricoh 2A03 APU 硬件规范与 `smbdis.asm` `$F200..$FFF9` 音效/编曲引擎）逐字节、逐指令对标审计，定位出当前 `MarioAudio` 与 `MarioCLI` 的 **8 项核心失真与验收能力缺口**：

---

## 一、`MarioAudio`（Ricoh 2A03 芯片合成与近藤浩治编曲状态机）硬伤

### 1. APU 5-Step 帧计数器时钟快了整整 2.0 倍（`NES2A03Synthesizer.swift:382`）
- **现状缺陷**：`cyclesPerAPUStep = 3_728.2`，将 **APU 周期（894.89 kHz）** 误当作 **CPU 周期（1.789773 MHz）** 累加（`apuStepCycleAccum += cyclesPerSample`）。
- **听感后果**：Quarter-Frame（包络与三角波线性计数器）运行在 `384 Hz`（应为 `192 Hz`），Half-Frame（长度计数器与硬件滑音 Sweep）运行在 `192 Hz`（应为 `96 Hz`）：
  - 大小马里奥跳跃滑音（Sweep）、顶砖、踩怪、钻管、旗杆滑行音高爬升/下潜速度全部快了 2 倍，跳跃尾音尖锐发飘，旗杆滑行中途提前静音；
  - 吃金币 `B5 -> E6` 余音衰减时间缩短一半（`0.45s` vs 原版 `0.90s` 清脆长尾）；
  - 地上与地下主题曲 Triangle 低音（`$4008 = $1F`）持续时长从 `9.7` 帧腰斩为 `4.8` 帧，导致贝斯单薄干瘪；
  - Noise 军鼓/开镲长度计数器提前一半截断。
- **修复方案**：校准为精确 NTSC CPU 周期 `cyclesPerAPUStep = 7_456.4`（`37,282 CPU cycles / 5 steps`，对应 `192.025 Hz` Quarter-Frame 与 `96.012 Hz` Half-Frame）。

### 2. Triangle 三角波声道在休止符（`0x04`）从不静音，导致地下曲/水下曲/过场曲低音持续拖长音（`NES2A03Synthesizer.swift:1277-1288`）
- **现状缺陷**：`stepMusicChannels()` 调用 `dumpFreqRegs(channel: 3, noteOffset: b)` 时丢弃了 `isRest` 返回值，既未在 `b == 0x04` 时向 `$4008` 写入 `0x00` 关断线性计数器，反而在水下/城堡/Game Over/过关等曲目中执行 `triangle.writeControl(0xFF)`（无限延音）！同时缺少非休止符默认回写 `0x1F` 分支。
- **听感后果**：`1-2` 地下曲标志性的六连音后 `54` 帧留白、水下华尔兹开篇 `128` 帧留白、`Game Over`、`Time Running Out` 等休止区间内，三角波一直在拖前一个音的嗡嗡底噪。
- **修复方案**：严格复刻 `smbdis.asm` `HandleTriangleMusic -> SetTriCtl`：`isRest == true` 时立即执行无爆音静默门控（保持当前 4-bit 台阶消除直流跳变 POP 音，同时清零 `linearCounter` 与 `$4008`）；`isRest == false` 时按曲目掩码精确写入 `0xFF` / `0x0F` / `0x1F`（含无 `0x8x` 前缀的连续音符恢复）。

### 3. 死亡曲（`playerDown`）Square 1 滑音标志 `altRegContentFlag = 0x94` 未在休止符清零，导致整首死亡曲和声走音下坠（`NES2A03Synthesizer.swift:1222-1251`）
- **现状缺陷**：`DeathMusData` 开头的 `0x00` 触发 `altRegContentFlag = 0x94`（用于死亡瞬间前 9 帧 `A#4-B4-C5` 的标志性滑音），但第 4 个音 `0x45`（27 帧休止符）时未清零 `altRegContentFlag`，且每帧重复写 `pulse1.writeSweep(0x94)`，导致后续主旋律 `B4-F5-F5-F5-E5-D5-C5` 的 Square 1 三度和声全程以每帧 1 半音向下滑音跑调！此外 `DeathMusic` 休止符向脉冲声道写了 `0x82` 而非静音 `0x90`。
- **修复方案**：在 `isRest` 时向 `$4000`/`$4004` 写入 `0x90` 立即静音并清零 `altRegContentFlag = 0`；非休止符且 `altRegContentFlag != 0` 时仅在起音帧写入 `ctrl = 0x83, sweep = altRegContentFlag`，不在每帧重置 `sweepReloadFlag`。

### 4. 城堡过关曲（`castleClear`）休止符被包络表 `[0] = 0x98` 覆盖导致休止不断音（`NES2A03Synthesizer.swift:1203-1209, 1244-1249`）
- **现状缺陷**：`EndOfCastleMusicEnvData[0]` 为 `0x98`（音量 8 延音）。原版 `smbdis.asm` 在 `EnvelopeDataCtrl == 0` 时直接 `BEQ NoEnv` 跳过写寄存器以维持休止符的 `0x90`；现有代码在 `sq2EnvelopeCtrl == 0` 时仍每帧强写 `loadMusicEnvelopeByte(0)`，把 `C5(24)` 后的 `R(24)` 休止符强行打开为音量 8。
- **修复方案**：严格对齐 `smbdis.asm`，仅当 `sq2EnvelopeCtrl > 0` / `sq1EnvelopeCtrl > 0` 时递减并更新包络寄存器。

### 5. Hurry Up 警告号角被 64 帧截断 + `1.06x` 伪时钟二次加速破坏音准与音效时值（`NES2A03Synthesizer.swift:465-514, 1356`）
- **现状缺陷**：
  1. 原版 `TimeRunningOut` 号角实长 `168` 帧（`2.8s`，三组半音阶上行），但外部调用 `setTrack(.none)` + `64` 帧后切回 `setTrack(track, hurryUp: true)` 会将号角腰斩在第 2 句开头；
  2. `renderInto` 额外叠加了 `hurryClockScale = 1.06`，不仅偏离原版 `NoteLengthTblAdder = 0x08` 精确的 `1.50x` 提速比，还连带把所有 SFX 音效加速了 6%。
- **修复方案**：移除 `hurryClockScale = 1.06`，100% 依靠原版 ROM `noteLengthTblAdder = 0x08` 变速；在 `NES2A03Core` 内部保护正在播放的 `eventTimeRunningOutMusic` 不被提前重入的同区域 `setTrack(..., hurryUp: true)` 或瞬态 `.none` 截断，记忆目标 `areaMusicBufferAlt` 待 3 句号角完整播完后无缝切入加速区域曲。

### 6. Noise 打击乐开镲（`beat == 0x30`）采用恒定高音量 `0x1C` 矩形硬切，掩盖水下华尔兹与 1-1 前奏旋律（`NES2A03Synthesizer.swift:1312-1324`）
- **现状缺陷**：`beat == 0x30`（10 half-frames = `104ms`）使用 `0x1C` 恒定音量 12 直至尾帧突降为 0，听感像白噪方波块。
- **修复方案**：按原版硬件包络特性切换为硬件衰减包络（起音饱满瞬态、自然指数衰减收尾），使 `1-1` 前奏、`1-1` 主歌军鼓与 `2-2` 水下刷子鼓清脆透亮不糊旋律。

---

## 二、`MarioCLI` 离屏审图预设与双向往回走自动化验收缺口

### 7. `snapshot --scene` 预设覆盖不全，缺少关键找茬场景与批量套件导出（`MarioCLI/main.swift:564-762`）
- **现状缺陷**：缺少 `1-1` 水管群与食人花（`pipes` / `w1_1_pipes`）、隐藏 1-UP 绿蘑菇（`hidden_1up`）、`1-3` 树顶天秤平台（`athletic`）、`1-4` 库巴断桥瞬间（`bridge_collapse`）、HUD 特写校验态（`hud`）、`Game Over` / `Time Up` 黑屏过场页、双向回卷实拍（`backtrack`）以及一键批量导出全部验收图的能力。
- **修复方案**：在不破坏 `OLD_GAMES_SPEC.md` 任何现有参数与 `--json` 结构的前提下，补齐上述全部 `--scene` 预设并新增 `snapshot-suite`（及 `snapshot --scene all --out <dir>`）批量离屏出图。

### 8. 缺少自动化“双向往回走”实测子命令与场景（`MarioCLI/main.swift:81-115, 193-273`）
- **现状缺陷**：Manager 无法通过单条 CLI 命令定量验证“向右推进滚屏 -> 大幅往左回走回卷镜头 -> 再次向右推进过关”全流程是否顺畅无左锁、无穿墙、无假刷怪、无砖块重置。
- **修复方案**：新增 `super-mario backtrack-check [--level <1-1..8-4|all>] [--out-dir <dir>] [--scale 2] [--json]` 子命令，并在 `simulate --scenario backtrack` 中原生支持双向往返实测与 `--json` 量化指标输出。
