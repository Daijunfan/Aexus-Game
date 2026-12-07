# 双人英雄 · Duo Zombie Heroes

一个离线的 macOS 双人僵尸游戏合集。大厅主画面的《余烬港》是为本合集创作的 Swift 战役。下方两个入口运行 2007 年的《Boxhead: 2Play Rooms》和 2010 年的《Fombies》。

| 入口 | 合作目标 | 武器成长 |
| --- | --- | --- |
| 余烬港 | 从渡轮码头守到黎明灯塔，共六个街区。靠近倒地队友可以救援。 | 每一关清场后共享赏金。分别给 P1 和 P2 配置四种枪械、火力和护甲。 |
| Fombies | 两名店主分别控制准星，保护共用耐久的甜甜圈摊，共四十关。 | 原作在关间开放武器商店。结算页点击 NEXT，选择队员、枪械和 BUY，EXIT 进入下一关。 |
| Boxhead | 两名角色在同一房间合作抵御尸潮。 | 连杀解锁武器，补给箱补充弹药。实时辅助可借用全部武器。 |

## Controls

| 动作 | P1 | P2 | 每人一只手柄 |
| --- | --- | --- | --- |
| 移动或移动准星 | WASD | 方向键 | 左摇杆、十字键 |
| 攻击 | F | Return | A、RT |
| 上一把 / 下一把 | Q / E | [ / ] | LB / RB |
| 暂停 | P | P | Menu |

C 打开实时辅助，K 打开键位手册，M 切换声音。两个工具使用可拖动、可滚动的非激活窗口。主窗口旁边空间不足时会先调整布局。原生商店可用 Tab 换人、1–6 购买、Return 出发。Flash 商店保留原作的鼠标操作。

## Architecture

原生战役以固定 1/120 秒步长更新。AppKit 用同一套场景、角色和面板绘制交互界面与离屏截图。按键和两路 GameController 输入分别跟踪，再合并每名玩家的动作。实际显示刷新率取决于屏幕与负载。

WKWebView 用本地 duo-local URL 方案装载 Ruffle 和 WASM。每个 Flash 入口每次启动只加载一个 live.swf。宿主用 ExternalInterface 将辅助状态和选关请求送进正在运行的影片；Boxhead 使用 AVM1，Fombies 使用 AVM2。Fombies 的适配保留原作的商店事件、双准星与四十关数据。Boxhead 提供发行镜像原本开放的四个合作房间快捷入口。

两份 original.swf 保存在 OriginalPlayer/editions。来源网页、直接获取地址和原始 SHA-256 记录于 old-game.json。4399 的《双人英雄枪战》和《末世英雄》标注为 HTML5，《消灭僵尸大作战》标注为 Unity3D。本合集按实际文件格式收录。

https://www.4399.com/flash/221900.htm
https://www.4399.com/flash/211107.htm
https://www.4399.com/flash/195415.htm

## Install and CLI

macOS 14 或更高版本，Swift 6 工具链。打包过程可离线重复运行，安装前会签名并运行候选 App 的无头测试。

```sh
/bin/zsh scripts/package_app.sh
~/.local/bin/duo-zombie-heroes
~/.local/bin/duo-zombie-heroes --self-test
~/.local/bin/duo-zombie-heroes audit
~/.local/bin/duo-zombie-heroes snapshot --scene combat --scale 2 --out /tmp/duo-combat.png
~/.local/bin/duo-zombie-heroes render-icon --size 1024 --out /tmp/duo-icon.png
```

snapshot 支持 lobby、hero、combat、shop、assist、keys、fombies、boxhead。自检使用禁止激活的应用运行策略和未显示的窗口。原生自检贯穿战斗、救援、商店、六关撤离和失败。两部 Flash 还在真实 WKWebView 中验证双人入场、同一影片的辅助切换和运行时错误记录。scripts/qa 的 Chromium 回放另行检查同时按键、双手柄输入通道、实际弹药消耗、原作商店购买和选关。verification 下保存实测记录。

如要从适配源码重新生成影片，scripts/compile_as2.py 使用 .work/ffdec/ffdec.jar 编译 scripts/as2/live.as；scripts/compile_fombies.py 使用 Haxe 4.3.7。常规离线打包直接校验已提交的影片，不需要额外安装这两项工具。

## 三轮后台回归

安装包只依赖 App 内自带资源。开发环境复跑完整回归使用本机 Google Chrome、Node.js、Python 3 和 Swift 6。在仓库根目录执行以下命令。测试使用静音无头 Chrome、离屏 WKWebView 和原生战役模拟，每轮均核对四十个 Fombies 关卡、四张 Boxhead 房间地图及原生六关撤离。

```sh
npm install --prefix .work --no-save puppeteer-core@26.0.0
swift build -c release
python3 scripts/qa/audit.py
```

结果保存在 verification/rounds.json。双手柄回归向两路输入注入独立按键和摇杆状态。实体手柄蓝牙连接、键盘多键同时识别以及显示器实际刷新率取决于所用设备。
