# Double Edged · 双刃战士 (macOS Native Offline Edition)

100% 真实 2009 Nitrome 原版架构（`Original SWF + Offline Ruffle WASM + Swift 6 Native Shell`）离线复刻版，完整收录古希腊三界 12 关、8 大神兵、猛虎坐骑、6 大神话 Boss（迈达斯、塔罗斯、弥诺陶洛斯、赫拉克勒斯、美杜莎、比蒙巨兽）与 Lee Nicklen 59 段原声配乐。

## 核心特性

- **断网纯离线秒进原版**：解包官方 `Main_Archive0` 原版 SWF，彻底剥离域名锁（`Lock.urlLock` / `NitromeGame.isAtURL`）与失效外链，配备 `doubleedged-local://` 零外联 CSP 容器。
- **免重启实时作弊器（`DEBridge`）**：顶部原生工具栏与菜单栏随时开关且绝不重启游戏：
  - `⌘1` **双人无限生命**（不掉血不死、自动加速挣脱石化/金像，双人终局公主决斗自动礼让胜负）
  - `⌘2` **武器永不损坏**（受击绝不掉武器、地面神兵不闪烁消失、红色怒气槽常满随时放必杀）
  - `⌘3` **一击必杀**（100% 兼容塔罗斯崩塌与比蒙垂头斩眼等全部 Boss 过场，关闭时无损恢复未击杀怪物原血量）
  - `⌘U` **全 12 关自由解锁与单/双人直达选关**
- **双人同屏零鬼键 & 双手柄支持**：物理键码级拦截归一化，彻底免疫中文输入法（`，` / `。`）与 macOS 长按重音弹窗，支持双 `GCController` 无线手柄即插即用。
- **独立非激活出招图鉴窗（`⌘/`）**：基于 `.nonactivatingPanel` 悬浮面板与 SwiftUI 分区卡片 + 等宽圆角键帽，浏览、滚动或点击跳关绝不暂停主游戏或抢占键盘焦点。

## 构建与校验

```bash
# 运行 Swift 6 单元测试与无头 Chrome 实机自动化测试
swift test
node scripts/verify_original/verify_headless.mjs

# 打包并静默签名安装至 /Applications/Double Edged.app 与 ~/.local/bin/double-edged
chmod +x scripts/package_app.sh
./scripts/package_app.sh

# 运行全链路静默自检
/Applications/Double\ Edged.app/Contents/MacOS/DoubleEdgedApp --self-test
~/.local/bin/double-edged verify-game --json
```
