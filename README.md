# Old Games

原生 macOS 游戏大厅，使用 Swift 6、AppKit、SwiftUI、CoreGraphics、Metal、GameController、AVAudioEngine 和 SQLite。20 个 SwiftPM 卡带包直接链接进 Old Games。已有独立游戏仍按根目录的 OLD_GAMES_SPEC.md 自动发现，可单独启动或使用其打包脚本构建。

## 游玩

在游戏库中按类别筛选，或输入中文、英文、拼音和别名搜索。点击卡带的 PLAY 打开独立窗口。方向键、空格/Z 和 X 控制第一位玩家，支持双人的卡带使用 WASD、F 和 G 控制第二位玩家。支持指针的玩法使用鼠标，支持方向控制的玩法也可使用手柄的方向键和 A/B。具体操作显示在窗口底部。

回车开始或继续，P 暂停，R 重开，1–3 选择挑战。F5 存档，F9 恢复。游戏在本机 SQLite 中保存最高分、所选关卡与手动存档。卡带以每秒 120 次的固定步长模拟，显示刷新率由屏幕与系统调度决定。

## CLI

```zsh
old-games list --json
old-games search 黄金矿工
old-games launch pack09-03
old-games launch pack09-03 --self-test
old-games playtest-all --json
old-games snapshot-game pack09-03 --level 2 --tick 90 --scale 2 --out gold-miner.png
old-games ui-snapshot --scene category --category board --theme both --scale 2 --out snapshots
old-games inspect super-mario --json
old-games scan --json
old-games build fireboy-watergirl
old-games favorite super-mario --on
old-games stats --json
old-games doctor --json
```

## 开发与验收

卡带注册入口位于 Sources/Pack01 至 Sources/Pack20 的 PackXXGames.all。Sources/OldGamesArcade/Catalog.swift 保存双语目录和逐款玩法目标。OldGamesArcadeCore 定义固定步长会话、绘图、输入、音频事件、存档和无头渲染。大厅、游戏窗口和 CLI 共享这些入口。

```zsh
swift build
swift test
swift run old-games playtest-all
./scripts/package_app.sh
```

playtest-all 逐款比较有输入与空闲对照的规则状态和画面，检查暂停、读档、重开、选关和退出。返回非零状态表示至少一项失败。安装脚本先构建、签名并验证暂存产物，再切换应用和 CLI，并核对安装目录里的实际卡带集合。
