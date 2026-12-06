# Pirate Legion Treasure for macOS

原生 macOS 版 2008 Nitrome《Mutiny》（4399《海盗军团抢宝藏》）。Swift 6 原生窗口宿主通过 `WKWebView` + 自定义 `mutiny-local://` 协议离线加载内置 Ruffle WASM 与真实原版 Flash SWF，并通过 `AVAudioEngine` 立体声桥输出 Dave Cowen 原作配乐。纯本地离线运行，适用于 macOS 14 及以上版本。

## 核心特性
- **100% 真实 2008 Nitrome 原版 SWF**：完整保留单人 15 关宝藏地图剧情、双人 18 关同屏对战、全部 15 种原版武器、像素美术与原作音效；通过离线 `spoofSwfUrl` 与零外链守卫彻底解决 Nitrome 域名锁与高分榜外链请求。
- **原版 / 无敌爽玩版一键切换（`⌘G`）**：
  - **经典原版**：100% 未改动原始 `original.swf` 字节。
  - **无敌爽玩版**：由 `scripts/swf/mutiny_patcher.py` 确定性生成的 `god.swf`，1P 红衣海盗承受爆炸/火焰/巨石/船锚/海啸攻击无限生命不掉血，且开局解锁全部 15 种武器无限弹药（`∞`），敌方 AI 正常扣血可击杀通关。[SHA-256 与补丁原理](scripts/swf/README.md)
- **原生 macOS 极简外壳**：顶栏一键切换模式、重开（`⌘R`）、静音（`⌘⌥M`）、内置 15 种武器与双人键位速查浮层（`⌘/`）、全屏锐利缩放与 `GameController` 手柄视角映射。

## 命令行
```sh
pirate-legion-treasure info --json
pirate-legion-treasure verify-game --json
pirate-legion-treasure self-test
pirate-legion-treasure audio-check --json
pirate-legion-treasure snapshot --mode god --out /tmp/mutiny_god.png
pirate-legion-treasure launch --god-mode
```

## 构建与打包
```sh
swift test
./scripts/package_app.sh
```
