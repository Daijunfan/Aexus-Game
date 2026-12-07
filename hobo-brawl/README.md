# Hobo Brawl for macOS

在原生 macOS 大厅中选择 SeethingSwarm 的七部《无敌流浪汉》。每部都有发行方原版和独立的无限生命版。Swift 6 宿主通过 WKWebView 加载包内的 Ruffle WASM 和 SWF，通过 AVAudioEngine 输出原作立体声。适用于 macOS 14 及以上版本，离线运行。

| 作品 | 首发年份 |
| --- | --- |
| Hobo · 街头 | 2008 |
| Hobo Prison Brawl · 监狱风云 | 2009 |
| Hobo 3: Wanted · 通缉令 | 2010 |
| Hobo 4: Total War · 全面战争 | 2010 |
| Hobo 5: Space Brawls · 太空大战 | 2011 |
| Hobo 6: Hell · 地狱 | 2012 |
| Hobo 7: Heaven · 天堂 | 2012 |

《天堂》由 Armor Games 于 2012-12-19 首发，作者于 2013-07-24 将其上传到 Newgrounds。七部原片来自 Armor Games 的发行文件。原作画面、配乐及游戏内署名均保留。[发行记录](https://armorgames.com/play/14404/hobo-7-heaven) · [作者上传记录](https://www.newgrounds.com/portal/view/622150) · [十四份 SHA-256 与补丁原理](scripts/swf/README.md)

## 游玩

打开 `/Applications/Hobo Brawl.app`。在大厅用方向键选卡、Return 开始、G 切换模式，或直接点选。游戏顶栏可返回大厅、切换模式、重开、静音和查看本作的键位及出招表。游戏中切换原版 / 无限生命模式目前会从当前作品开头重新载入；无限生命仍是预构建 SWF，不是实时热切换。键位 / 出招表会在独立浮动窗口打开，查阅时游戏不主动暂停；窗口列出分代连招和续关密码，可一键复制。检查点目前支持本机手动标记，尚未实现直接跳转。

| 动作 | 键盘 | 手柄（Xbox 键名） |
| --- | --- | --- |
| 大厅选卡、开始、切换模式 | 方向键、Return、G | 十字键或左摇杆、A、Y |
| 移动、奔跑 | 方向键，连续轻点左右方向 | 十字键或左摇杆 |
| 拳击、拾取、使用物品 | A | X |
| 踢击 | S | Y |
| 后期作品追加连招键 | D、W | 右、左扳机 |
| 原作暂停与已解锁招式 | P | Menu |
| 原作菜单选项和确认 | Tab、Shift-Tab、Return | RB、LB、A |
| 游戏内顶栏操作 | 窗口顶栏或 macOS 菜单 | Options 或同时按下两个摇杆，再用方向键选择、A 确认 |

每部原作以 600 × 450、25 fps 播放。图片库为实际运行时取得的 1200 × 900 PNG。无限生命版保留受击动画并将玩家生命扣减操作数归零，敌人仍可被击败。七代原版与无限生命版均已通过本机离线 Ruffle 加载自检及自动化受击 / 战斗验证；这不等同于运行时热切换验证。第一部原片沿用 `OriginalPlayer/original.swf`；其他原片及全部变体位于 `OriginalPlayer/editions/`。

## 命令行

```sh
hobo-brawl list-editions --json
hobo-brawl launch --edition hobo7 --god-mode
hobo-brawl edition-info --edition hobo5 --mode original --json
hobo-brawl snapshot --edition hobo4 --scene gameplay --out /tmp/hobo4.png
```

`edition-info` 从本地影片计算 SHA-256。`snapshot --edition` 导出指定作品的实机留帧。未指定作品时，原有的一代图库、`verify-game`、`simulate`、`audio-check` 和 `bench` 仍可使用。Swift 战役模型的结果与 SWF 运行记录分别保留。

## 构建与核验

```sh
swift test
swift build -c release
./scripts/package_app.sh
```

打包脚本核对十四份影片的 SHA-256、逐文件复核候选包、签名，并逐作运行原版与无限生命版的静音 WebKit 自检。安装脚本替换现有 App 及 CLI。可执行文件及所有播放资源均位于本机。[实机验收方法](scripts/verify_original/README.md)
