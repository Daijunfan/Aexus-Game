# Dad 'n Me · 狂扁小豆丁

在 macOS 14 或更新版本运行 2005 年的原版 Flash 游戏。Swift 6 / AppKit 管理窗口与操作栏；WKWebView 中的离线 Ruffle 播放原始 AVM1 时间轴，由 AVAudioEngine 输出立体声。原作画面为 640 × 480、45 fps；保留 4:3 比例。无需账号或联网。原版为默认模式；窗口会记住上次选择，命令行可显式指定。

## 游玩

在 Old Games 中点击 Play，或执行 `~/.local/bin/dad-n-me play --mode original`。工具栏「无限生命」切换后会从头开始。无敌模式仅阻止主角被扣血：仍可被击倒、击飞或打断；敌人血量和死亡判定保持原作行为。

| 操作 | 键盘 | 手柄 |
|---|---|---|
| 移动 / 跑动 | 方向键 / 双击左右 | 十字键或左摇杆 / 双推左右 |
| 轻攻 / 重攻 | A / S | X（或 A）/ Y（或 B） |
| 升龙拳 | 同时 A + S | 同时 X + Y |
| 轻重连击 | A A A S；A A A A S S S | X X X Y；X X X X Y Y Y |
| 抓举 / 投掷 | 步行贴近可抓目标；持物时按 A 或 S | 贴近目标；X 或 Y |
| 暂停 / 全屏 | Esc 或空格 / ⌃⌘F | Menu / 原生工具栏 |
| 重开 / 静音 / 出招表 | ⌘R / ⌘M / ⌘? | 原生工具栏 |

## 原版与变体

原作者：[Dan Paladin、Tom Fulp](https://www.newgrounds.com/portal/view/254456)，音乐 Dustball。原游戏、人物、音乐及商标归相应权利人。本地封装不授予其他发行许可。原始文件取自 [Newgrounds 的作品文件](https://uploads.ungrounded.net/254000/254456_DadNMeNewgrounds.swf)。Ruffle 随附 MIT / Apache 2.0 许可证，见 `OriginalPlayer/player/`。原生外壳使用同库 hobo-brawl 的本地播放和音频桥设计。播放不访问作品网站或广告站点，原作署名、场景和音乐保存在 SWF 中。

| 影片 | SHA-256 |
|---|---|
| original.swf | `7c53c5df5da6908d402b3b31f361fd6e96ce5ed621f8b9ce13232df3183788d0` |
| god.swf | `5e7d4fe402340d5085c33c9c4006c0bb640f0639af6798b30cdb1e2722c58476` |

原始 SWF 的 SHA-1 为 `83ccdb1551f3f4822853d0d0f064940ed1035624`。无敌版的生成器只在 sprite 1741 的 `f_Damage` 中加入目标身份判断。若目标是玩家，跳过生命扣减；否则继续原有路径。发布版没有测试观察器。封面与截图取自实际 Ruffle 游戏帧，包括战斗、街区及 Sunchips；图标取自原作主角动画，重新在 macOS 上合成。

## 构建与验收

先在项目目录运行以下命令。打包脚本生成 release、签名、检验并替换 /Applications/Dad n Me.app 和当前用户的 CLI。使用本机临时签名，不是开发者 ID 公证。游戏运行不依赖开发环境。

```sh
python3 scripts/swf/movie.py --mode god --out OriginalPlayer/god.swf
python3 scripts/verify/integrity.py
./scripts/package_app.sh
~/.local/bin/dad-n-me --self-test --json
~/.local/bin/dad-n-me self-test --mode god --json
~/.local/bin/dad-n-me play --headless --mute --mode original
~/.local/bin/dad-n-me controls
~/.local/bin/dad-n-me snapshot --scene playground --out "$PWD/playground.png" --scale 2
```

`playground` 为实时静音离屏渲染；`title`、`street`、`boss` 为实际游戏采集帧，可指定导出倍率。所有 CLI 命令见 `help`。游戏窗口及出招表可用 `render-ui` 离屏复核；`render-icon` 可单独输出 PNG 图标。

开发者战斗实测需要本机 Chrome、Node、Python 3。以下命令仅生成开发期观察版；观察器读取状态并记录扣血事件。自动驾驶使用正常输入，未设置角色血量、敌人状态、坐标或检查点。

```sh
mkdir -p .work
npm ci --prefix scripts/verify
python3 scripts/swf/movie.py --observe --mode original --out .work/original-observed.swf
python3 scripts/swf/movie.py --observe --mode god --out .work/god-observed.swf
node scripts/verify/capture.cjs
node scripts/verify/controller.cjs
node scripts/verify/combat.cjs --original --out .work/original-check
node scripts/verify/combat.cjs --out .work/god-check
```

检查点和战斗节奏可能因原作随机数而异。验收记录保存在 `evidence/`。本地只做了静音无头和离屏验证；未以实体手柄或扬声器进行人工测试。
