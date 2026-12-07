# 4399 经典格斗打斗终极合集

macOS 14 及以上。大厅可启动《闪客快打 2、3、4、5》《拳皇 Wing 1.7》和《死神 VS 火影 2.6》。点击游戏卡直接进入战斗。工具栏的选择菜单可以跳关或更换对手，也可以从原作片头开始。双人格斗在勾选“双人练习”后选择对手，即进入两个本地玩家的对战。

## 操作

| 输入 | P1 | P2 |
| --- | --- | --- |
| 移动 | W A S D | 方向键 |
| 六个动作 | J K L U I O | 小键盘 1 2 3 4 5 6 |
| 手柄动作 | X A B Y LB RB | 第二只手柄的相同按键 |

单人作品保留原版机制。《闪客快打 2、3》的必杀消耗生命，开启“必杀免耗血”只免除该消耗。《闪客快打 4、5》使用弹药，鼠标或右摇杆瞄准，左键、J 或 RT 开火。两款双人格斗分别维护 P1 和 P2 的血量、能量与一击必杀。已击倒的角色按原作规则结算。

“出招表”在主窗口旁打开，支持滚动及随游戏切换。《拳皇 Wing》提供十一名角色的标准模式超必杀。箭头按角色朝右书写，换边后左右互换。原作片头、画面和声音包含原发行方的署名或标识。外部页面跳转已关闭。

## 离线文件与构建

`OriginalPlayer/movies/<id>/original.swf` 为归档原片，每份原片的下载来源、SHA-256 和大小见同目录 `source.json`。《死神 VS 火影》的角色、援助、背景音乐一起随包安装。各作品使用随包的 Ruffle JS/WASM。原片载入时叠加各自的 AVM1 指令，调整辅助选项时沿用同一个游戏实例。

```sh
./scripts/package_app.sh
~/.local/bin/flash-brawlers list
~/.local/bin/flash-brawlers --self-test
~/.local/bin/old-games list
```

安装脚本构建 Release、本机 ad-hoc 签名，在离屏测试通过后安装 App 与命令行入口。开发依赖为 Xcode 命令行工具。常规构建直接使用已核验的桥接数据；变更 ActionScript 时使用 JPEXS FFDec 和 JDK 重新编译：

```sh
python3 scripts/compile_bridge.py /path/to/ffdec.jar cf2 cf3 cf4 cf5 wing bvn
python3 scripts/check_assets.py --write
```

`--self-test` 静音运行已安装的 WKWebView 与 Ruffle，逐项校验离线文件，测试战中辅助开关、窗口分离、面板实际滚动和原作时间轴推进。`scripts/probe.cjs` 使用本机 Chrome 和 `puppeteer-core`，只允许环回站点的资源请求。传入游戏 ID 可复测移动、攻击与伤害；设置 `ENTRY=1` 复测普通入口和按键释放，设置 `SWEEP=1` 可遍历选关/选人。每次在 `PROBE_OUT` 中写入结构化记录。核验摘要见 `verification.json`。

`old-game.json` 提供 Old Games 的安装路径、类型、封面、截图与操作说明。游戏、美术及音频归原作者或发行方所有。Ruffle 许可证随播放器保存。
