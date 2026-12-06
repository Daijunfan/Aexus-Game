# NES 离线模拟器桥与 RAM 金手指引擎（Track-A）

本目录文档说明 `OriginalPlayer/nes/` 与 `OriginalPlayer/nes-host.js` 的离线封装、双人控制映射与实时 RAM 金手指机制。

## 1. 离线运行时清单与 SHA-256

| 文件 | 说明 | SHA-256 |
| :--- | :--- | :--- |
| `OriginalPlayer/nes/jsnes.min.js` | JSNES 离线 UMD 发行包（Apache-2.0，102,334 bytes） | `800915d55e1120bdca7cafb232a0b49fdb44192907da123bc62d8871001f35f2` |
| `OriginalPlayer/nes/LICENSE` | Apache License 2.0 原版许可文件（10,758 bytes） | `530136cec696ac1fcdeb792a77472cb273f9f814ad0ed795dccdc95db7423e0a` |
| `OriginalPlayer/nes-host.js` | 离线 JSNES 舞台宿主桥 + 60.0988 Hz 渲染 + 双人键盘/手柄 + 实时 RAM 金手指引擎 | 见构建清单 |

## 2. 宿主对接契约（`window.tankNesHost` -> `window.tankHost`）

Track-G 的 `OriginalPlayer/host.js` 在识别到 `entry.runtime === "nes"` 时调用：

```js
await window.tankNesHost.mount({
    stage: document.getElementById("stage"),
    entry,         // catalog.json 对应条目（含 id, originalFile, nesCheats）
    mode,          // "original" | "god"
    source,        // 相对路径，如 "./editions/battle-city-1985/original.nes"
    muted,         // 初始静音状态
    silent         // window.tankSilent 诊断无头模式
});
```

挂载完成后，自动填充全局 `window.tankHost`：
- `game`, `mode`, `runtime: "nes"`, `source`, `ready: true`, `error: null`
- `setMuted(bool)` / `mute()` / `restart()` / `key(k)`
- `getCanvas()` -> 返回 `#nes-canvas`（256×240 原始分辨率，CSS `image-rendering: pixelated` 锐利缩放）
- `getMeta()` -> `{ width: 256, height: 240, frameRate: 60.0988, runtime: "nes" }`
- `setController(playerIndex, mask)` / `setNesButton(playerIndex, btn, pressed)` / `setFocus(focused)`
- 诊断辅助接口：`stepFrames(n)`、`readRam(addr)`、`writeRam(addr, val)`、`getCheatState()`

## 3. 音频与静音桥接

- `nes-host.js` 通过无锁 16,384 采样立体声环形缓冲区接收 JSNES `onAudioSample(left, right)`，经 `ScriptProcessorNode(1024, 0, 2)` → `GainNode` → `audioCtx.destination` 输出。
- 当运行于 `Tank Classics.app` 的 `WKWebView` 内时，`audio-bridge.js` 自动拦截 `connect(context.destination)` 并将立体声 Float32 PCM 透传至原生 `AVAudioEngine`（`window.webkit.messageHandlers.tankAudio`）。
- 当 `window.tankSilent === true`（无头自检/截帧）时，关闭音频合成（`emulateSound: false`），不创建 `AudioContext`，并通过 `requestAnimationFrame`（由 Swift `window.tankDisplayTick()` 以 60Hz 驱动）每 tick 精确步进 1 帧。

## 4. 1P / 2P 零鬼键键盘与双蓝牙手柄映射

| 玩家 | 移动 | 开火 (A) | 副键 (B) | Start | Select |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1P** | `W/A/S/D`（单人时方向键亦可） | `J` / `Space` | `K` / `U` / `H` | `Enter` | `Left Shift` / `Tab` |
| **2P** | `↑ ↓ ← →` | `Num1` / `/` / `Right Shift` | `Num2` / `.` / `,` | `NumEnter` / `Backspace` | `Num0` / `\` |

- **智能单/双人方向键分流**：未触发 2P 专属按键或 2 号手柄前，方向键同时兼容 1P；一旦 2P 按下开火/功能键或 2 号蓝牙手柄输入，方向键自动切归 2P 独占，避免单双人互抢。
- **输入源隔离**：键盘、蓝牙手柄与诊断合成按键分别维护独立状态表并按位或合并，松开任一输入源不会误断另一输入源的按住状态；窗口失焦（`setFocus(false)`）时自动清空按键并暂停仿真循环。

## 5. 实时 RAM 金手指引擎（`god` 模式）

当 `mode === "god"` 时，`nes-host.js` 解析 `entry.nesCheats` 并在每一帧 `nes.frame()` 前后执行 RAM 写入（`0x0000`–`0x1FFF` 自动按 2KB 镜像掩码 `addr & 0x07FF` 写入 `nes.cpu.mem`）：

```json
{
  "address": "0x0051",
  "value": 9,
  "label": "P1 无限生命",
  "mode": "set",
  "condition": { "address": "0x0051", "min": 1 }
}
```

支持的 `mode`：
- `"set"`（默认）：无条件锁定为 `value`
- `"min"`：当前值小于 `value` 时补足至 `value`
- `"ifNonZero"`：当前值 `> 0` 且 `< value` 时补足至 `value`（避免在标题界面误改未初始化为 0 的内存单元）
- `"max"`：当前值大于 `value` 时钳制为 `value`

可选 `condition` 支持 `equals`、`notEquals`、`min`、`max`，确保钢板老家、无敌护盾等金手指仅在游戏局内安全生效。
