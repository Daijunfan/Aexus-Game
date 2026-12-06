# Tank Classics

macOS 原生坦克游戏合集。大厅收录 4 款 FC/NES 原版 ROM 和 14 款 Flash 游戏，使用随包的 JSNES 与 Ruffle 离线运行。

## 边玩边调

战斗中点击工具栏「秘籍」可单独切换本作支持的项目。⌘G 切换整组常驻秘籍，⌘R 重新开始。⌘/ 打开独立「操控指南」。两个辅助窗口都支持滚动和调整大小，点击面板时主游戏继续运行。L3 + R3 切换手柄工具栏导航，左右选项、A 确认、B 返回。

| 作品 | 操作与秘籍 |
| --- | --- |
| 坦克大战 1985、90 坦克、导弹坦克 | 1P 使用 WASD 和 J/K 或空格，2P 使用方向键和右 Shift、/ 或句点。两位玩家的生命独立。支持护盾、穿钢弹、基地钢墙、10 秒敌人冻结和分别 35、50、50 关直达。 |
| 钢铁坦克 | 独立战役使用生命、装甲和四种特种弹药开关。 |
| 坦克动荡 | 1P 用 ESDF 和 Q，2P 用方向键和 M，3P 用鼠标移动和左键开火。第三手柄可控制指针。 |
| 其余 Flash | 操作与秘籍按作品列出。升级资源包括金钱、经验、泡泡或组装点数。菜单只列出游戏实际支持的项目。 |

两种 Flash 模式运行同一个 live.swf。存档用的原始 SWF 和 ROM 都有独立的 SHA-256 记录。完整逐作配置见 OriginalPlayer/catalog.json。资源和渲染后端均随应用安装。

## 构建与验证

在 macOS 上运行以下命令。打包脚本生成图标、离屏截图，检查候选包内的每个游戏和两种启动模式，通过后安装到 /Applications/Tank Classics.app 和 ~/.local/bin/tank-classics。

```sh
swift test -c release
node scripts/nes/verify-live.cjs
(cd scripts/verify_original && npm ci)
node scripts/verify_original/manager_verify.cjs
scripts/package_app.sh
tank-classics --version
tank-classics --self-test --game battle-city-1985
tank-classics verify-catalog --json
tank-classics list-games --json
tank-classics game-info --game tank-trouble --mode god --json
```

Flash 可复现构建使用 JDK、Python 3 和 FFDec 26.6。运行时无需这些工具。

```sh
python3 scripts/swf/live/build.py --ffdec /path/to/ffdec
python3 -B scripts/verify_original/flash-effects.py --ffdec /path/to/ffdec
```
