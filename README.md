# PvZ Hybrid（植物大战僵尸：杂交版）

基于 Apple Silicon 原生 **Swift 6 + CoreGraphics 120Hz + AVAudioEngine + SQLite3** 打造的爆火同人神作 **《植物大战僵尸：杂交版》（潜艇伟伟迷风格）** macOS 原生精品版。完整继承经典 PopCap 原版草坪/黑夜/泳池/浓雾/屋顶场景画风、骨骼分层动画与 Laura Shigihara 原声配乐，实装 **40 款真实复合机制杂交植物** 与 **22 款特色杂交僵尸**，内置**免重启实时作弊与全关卡直达独立控制窗**，并完美接入 `Old Games.app`。

## Architecture

- **PopCap 原版骨骼级杂交合成引擎 (`PvZHybridArt`)**：解析原版 `.pak` 与 `.reanim` 骨骼关键帧仿射矩阵，将向日葵花盘、豌豆炮管、火炬烈焰、坚果甲壳、香蒲猫帽、冰瓜、汉堡多层馅料、财神官帽、全息棱镜等原版部件按骨骼锚点高精度融合，支持 `120Hz` 高刷渲染与 `@2x` Retina 离屏截图。
- **40 款双效杂交植物 + 22 款复合杂交僵尸 (`PvZHybridCore`)**：零换皮真实复合逻辑——支持**四层同格槽位**（底座豌豆睡莲/小盆菇 + 主力杂交植物 + 阳光南瓜掌护罩 + 独立悬浮免啃阳光豆），涵盖豌豆向日葵、阳光豆、火炬坚果（幂等 2x 点燃豌豆+啃咬灼烧）、阳光土豆雷（0费爆阳光）、寒冰香蒲、魅惑毁灭菇、大蒜花、双发仙人掌、寒冰西瓜喷菇、汉堡王射手、窝瓜坚果、高冰果（8000血抗 8 锤+六连发冰豆+扎爆冰车）、吸金磁坚果、黄金西瓜投手、全息卡牌投影（全员减费光环）、财神金盏花、毁灭加农炮、礼盒机（裸水/裸屋顶自动补莲叶/花盆底座）、红眼菇（变异己方红眼巨人）等；迎战冰车巨人（破车跳出武装巨人）、武装/红眼伽刚特尔、雪橇冰霜队（破橇分裂 4 名独立冰霜队员）、盲盒僵尸（亡语随机开怪）、豌豆冰车、火焰迪斯科、铁桶门板复合僵尸、寒冰橄榄球与杂交僵王博士机甲。
- **五大核心模式与完整杂交图鉴**：杂交冒险模式（25 关横跨白天、黑夜墓碑、六行泳池、迷雾照明与倾斜屋顶决战僵王）、金卡/钻卡专属挑战模式（8 关）、随机植物盲盒狂欢模式（4 关）、**泳池保阵重选卡无尽生存模式（每 2 旗 100% 保留全场阵型换卡并实时写入 SQLite 断点存档）**、完整双特性数值博物图鉴与疯狂戴夫金钻商店。
- **免重启实时修改器与自由选关台 (`PvZHybridUI`)**：提供原生 macOS 顶部菜单栏与独立不冻结游戏的精排版悬浮控制面板（`RunLoop.Mode.common` 驱动），随时开关无限阳光、无限金币、无限蓝钻、全卡片零冷却、自动收集、僵尸一击必杀、植物无敌、40 款金钻卡一键临时全开（严格隔离真实解锁存档零污染）、`1x/2x/3x` 倍速与 38 关任意直达跳关。
- **原生动态配乐与存档持久化 (`PvZHybridAudio` + `PvZHybridStorage`)**：`AVAudioEngine` 多通道混音还原各场景原版配乐与打击音效（无头自检与测试模式 100% 硬件静音），`SQLite3` WAL 持久化闯关进度、解锁卡牌、无尽最高旗数与货币库存。

## Controls

| Action | Keyboard / Mouse | Notes |
| --- | --- | --- |
| 选卡 / 种植植物 / 拾取阳光金币钻石 | 鼠标左键 / 数字键 `1–0` | 鼠标划过阳光/钱币亦支持顺滑拾取 |
| 切换铲子 / 取消当前选卡 | `S` / 鼠标右键 / `Esc` | 优先铲除外层护罩或主植物 |
| 暂停 / 继续对局 | `Space` | 暂停当前关卡物理步进 |
| 打开独立实时作弊与选关控制窗 | `⌘K` | 悬浮 `NSPanel` 不冻结主游戏帧率 |
| 实时热开关各项作弊功能 | `⌘⌥1` ~ `⌘⌥8` | 随时开关，绝不重置当前战局 |
| 上一关 / 下一关直达 | `⌘[` / `⌘]` | 保留当前已开启的作弊项直接切关 |

## CLI Reference

```bash
# 后台静默自检（零弹窗、零外放声音，返回码 0）
"/Applications/PvZ Hybrid.app/Contents/MacOS/PvZHybrid" --self-test
pvz-hybrid --self-test

# 导出 1024px 豌豆向日葵×火炬坚果原生圆角矩形 AppIcon
pvz-hybrid render-icon --out /tmp/pvz_hybrid_icon.png --size 1024

# 导出 @2x Retina 离屏高清实机截图（主菜单/泳池大战/图鉴/盲盒/作弊窗等）
pvz-hybrid snapshot --scene title --out /tmp/title.png --scale 2
pvz-hybrid snapshot --scene pool --out /tmp/pool.png --scale 2
pvz-hybrid snapshot --scene almanac --out /tmp/almanac.png --scale 2
pvz-hybrid snapshot --scene blindbox --out /tmp/blindbox.png --scale 2
pvz-hybrid snapshot --scene trainer --out /tmp/trainer.png --scale 2

# 全杂交植物/僵尸复合机制校验、免重启作弊热切换校验、音频静音校验与 120Hz 压测
pvz-hybrid verify-hybrids
pvz-hybrid verify-cheats
pvz-hybrid verify-modes
pvz-hybrid audio-check
pvz-hybrid bench --frames 480
```

## Building & Installation

```bash
./scripts/package_app.sh
```
