# Old Games (`Old Games.app` & `old-games` CLI)

基于 **Swift 6 + AppKit / SwiftUI + CoreGraphics + CoreServices FSEvents + SQLite3 WAL + GameController** 构建的 macOS 原生精品怀旧游戏启动台，自动发现并管理 `/Users/djf/develop/CS/Aexus-Game/` 下的全部独立原生复刻作品。

## 核心特性

- **零配置自动发现（`OLD_GAMES_SPEC.md`）**：实时监听 `/Users/djf/develop/CS/Aexus-Game/` 与 `/Applications/`，自动识别已安装 `.app` 与待构建源码项目，无需修改任何游戏源码。
- **智能系列聚合与主题分区**：自动划分「马里奥系列」「植物大战僵尸系列」「经典横版打斗」「双人合作」「坦克与策略战争」「经典神庙与闯关」六大系列专区，支持单款作品跨「双人合作」多维筛选与双语/拼音搜索。
- **单款体积与全局磁盘空间管理**：在详情页与「空间与设置」页实时展示单款 `.app` 实际占用、源码目录体积与 APFS 磁盘剩余可用空间，支持一键干净刷新目录。
- **Apple Arcade 级原生视觉体验**：毛玻璃侧边栏、350pt 全幅 Hero 聚光灯横幅、2x Retina 离屏渲染快照、亮暗双外观自适应与 120Hz 顺滑交互，完整支持蓝牙手柄导航。

## 命令行参考 (`~/.local/bin/old-games`)

```zsh
old-games list
old-games list --series 马里奥系列
old-games list --series 双人合作 --json
old-games search 冰火人
old-games inspect super-mario --json
old-games launch super-mario --self-test
old-games stats
old-games doctor --json
old-games ui-snapshot --scene discover --theme both --scale 2 --out /tmp/snapshots
```

## 构建与测试

```zsh
swift test
./scripts/package_app.sh
```
