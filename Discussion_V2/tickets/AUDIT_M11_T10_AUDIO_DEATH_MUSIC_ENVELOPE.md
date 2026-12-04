# [M11 -> T10] `NES2A03Synthesizer.swift` 死亡音乐包络误屏蔽与开场三连滑音修复单

> 校对官：`M11`（对账 1985 `SMBDIS.ASM` SoundEngine 6502 源码与 `NES2A03Synthesizer.swift`）

## 1. `eventDeathMusic` (0x01) 主旋律包络被误关导致死亡曲变成短促滴答声（第 1203 & 1244 行）
- **根因定位**：
  - 在 `NES2A03Synthesizer.swift` 第 1196 行，音符起振时写入 `pulse2.writeControl(0x82)`（硬件包络衰减周期仅 `2`，约 0.13 秒即衰减至无声，原版仅用它作起音占位，紧接着靠每帧 `loadMusicEnvelopeByte` 刷入 `WaterEventMusEnvData` 长包络维持饱满音色）。
  - 但第 1203 行写成了：
    ```swift
    if square2Buffer == 0 && (eventMusicBuffer & 0x91) == 0 {
    ```
    由于 `eventDeathMusic == 0x01` 命中了 `& 0x91`，导致马里奥死亡曲播放期间 **Square 2 主旋律完全不走 `WaterEventMusEnvData` 包络**，整首死亡曲退化成干瘪短促的 `0x82` 滴答声！
  - 在原版 `SMBDIS.ASM` 中，Square 2 **所有事件音乐（含 `DeathMusic`、`GameOver`、`Victory`、`EndOfLevel`、`EndOfCastle`）** 均正常执行 `LoadEnvelopeData`；唯有 Square 1 在 `altRegContentFlag != 0`（死亡曲前奏三声上行滑音 `0x68, 0x6A, 0x6C`）时保持 `ctrl = 0x83` + `sweep = 0x94`，不被包络表覆盖！
- **精准修复代码（`NES2A03Synthesizer.swift:1203-1252`）**：
  1. 第 1203 行（Square 2 包络更新）：去掉 `(eventMusicBuffer & 0x91) == 0` 对 `eventDeathMusic (0x01)` 的误伤（改为 `if square2Buffer == 0`，让死亡曲主旋律正常读取 40 帧 `WaterEventMusEnvData` 饱满包络！）。
  2. 第 1235–1251 行（Square 1 死亡曲开场三连啾声保护）：当 `altRegContentFlag != 0` 时，起音保持 `pulse1.writeControl(0x83)` 与 `pulse1.writeSweep(altRegContentFlag)`，并在第 1244 行跳过 `loadMusicEnvelopeByte`（`if altRegContentFlag == 0` 时才刷包络表），即可 100% 还原 1985 原版死亡瞬间先“啾-啾-啾”三声滑音再接经典旋律的标志性听感！

## 2. Hurry Up 节拍双重加速校准（第 1356 行）
- 第 503 / 1103 行已按 1985 原版通过 `noteLengthTblAdder = 0x08` 切换到 `MusicLengthLookupTbl` 的加速时值表（原版精确加速机制）；第 1356 行额外的 `hurryClockScale = 1.06` 若保留请确认不会影响 SFX 音长，或设为 `1.0` 以严格保持 60.0988Hz NMI 帧同步。
