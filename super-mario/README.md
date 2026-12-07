# Super Mario Bros. — Flagship macOS Native Collection

唯一旗舰超级马里奥原生典藏合集（`/Applications/Super Mario Bros.app` + `~/.local/bin/super-mario`）：完整融合 **1985 经典《超级马里奥兄弟》原生 60.0988Hz/120Hz Metal + Ricoh 2A03 引擎（含全 32 关与 7 项实时零重启破解金手指）** 与 **马里奥战斗系列真原版 Flash 六部曲（内置离线 Ruffle WASM、立体声 PCM 音频桥与原版/无敌版热切换）**。

## 收录作品清单（1 + 6 旗舰合集）

1. **Super Mario Bros. (1985)** — 纯 Swift 6 原生 60.0988Hz 确定性物理、2C02 硬件调色板、Ricoh 2A03 四声道芯片合成、双向丝滑镜头回卷、World `1-1` 至 `8-4` 全 32 关直达、SQLite 排行榜/幽灵回放与 7 项实时热开关金手指。
2. **Mario Combat（马里奥战斗，2008）** — D-SuN 经典横版连招格斗原版 + 无敌版 SWF（`700×400 @ 50fps`）。
3. **Mario Combat Deluxe（马里奥战斗豪华版，2009）** — 浮空追击、必杀蓄力与全关卡强敌升级版原版 + 无敌版 SWF（`800×450 @ 60fps`）。
4. **Super Smash Flash（任天堂明星大乱斗 Flash，2006）** — McLeodGaming 双人同屏乱斗原版 + 1P 无敌版 SWF（`700×400 @ 30fps`，支持 2P 键盘与双 `GCController` 手柄）。
5. **Mario Remix: Boss Edition（马里奥混战：Boss 版，2008）** — 跨界 Boss 连战原版 + 无敌版 SWF（`725×550 @ 25fps`）。
6. **Super Mario Rampage!（超级马里奥霰弹枪狂暴，2003）** — 经典恶搞射击闯关原版 + 无敌版 SWF（`500×300 @ 12fps`）。
7. **Gangster Bros. 1.1（马里奥黑帮兄弟，2009）** — 双持火器硬派横版射击原版 + 无敌版 SWF（`720×480 @ 60fps`）。

## Architecture

- **`MarioCore` / `MarioLevels` / `MarioSprites` / `MarioAudio` / `MarioStorage`**: 1985 原作物理、全 32 关拓扑校验、2C02 精确像素渲染、2A03 实时音频合成、SQLite3 WAL 存档与幽灵竞速。
- **`MarioCombatCatalog`**: 6 款马里奥战斗真原版 SWF 元数据、键位连招、1P/2P 手柄映射与 12 路离线 SWF SHA-256 完整性校验。
- **`MarioApp` (`SuperMarioApp`)**: 统一原生典藏大厅、`ClassicStageContainerView`（Metal 视口）、`CombatStageContainerView`（离线 `mario-local://` Ruffle WASM + `AVAudioEngine` 立体声 PCM 桥），以及两个独立不抢焦不暂停游戏的悬浮辅助窗（`ClassicTrainerFloatingPanel` 与 `CombatMovesFloatingPanel`）。
- **`MarioCLI` (`super-mario`)**: 关卡拓扑验证、10 项实时金手指与 32 关自动化断言、6 款战斗 SWF 校验与无头 Ruffle 实测、快照导出与性能基准 CLI。

## Controls & Live Cheats

| 功能 | 键盘快捷键 | 手柄 (`GCController`) / 悬浮窗 |
| --- | --- | --- |
| 返回典藏大厅 | `⌘L` | 顶部栏「返回大厅」 |
| 开关独立不冻结作弊 / 出招悬浮窗 | `⌘K` / `⌘/` / `F6` | 顶部栏一键开关（绝不冻结游戏） |
| 1985 移动 / 跳跃 / 冲刺火球 | `方向键`或`WASD` / `Space,Z,K` / `Shift,X,J` | 十字键或左摇杆 / `A` / `B,X` |
| 1985 实时金手指热开关（零重启） | `F1`无限命 · `F2`火球常驻 · `F3`炫彩无敌星 · `F4`无限连跳 · `F5`锁时间 · `⌥6`高跳 · `⌥7`极速 | 作弊悬浮窗实时点选 |
| 1985 即时道具召唤与清零 | `⌥8`满金币×99 · `⌥9`召唤无敌星 · `⌥0`召唤火球花 · `⌘0`全部关闭还原 1985 原版 | 作弊悬浮窗即时触发 |
| 1985 全 32 关直达 / 上下关快切 | `⌘[` 上一关 · `⌘]` 下一关 · `⌘G` 像素选关盘 | 作弊悬浮窗 8×4 关卡矩阵秒跳 |
| 马里奥战斗原版 / 无敌版热切换 | `⌘G`（大厅按 `G` / `⇧G`） | 出招悬浮窗或顶部栏一键热切 |

## CLI Reference (`super-mario`)

```zsh
super-mario list-editions --json
super-mario verify-trainer --json
super-mario verify-combat --headless --json
super-mario verify-levels --json
super-mario audio-check --json
super-mario snapshot --scene overworld --scale 4 --out /tmp/smb.png
```
