# Mini Warriors · 阿尔格斯军团志

macOS 原生单机西幻军团战术游戏。挑选英雄、安排四行五列的军团阵位，在接敌时用士气指挥流星、箭雨和圣光。战役胜利带回金币、水晶和装备。所有美术、音频合成和游戏逻辑都在本机运行。

## 玩法

- 六卷地图各有十二场战役。每卷的地形为一个兵种提供 12% 攻击加成，卷末由首领与增编卫队驻守。克复前线会解锁下一关。
- 48 位三星、四星英雄各有肖像、主动技能、被动天赋和统领兵种。十个兵种各有三阶编制。克制影响选敌与伤害，游骑偏好远程目标，重骑可以蓄势冲锋，圣牧寻找受伤盟友。
- 酒馆每次招募消耗 12 水晶。连续七次未获四星后，下次必得四星。重逢的英雄提供 120 金币。锻坊可以更换装备、提升强化等级、为整类士兵进阶。
- 竞技场有 24 套离线守阵。远征每次胜利提升一层。沙盒支持 100 至 2,000 个单位、双方战术谱系、自定我方布阵和镜像对战。沙盒对局独立结算。
- 战报列出每支兵团的实际输出、承伤、有效治疗、击破与幸存人数，双方可切换查看。游戏在招募、调阵、锻造、胜利结算时原子写入 `~/Library/Application Support/Mini Warriors/chronicle-v2.json`。

## Controls

| 操作 | 输入 |
| --- | --- |
| 替换或交换阵位 | 点选阵位后点名册，或拖动两个阵位 |
| 指挥流星、箭雨、圣光 | Q、W、E，各耗 30 士气 |
| 暂停与战斗倍速 | 空格，1、2、3 |
| 兵种克制与英雄图鉴 | H 或 ?，左右方向键翻页 |
| 实时秘籍 | C |
| 音乐与音效 | M |

秘籍窗口可独立切换无限金币、水晶、士气、全员可用、我方无敌与自由选关。秘籍开关作用于当前会话。选关时在打的那场战斗按出发时的模式与关卡结算。图鉴与秘籍通过非模态 AppKit 面板呈现。

## Architecture

- Swift 6、AppKit、Metal 与 AVAudioEngine，最低 macOS 13。战斗按 60 Hz 固定步长推进，窗口请求最高 120 Hz 绘制。
- 独立单位使用空间分区选敌、局部避让、兵种攻击间隔、独立生命与阵位。实例化批次绘制部队、坐骑、军旗、箭矢、粒子、跳字和 HUD。离屏快照与游戏共用战斗模型和 Metal 渲染器。
- 实时合成 48 kHz 旋律、拨弦、号角、战鼓和战场音效。音频自检使用引擎的离线手工渲染模式，其他验证命令不连接外放。
- 原创角色平衡借鉴 2013 年《小小军团》的编队玩法。资料与已知史料边界见 `docs/ORIGINAL_SPEC.md`。地图、酒馆、肖像和图标使用图像生成制作。纸偶、武器、骑乘动画及技能图集由 `scripts/illustrate.py` 绘制。成品素材位于 `Sources/MiniWarriors/Art`。

## CLI Reference

```sh
swift test
./scripts/package_app.sh
mini-warriors launch
mini-warriors --self-test
mini-warriors verify-campaign
mini-warriors ui-check
mini-warriors audio-check
mini-warriors simulate --units 2000
mini-warriors bench --units 1440 --frames 360 --scale 2 --hz 120
mini-warriors snapshot --scene meteor --scale 2 --out ~/Pictures/legions.png
mini-warriors render-icon --out ~/Pictures/legion-icon.png
```

快照场景包括 `map`、`formation`、`battle`、`meteor`、`tavern`、`forge`、`modes`、`result`、`heroes`、`codex` 和 `cheats`。默认 2x 图为 2400 × 1520。查询、测试、压测和快照使用独立状态。可通过 `MINI_WARRIORS_SILENT=1` 启动静音游戏。

## 2.0 发布验收

2026-12-06，在 Apple M5 Pro、macOS 26.3.2 上完成三轮静默自审。七项 XCTest 通过。自动化实际打完第一关、竞技场和远征对局，验证了 72 关部署、六支首领卫队、24 套竞技场守阵，以及战利品、锻造和存档。隐藏的原生窗口接收鼠标事件，覆盖了布阵拖放、招募、锻造、施法和热开关。

| 部署数 | 采样时实际存活数 | 采样帧数 | 模拟 p95 | GPU p95 | 整帧 p95 | 整帧最慢 |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 680 | 679 → 590 | 180 | 0.26 ms | 0.74 ms | 1.28 ms | 8.57 ms |
| 1,440 | 1,438 → 1,144 | 360 | 0.86 ms | 1.03 ms | 1.95 ms | 8.51 ms |
| 2,000 | 1,994 → 1,553 | 360 | 2.16 ms | 1.27 ms | 3.99 ms | 10.46 ms |

计时分辨率为 2400 × 1520。每个样本包括该帧需要的逻辑更新、可见特效、HUD、Metal 提交和等待 GPU 完成。两组 360 帧使用 120 Hz 时间线，其中分别有 359 帧和 358 帧在 8.33 ms 内完成。前台显示合成与屏幕呈现不计入这项离屏测量。发布截图保存在 `assets/`，流星火雨截图采自一场 1,800 人对局的第 7.98 秒，存活人数为 1,653。
