# 魂斗罗 & 合金弹头经典合集

Run & Gun Classics 是 macOS 离线游戏合集。大厅内选一款游戏后，可以在游戏旁边打开操作指南与实时金手指。原始卡带、Flash 影片、模拟器和操作说明都随应用安装。首次运行也可以断网游玩。

## 游戏目录

| 编号 | 作品 | 可直达关卡 / 段落 | 人数 |
|---|---|---:|---|
| contra | Contra（美版 NES，1988）| 8 | 1–2 |
| super-c | Super C（美版 NES，1990）| 8 | 1–2 |
| contra-force | Contra Force（美版 NES，1992）| 5 | 1–2 |
| brutal | Metal Slug Brutal | 1 | 1 |
| brutal-2 | Metal Slug Brutal 2 | 2 | 1 |
| commando | Commando | 4 | 1 |
| commando-2 | Commando 2 | 4 | 1 |
| rampage | Metal Slug Rampage | 1 | 1 |
| rampage-2 | Metal Slug Rampage 2 | 2 | 1 |

Flash 部分收录 Brutal、Rampage 和 Miniclip 的 Commando 系列。选关按钮对应当前 SWF 的关卡或战斗段落。启动 Flash 游戏时默认进入第一段战斗，工具栏可以返回原版菜单。

## 操作

| 动作 | 玩家一 | 玩家二 |
|---|---|---|
| FC 移动、瞄准 | WASD | 方向键 |
| FC 射击、跳跃 | J、K | /、. |
| FC 开始、选择 | Return、Tab | Delete（退格）、右 Shift |
| FC 手柄 | 十字键或左摇杆移动，A/X 跳，B/Y 射击，Menu 开始，Options 选择 | 第二支手柄同布局 |
| Commando 瞄准、开火 | 鼠标、左键，或右摇杆、RT | 单人 |

在《魂斗罗》《超级魂斗罗》的标题菜单选择双人模式。《魂斗罗力量》使用原作的小队角色分配。多人输入按玩家合并各设备状态，释放其中一个来源仍保留另一来源按住的按钮。实体键盘可同时报告的按键数取决于其键盘矩阵。

## 实时金手指

FC 可即时补充 30 命、锁定生命、开启闪烁护盾和选关。初代与 Super C 可以在 M、F、L、S 枪之间自由切换并锁定。Contra Force 保留自己的角色和武器升级体系。

Flash 的生命、弹药和命中效果按作品读写原作运行中的对象。Brutal 2 和两部 Commando 有弹药冻结；初代 Brutal 和两部 Rampage 的常规射击本身不消耗弹数。拥有手雷或可耗武器的作品按原作资源处理。原始 ROM 与 SWF 的 SHA-256 在 `Engine/catalog.json`。每次 `--self-test` 都逐款核验。

## 架构与发布

- Swift / AppKit 管理大厅、游戏窗口、GameController 和两个独立的非激活 NSPanel。SwiftUI 绘制图库与按键卡片。
- WKWebView 通过应用内 `rungun-local://game/` 读取 JSNES、Ruffle WASM、卡带和影片。运行时不使用网站、CDN 或回环 HTTP 服务。
- 卡带关卡入口在同一个 JSNES 实例上切换。初代使用原作的单人 / 双人检查点，Contra Force 的入口会按需初始化小队。Flash 的附加控制脚本在内存中装配，文件字节保持可校验。
- 在本机安装使用 `./scripts/package_app.sh`。脚本在临时目录编译优化版、构建 App、进行本机 ad-hoc 签名，从项目目录外运行静音自测，再安装 App 和 CLI。需要 macOS 和与系统匹配的 Xcode 命令行工具。已安装的应用无需开发工具。
- `node scripts/verify-cartridges.cjs` 在同一模拟器中跳遍三盘卡带，检查 21 个关卡的原作状态与画面区别。Flash 控制源位于 `scripts/flash/`，对应的已编译控制标签随应用提供。
- `old-game.json` 提供 Old Games 大厅所用的封面、截图、安装路径和启动信息。

## 命令行

```sh
~/.local/bin/run-and-gun-classics list
~/.local/bin/run-and-gun-classics --game super-c
~/.local/bin/run-and-gun-classics --self-test
~/.local/bin/run-and-gun-classics --capture "$HOME/Pictures/RunGun-Captures"
```

自测和截图模式保持静音，不激活应用，也不把窗口带到前台。截图目录为显式参数；九款游戏和三个原生界面分别导出 PNG。

## 版本来源

三盘美版卡带来自 Flisterz Throwback BBS 的 NES 档案，去掉 iNES 头后的 CRC32 分别为 `F6035030`、`305B4E62` 和 `A94591B0`。Brutal 与 Rampage 系列来自 ser.in.ua 的 Flash 档案，初代 Rampage 另与 Flash Homes 的副本逐字节校验。Commando 来自 Vidkidz 的原版影片归档，Commando 2 使用 Miniclip 四任务版。以上档案是版本来源；游戏运行只读取本地文件。

- [NES 档案目录](https://flisterz.throwbackbbs.com/filebase25.html)
- [Metal Slug Brutal](https://ser.in.ua/files/metal-slug-brutal-flash-game.swf) · [Brutal 2](https://ser.in.ua/files/metal-slug-brutal-2.swf)
- [Metal Slug Rampage](https://ser.in.ua/files/metal-slug-flash-game.swf) · [Rampage 2](https://ser.in.ua/files/metal-slug-2-flash-game.swf)
- [Commando 档案页](https://vidkidz.tistory.com/5823) · [Commando 2 四任务版本](https://locker.phinugamma.org/swf/miniclip/commando2.swf)

JSNES 与 Ruffle 的许可文本分别在 `Engine/nes/` 与 `Engine/player/`。
