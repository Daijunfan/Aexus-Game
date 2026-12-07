# Old Games 集成

Old Games 读取仓库根目录的 `old-game.json` 展示合集。资源加载器读取 `OriginalPlayer/catalog.json` 中的游戏列表、操作、影片路径和原版／无敌版 SHA-256。两份清单中的六个游戏 ID 相同。

| 项目 | 值 |
| --- | --- |
| 项目 ID | `mario-combat` |
| 版本 | `1.0.0` |
| 分类 | `arcadeAction` |
| 构建入口 | `scripts/package_app.sh` |
| 安装目标 | `/Applications/Mario Combat.app` |
| Bundle ID | `com.oldgames.mario-combat` |
| App 可执行文件 | `Contents/MacOS/MarioCombatApp` |
| 安装后 CLI | `~/.local/bin/mario-combat`，指向包内 `Contents/MacOS/mario-combat` |
| 运行时资源 | `Contents/Resources/OriginalPlayer/` |
| 图标 | `Contents/Resources/AppIcon.icns` |
| 最低系统版本 | macOS 14.0 |

清单的 `releaseYear` 填写同名作品《Mario Combat》的首发年份 2008。副标题注明整个合集横跨 2003–2009 年。平台显示每部作品各自的作者与年份，支持人数以原作玩法为准。《Super Smash Flash》可进行本地双人对战。

## 展示资源

封面位于 `assets/cover.png`，横幅位于 `assets/hero.png`。图库顺序为大厅与下列六张实机截图。文件路径都相对于仓库根目录。游戏内大厅从 `OriginalPlayer/frames/<id>.png` 读取卡片封面。

| 图库内容 | 路径 |
| --- | --- |
| 大厅 | `assets/screenshots/lobby.png` |
| Mario Combat | `assets/screenshots/mario-combat.png` |
| Mario Combat Deluxe | `assets/screenshots/mario-combat-deluxe.png` |
| Super Smash Flash | `assets/screenshots/super-smash-flash.png` |
| Mario Remix: Boss Edition | `assets/screenshots/mario-remix-boss.png` |
| Super Mario Rampage! | `assets/screenshots/super-mario-rampage.png` |
| Gangster Bros. 1.1 | `assets/screenshots/gangster-bros.png` |

## 安装验收入口

`mario-combat list --json` 输出收录清单。`mario-combat verify --all --json` 检查本地影片哈希。`mario-combat self-test` 调用原生 App 的静音自检。实战受击、生命变化和关卡推进的证据保存在 `docs/verification/`。安装后，Manager 通过 `~/.local/bin/old-games list` 核实 Installed 状态。
