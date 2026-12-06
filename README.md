# PvZ Fusion

原生 Apple Silicon (Swift 6 · AppKit · CoreGraphics · AVFoundation · SQLite3) 精品重制《植物大战僵尸：融合版（PvZ Fusion）》，100% 还原蓝飘飘fly风格核心灵魂——草坪自由叠种实时合成引擎，并完全符合 `OLD_GAMES_SPEC.md` 接入 `Old Games.app`。

## Architecture

- **FusionCore**: 60/120Hz 确定性四层草坪实时叠种合成与战斗引擎（`carrier` 睡莲/花盆底座 + `mainPlant` 1..3 叠栈主株 + `shell` 南瓜机甲护罩 + `radiationTimer` 3×3 冰核辐射区），涵盖 **112 种**植物与配件、**111 条**动态合成配方、**73 种**多阶与究极融合植物（含 **16 种**究极植物与 **24 项**究极旅行词条）、**23 种**经典与融合僵尸、**50 个**关卡（融合冒险 25 关、究极旅行 12 关、融合解谜与我是僵尸 10 关、十旗与无尽融合生存 3 关）。
- **FusionAssets**: 零 `Bundle.module` 依赖的五级确定性 `MediaAtlas` 贴图与音频寻址器，确保删除 `.build/` 后 `/Applications/PvZ Fusion.app` 与 `~/.local/bin/pvz-fusion` 在任意工作目录下独立稳定运行。
- **FusionStorage**: 基于 `SQLite3` WAL 模式与 `SQLITE_TRANSIENT` 内存安全绑定的本地持久化存档库（自动保存金币、钻石、已解锁配方图鉴、通关关卡与无尽最高旗数）。
- **FusionAudio**: 原版风格 27 组音效与程序化草坪背景乐混音器，无头/测试/CLI 模式下零 CoreAudio 初始化、100% 静音。
- **FusionUI**: Retina 高分屏草坪双色（翠绿二阶 / 流光金究极）融合光环预览画布、三代溯源贝塞尔树状合成图鉴窗（`KeyableAlmanacPanel`）、免重启实时热作弊 + 50 关秒跳 + 24 词条自由开关 + 12 槽战中编组换卡控制窗（`KeyableTrainerPanel`）。

## Controls

| 操作 | 快捷键 / 鼠标 |
| :--- | :--- |
| 选卡 / 草坪实时叠种融合 / 加农炮手动瞄准 / 拾取掉落物 | 左键点击（`1–9, 0, -, =` 选第 1~12 槽卡片，右键取消） |
| 融合手套（抓起草坪植物跨格合体 / 3 叠栈合并） | `G` |
| 铁铲（优先拆除外层南瓜护罩，再铲除主植物与底座） | `S` |
| 融合配方图鉴与树状查询窗 | `⌘B` / `B` |
| 免重启战中实时编组换卡器 | `⌘D` / `D` |
| 免重启实时作弊、50 关自由选关与旅行词条控制窗 | `⌘K` / `K`（`⌥1–⌥8` 作弊开关，`⌥9` 投放铁桶与橄榄球头盔） |
| 四大玩法模式大厅 / 重新开始当前关卡 | `⌘M` / `M` / `⌘R` / `R` |
| 1x / 2x / 3x 实时战斗倍速 | `[` / `]` / `\` |

## CLI Reference

```zsh
pvz-fusion --self-test
pvz-fusion list-plants [--json]
pvz-fusion list-recipes [--json]
pvz-fusion verify-fusions [--json]
pvz-fusion verify-modes [--json]
pvz-fusion verify-trainer [--json]
pvz-fusion simulate [--stage ody_12] [--ticks 600] [--seconds 10] [--cheats] [--json]
pvz-fusion render-icon --out /tmp/icon_1024.png --size 1024
pvz-fusion snapshot --scene hover_fusion --out /tmp/shot.png --scale 2
pvz-fusion snapshot-suite --out-dir assets --scale 2
pvz-fusion audio-check [--json]
pvz-fusion bench --frames 1200 [--json]
```
