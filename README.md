# 森林冰火人 1–6 神庙典藏合集

macOS 14 及以上。打开 Fireboy and Watergirl.app，从大厅选择一部作品。前四部在本地 Ruffle 中运行原版 Flash 内容，元素、童话两部由 WKWebView 加载发行版 HTML5 程序和资源。整个游戏从 App 包内读取。

| 作品 | 启动格式 |
| --- | --- |
| 1 森林神庙 · The Forest Temple | SWF |
| 2 光明神庙 · The Light Temple | SWF |
| 3 冰冻神庙 · The Ice Temple | SWF |
| 4 水晶神庙 · The Crystal Temple | SWF |
| 5 元素神庙 · Elements | HTML5 |
| 6 童话神庙 · Fairy Tales | HTML5 |

## 操作

火娃用 ← / → 移动、↑ 跳跃。冰娃用 A / D 移动、W 跳跃。连接两只扩展布局手柄后，第一只控制火娃，第二只控制冰娃，可使用方向键或左摇杆移动和 A 键跳跃。童话神庙的精灵需要按住鼠标拖动。游戏上方可随时切换无敌或解锁当前作品的整张地图。解锁进度会保存。⌘/ 显示独立键位窗，⌘1 返回大厅。

## 来源与运行结构

- `editions.json` 记录逐部原始入口的来源、SHA-256 和本地适配入口的 SHA-256。前四部保留未改写的 `original.swf` 与可运行的 `local.swf`。Flash 本地版本保留原作时间轴、图像、碰撞、地图与音乐，启动流程、运行时接口和危险液体判断经过适配。SWF 来源为按提交固定的游戏存档。
- 第五、六部保留 GameDistribution 的 `original.js`、游戏数据、美术与声音。运行用的 `game.js` 接入本地存储、操作和危险液体开关。`publisher.sha256` 是原始文件逐项指纹清单，对清单本身做 SHA-256 得到 `packageSHA256`。本地适配程序不计入该指纹。
- 原生壳由 AppKit、GameController 和 WKWebView 组成。专用 URL scheme 在 App 包内解析资源。外部赞助商跳转和在线广告服务不可用，原作标题画面中的标识予以保留。Ruffle 播放器与许可证在 `OriginalPlayer/player/`。
- `assets/` 中的标题、地图、首关截图均由原版游戏静音离屏输出。大厅与键位窗取自原生视图，图标使用森林神庙的角色素材。CLI 的 snapshot 导出这些已验收的 2 倍分辨率画面。

## 编译与核验

```sh
scripts/package_app.sh --stage-only
scripts/package_app.sh
~/.local/bin/fireboy-watergirl --self-test
~/.local/bin/fireboy-watergirl list-editions --json
~/.local/bin/fireboy-watergirl launch --edition 6
~/.local/bin/fireboy-watergirl snapshot --edition 2 --scene map --scale 2 --out light-map.png
```

打包使用 SwiftPM release 与本机 ad hoc 签名。安装脚本先验证候选包再替换既有安装，出现错误时恢复旧安装。`--self-test` 核对资源指纹，并以无窗口、静音的 WebKit 实例逐部验证标题、地图及首关双人移动。

复跑浏览器验收需要本机 Chrome、Node.js 22.12 或更高版本。在 `scripts` 中运行 `npm ci`，再从项目根目录运行 `node scripts/verify.cjs`。可以用 `CHROME` 指定浏览器程序，`TEMPLE_RESOURCES` 指定已打包的 OriginalPlayer，`TEMPLE_REPORT` 指定输出目录。设置 `TEMPLE_FRESH_SAVE=1` 可从空白存档用实际画布点击进入第一间可玩房间。同时设置 `TEMPLE_FOUR_KEYS=1` 可用四键组合检查两名角色是否在同一采样内横移和起跳。浏览器验收覆盖地图解锁与保存、首关并发移动、手柄输入通道、无敌切换及后段地图选关。每种液体通过原作接触处理逻辑测试。测试记录可在 `audits/` 核对。实物手柄与键盘硬件 rollover 取决于玩家设备。
