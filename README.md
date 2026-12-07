# Pirate Legion Treasure for macOS

原生 macOS 版 2008 Nitrome《Mutiny》（4399《海盗军团抢宝藏》）。Swift 6 原生窗口通过 `WKWebView` + `mutiny-local://` 离线协议托管内置 Ruffle WASM 与单一可控 `live.swf`（基于 100% 原始 `original.swf` 构建双向 `ExternalInterface` 实时桥），并通过 `AVAudioEngine` 立体声桥输出 Dave Cowen 原作配乐。纯离线零外链，支持 macOS 14+。

## 核心特性
- **免重启实时作弊器（0 重载 · 0 丢当前战局）**：
  - **己方无限生命（`⌘1`）**：1P 红衣海盗军团承受炮弹、炸药、朗姆酒地面火焰（`SweepingFlame`）、巨石、船锚、地雷与滔天海啸零扣血；回合中关闭即刻恢复正常受击扣血。
  - **全 15 种原版武器无限弹药（`⌘2`）**：回合内实时赋予全部 15 种武器无限备弹（`∞`）；关闭即刻还原各海盗开局前真实弹药库存，并支持 `⌘G` 一键双开/全关。
  - **全 33 关一键解锁与直达选关（`⌘U` / `⌘L` / `⇧⌘L`）**：实时解锁单人宝藏地图全部 15 关（`1..15`）与双人同屏竞技场全部 18 关（`16..33`），顶栏「选关直达 ▾」可零重载跳入任意关卡直接开战。[AVM1 实时桥原理](scripts/swf/README.md)
- **独立不冻结游戏的「15 种武器与双人键位」辅助窗口（`⌘/`）**：
  - 采用非激活 `NSPanel`（`canBecomeKey == false`，`.nonactivatingPanel`）+ 原生 SwiftUI 卡片与圆角按键帽展示 5×3 武器抽屉槽位、15 种武器抛物线技巧及单/双人同屏热座键位；打开、筛选与滚动时主游戏保持 25 fps 满速运行零冻结。

## 命令行
```sh
pirate-legion-treasure info --json
pirate-legion-treasure verify-game --json
pirate-legion-treasure self-test
pirate-legion-treasure audio-check --json
pirate-legion-treasure snapshot --mode god --out /tmp/mutiny_god.png
pirate-legion-treasure launch --god-mode --level 15
```

## 测试与打包
```sh
swift test
node scripts/verify_original/verify_mutiny.mjs
./scripts/package_app.sh
```
