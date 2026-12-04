# Discussion_V2 跨会话多代理协作总规范（100% 原汁原味重塑 1985 经典《超级马里奥兄弟》）

- **目标仓库**：`/Users/djf/develop/CS/old-games/super-mario`（分支 `main`）
- **最高验收标准**：把当前版本当作初稿，对照 1985 红白机（NES/FC）原版《超级马里奥兄弟》实机真图（见 `Discussion_V2/ref/`）、CHR-ROM 逐像素精灵规范、6502 反汇编物理参数与原版 32 关地图，**彻底挖出并推倒精修所有 UI 违和、像素粗糙、配色失真、HUD 错位、往回走回不去、物理卡手、碰撞穿帮、关卡错漏与音效偏差**，做到打开窗口一秒让人以为在玩高清原汁原味的 1985 经典原版！

---

## 一、四条死线铁律（任何 Member 违背即刻回滚）

1. **Manager 独占编译/运行/测试/出图/打包/装新删旧/Git 权，Member 100% 纯代码与静态审计！**
   - **严禁任何 Member 执行** `swift build`、`swift test`、`swift run`、`xcodebuild`、`scripts/package_app.sh`、运行 `super-mario` / `SuperMarioApp`、删除 `.build` 或执行 `git add/commit/checkout/reset`！
   - Member 只允许使用只读审计（`read_file`、只读 `rg`/`grep`/`python3` 纯文本/像素矩阵静态校验）与独占负责文件的编辑（`edit_file` / `write_file`）。
2. **绝对静默后台铁律（严禁弹窗、严禁外放声音！）**
   - 严禁任何会话调用 `open`、前台启动 GUI 窗口或播放任何外放音频。所有视觉与音频检查均由 Manager 在纯后台离屏（`NSApplication.ActivationPolicy.prohibited` + `super-mario snapshot` + 无头音频缓冲校验）完成。
3. **开放式原子抢座 + 原子认领独占赛道（严禁多人改同一文件！）**
   - 到场人数动态弹性（约 10 名 Member，不设人数上限）：
     1. 进场第一步执行原子抢座：从 `k=1` 递增尝试 `mkdir /Users/djf/develop/CS/old-games/super-mario/Discussion_V2/.seats/M${k}`，首次成功即为你的永久身份 `M${k}`，并写入 `Discussion_V2/.seats/M${k}/INFO.md`（注明启动时间）。
     2. 立即从 `T01`..`T10` 中按序原子认领尚未被占用的赛道：尝试 `mkdir /Users/djf/develop/CS/old-games/super-mario/Discussion_V2/.locks/T${nn}`，首次成功即独占该赛道全部源码文件，写入 `Discussion_V2/.locks/T${nn}/OWNER.txt`（内容如 `M3`）。
     3. 若 `T01`..`T10` 已被认领完毕（即你是 `M11+`），你自动成为 **全域交叉审计与像素/物理校对官**，无需抢 `.locks/T*`，专门对照 `Discussion_V2/ref/` 原版真图与全仓代码逐行捉虫，将精确到文件行号与像素矩阵/物理常数的修复补丁写入 `Discussion_V2/tickets/AUDIT_M${k}_*.md`，或认领 Manager 新派发的独立返工单！
     4. 若某位已完成本赛道首轮精修的 Member 发现仍有未认领的 `T01`..`T10` 空缺赛道，可在提交本赛道 `READY_FOR_BUILD` 后继续原子 `mkdir` 认领空缺赛道推进！
4. **跨模块零破坏静态契约与持续运转直到终止信号**
   - 因为多人并行改代码且只有 Manager 统一编译：**严禁删除或重命名跨模块已有的 `public` 类型、属性、枚举 case 或函数签名**！若需新增字段或构造参数，**必须提供默认值（如 `classicOneWayCamera: Bool = false`）**，确保其他模块零改动即可 100% 编译通过！
   - 每次修改完负责文件后，必须用只读 `rg` / `read_file` 跨全仓核查所有调用方类型、枚举穷尽性与括号闭合，确认无静态编译错误后再更新 `Discussion_V2/status/M${k}_T${nn}.md`（标注 `STATUS: READY_FOR_BUILD_ROUND_X`）。
   - **持续运转铁律**：本协作默认永不提前停止！提交 `READY_FOR_BUILD` 后不得退出回合，必须持续巡检 `Discussion_V2/ref/`、`Discussion_V2/snapshots/`（Manager 导出的最新 2x 截图）、`Discussion_V2/tickets/`（Manager 派发的打假返工单）以及跨赛道交叉审计，**唯有亲眼读取到 `Discussion_V2/99_TERMINATION_SIGNAL.md` 包含 `STATUS: TERMINATED_BY_MANAGER` 时方可结束工作**！

---

## 二、10 大独占源码赛道（T01–T10）职责与严禁越界表

> **第一阶段必做动作（边找茬边立刻改代码，绝不停留空谈！）**：
> 每位认领赛道的 Member 先阅读 `Discussion_V2/ref/` 中的原版参考图/参数及 `Discussion_V2/snapshots/baseline/` 当前离屏截图，将本赛道挖出的全部不还原差距写入 `Discussion_V2/audit/T${nn}_GAPS.md`（由 Manager 实时汇总入 `01_SELF_DISCOVERED_GAPS.md`），**紧接着在同一回合内立刻动手彻底重写/精修本赛道独占源码文件**！

| 赛道 | 独占可写源码文件（严禁触碰表外任何源码！） | 核心重塑目标与 1985 原版对标硬指标 |
| :--- | :--- | :--- |
| **T01** | `Sources/MarioCore/MarioPhysicsAndWorld.swift`<br>*(如需在 `MarioTypes.swift` 新增状态字段，写进 `Discussion_V2/tickets/TYPES_REQ_T01.md` 由 Manager 秒级合入，或仅做带默认值的纯追加且事先确认 `.locks/TYPES`)* | 1. **彻底根治“往回走回不去”**：解除第 1128 行附近将玩家死锁在 `cameraX` 左边缘的单向硬锁！默认启用**丝滑双向镜头跟随与回卷**（向左走时镜头平滑左移，严格钳制在当前关卡/子区域 `[0, maxCameraX]` 边界内；原版 1985 单向锁仅通过 `classicOneWayCamera: Bool = false` 可选开关保留且**默认关闭**！）。<br>2. **地毯式精修 1985 原版物理与交互**：核对起步最低步速、行走/B 键冲刺加速度、反向急停（Skid）转身帧与减速度、三档速度决定跳跃初速度与按键维持/松开双重力抛物线、头顶 4px 防卡角修正、单向隐藏砖防穿模、顶砖上弹/碎砖四散/多金币砖计数、下蹲滑行、水下浮力与漩涡、钻竖管/横管进出地下室/水下/云端及回主场景坐标无缝衔接、旗杆分段计分（100..5000/1UP）+ 城堡升旗 + 1/3/6 发烟花！ |
| **T02** | `Sources/MarioCore/MarioEntitiesAI.swift` | 1. **双向镜头下的刷怪/休眠/碰撞完美兼容**：彻底审计敌人激活区、休眠区与死亡清理逻辑！玩家往左回走时绝不能出现“刚杀死的怪贴脸凭空刷在头上”、“未死的怪掉进屏幕外虚空穿墙”或“龟壳在左边界异常反弹/消失”。<br>2. **全 21 类敌人与道具 1985 原版 AI 精修**：板栗仔踩扁停留帧数、绿龟/红龟（平台边缘折返 vs 坠落）、飞龟跳跃曲线、钢盔龟防火球、食人花（马里奥贴管或站管顶时严禁钻出咬人！）、踩怪反弹高度与连续踩怪/踢壳递增奖分（100→200→400→500→800→1000→2000→4000→5000→1UP）、铁锤兄弟跳跃与抛物线投锤、球盖姆与刺猬、乌贼与飞鱼、库巴（假库巴火焰+变身真身、真库巴铁锤+火焰、5 发火球击倒、触斧逐格断桥坠岩浆动画）！ |
| **T03** | `Sources/MarioSprites/NESPaletteAndFont.swift`<br>`Sources/MarioSprites/SMBTitleAndEndingArt.swift` | 1. **NES 2C02 权威硬件调色板与 4 套场景配色**：严格校准 Overworld（经典红白机晴空蓝 `#5C94FC`/`#64B0FF` 体系，绝不发灰发紫发脏）、Underground（纯黑底 + 青蓝砖 + 暗青高光）、Underwater、Castle（黑底 + 灰白石砖 + 炽红岩浆）与昼夜/雪地/蘑菇树冠配色！<br>2. **8x8 原版 HUD 字模与符号**：逐像素核对 `0-9`、`A-Z`、`-`、`×`、闪烁小金币图标、`©` 符号，消除任何笔画歪斜或现代感字形。<br>3. **100% 还原 1985 标题画面木牌 Logo 与布局素材**：精确还原 `176x88` 橙棕双层立体黑阴影 + 四角铆钉 `SUPER MARIO BROS.` 标题大牌、右下对齐奶白色 `©1985 NINTENDO`、蘑菇光标、`1 PLAYER GAME` / `2 PLAYER GAME`、`TOP- 000000` 及公主/奇诺比奥结局像素图！ |
| **T04** | `Sources/MarioSprites/MarioSpriteAtlas.swift` | **马里奥全形态 CHR-ROM 逐像素重绘校对**：严格遵守 NES 每精灵最多 3 色 + 透明色纪律（地上小/大马里奥：红帽红背带裤 + 棕发棕衣袖棕靴 + 橘黄肤色与背带扣；火焰马里奥：奶白帽/背带裤 + 红衬衣 + 橘黄肤色；无敌星闪烁换色）！逐像素核对 `16x16` 小马里奥（站立、3 帧奔跑、急停扭头 Skid、起跳举手、游泳划水、滑旗杆、正面死亡瞪眼）与 `16x32` 大/火焰马里奥（站立、3 帧摆臂奔跑、急停、跳跃、下蹲 `16x24`、投火球挥手、游泳、滑旗杆、变大/缩水过渡帧），消灭一切比例臃肿、五官糊团或手脚错位！ |
| **T05** | `Sources/MarioSprites/EnemyAndTileSprites.swift` | **全敌人、道具与场景图块 CHR-ROM 逐像素重绘校对**：逐像素对照 `Discussion_V2/ref/` 原版图块！重点精修：① 地面裂纹鹅卵石砖（`16x16` 原版非对称四块圆石纹理，严禁画成简陋方格！）；② 碎砖块（4 层错缝灰浆砖纹 + 顶亮底暗立体边）；③ 闪烁问号砖（4 帧明暗呼吸动画 + 四角黑铆钉 + 原版粗体问号阴影）与顶空铁块；④ 双色立体水管（碗口高光列、管身明暗条纹严格对齐 NES 2-bit 色板）；⑤ 笑脸白云、带眼圆顶青山、三叶灌木、大蘑菇平台、城堡城垛/拱门/锁链/斧头/翻滚岩浆、水下珊瑚海草；⑥ 板栗仔双帧歪步、乌龟/飞龟/龟壳旋转或带腿复苏闪烁、食人花开合嘴、铁锤兄弟、库巴精细 32x32 龙首龟背精灵、蘑菇/火花/无敌星/旋转金币！ |
| **T06** | `Sources/MarioSprites/NESFrameRenderer.swift` | **256x240 原版帧合成、32x30 Nametable 级精确 HUD 与去山寨 UI**：<br>1. **HUD 坐标像素级对齐 1985 原版**：在 256x240（32列×30行 8x8 瓦片）画布顶部第 2–3 行精确排布 `MARIO` + 6位分数、闪烁小金币 + `×00`、`WORLD` + `1-1`、`TIME` + 3位倒计时，字距、行高、边距与原版 1px 不差！<br>2. **原版标题页 Demo 背景、黑屏关卡过渡页（`WORLD 1-1` + 小马里奥 `×  3`）、Game Over / Time Up 页**。<br>3. **彻底拔除破坏沉浸感的山寨现代覆盖层**：正常游玩与标题画面必须 100% 纯净无多余半透明框/现代提示条！暂停时默认还原经典干净红白机暂停体验（仅在用户主动呼出帮助/设置或极简像素菜单时展示红白机像素风选项，绝不遮挡或污染原版画面）；同步打磨高颜值 1024px 经典像素 `AppIcon`！ |
| **T07** | `Sources/MarioApp/GameWindowAndMenu.swift`<br>`Sources/MarioApp/MetalPixelView.swift`<br>`Sources/MarioApp/InputAndGamepadManager.swift`<br>`Sources/MarioApp/main.swift` | **macOS 原生窗口质感、零黑边锐利像素缩放、原生菜单与丝滑操控**：<br>1. 修复窗口比例与黑边/模糊问题：默认窗口内容区严格锁定 `256:240`（如 `768x720` 3x 或 `1024x960` 4x 精确整数倍像素尺寸，支持等比缩放 `aspectRatio = 256:240`），Metal 采样确保边缘锐利如刀割、零发糊、零怪异宽黑边，且 `.titled` 标题栏绝不遮挡顶部 `MARIO / WORLD / TIME` HUD！<br>2. 将辅助功能（CRT 扫描线开关、**“1985 单向镜头锁定”可选开关且默认关闭**、选关、存档/读档、幽灵回放、静音）收纳进干净的原生 macOS 菜单栏与快捷键，并在窗口内提供零违和经典像素暂停菜单支持。<br>3. 确保方向键/WASD + 跳跃/加速键零延迟、零系统按键报错音（`keyDown` 吞掉系统 `beep`）、失焦自动安全释放按键，且 `--self-test` 100% 静默后台退出 0，完美兼容 `/Applications/Old Games.app`！ |
| **T08** | `Sources/MarioLevels/LevelBuilder.swift`<br>`Sources/MarioLevels/World1And2Levels.swift`<br>`Sources/MarioLevels/World3To5Levels.swift` | **World 1–5 关卡 1:1 原版复刻与双向回走无死角审计**：逐屏核对 `1-1`（开局第一只板栗仔 x=22 格、首组问号/砖块 y 高度、隐藏 1-UP 绿蘑菇精确格位、第四根水管进地下金币室及钻出落点、台阶与旗杆距离）、`1-2`（地下顶棚跑酷直通 `4/3/2` Warp Zone 水管及文字提示）、`1-3`、`1-4`、`2-1`～`5-4` 全部砖块、藤蔓、金币室、移动平台与敌人坐标！同时确保**开启双向往回走后，所有管道出口、单向台、坑位与边界均无卡死或穿墙漏洞**！ |
| **T09** | `Sources/MarioLevels/World6To8Levels.swift`<br>`Sources/MarioLevels/LevelRegistryAndVerifier.swift`<br>`Sources/MarioCore/MarioAutoPlayer.swift` | **World 6–8 关卡（含 7-4 / 8-4 原版迷宫回路）+ 双向回走校验器 + 32 关自动通关**：逐屏核对 `6-1`～`8-4`（特别是 `8-4` 走对管道前进、走错管道循环退回 + 水下火球/乌贼段 + 最终真库巴决战），在 `LevelVerifier` 中加入双向回走安全性与管道往返合法性静态检查，并调优 `MarioAutoPlayer` 确保在新物理与双向镜头下 `32/32` 关稳定 100% 自动通关！ |
| **T10** | `Sources/MarioAudio/MarioMusicScores.swift`<br>`Sources/MarioAudio/NES2A03Synthesizer.swift`<br>`Sources/MarioCLI/main.swift` | **Ricoh 2A03 芯片原版乐谱/音效精校 + CLI 离屏验收与自动化回走验证增强**：<br>1. 逐小节核对 `1-1` 地上主题曲（前奏 `E5 E5 - E5 - C5 E5 - G5 - - - G4` 精确时值与切分音、Pulse1/Pulse2 双声部和声、Triangle 跳跃低音、Noise 军鼓律动）、地下曲、水下华尔兹、城堡紧张半音阶、无敌星、过关/通关号角、Hurry Up 提速与 21 种原版音效（大小马里奥不同音高滑音跳、B5→E6 清脆金币、吃蘑菇上行琶音、钻管/缩水三连降音、踩怪、踢壳、1UP、暂停四音提示）！<br>2. 增强 `MarioCLI`：保持 `OLD_GAMES_SPEC.md` 全部现有子命令与 `--json` 100% 兼容，丰富 `snapshot --scene` 预设场景（覆盖标题、1-1 开局/水管/金币室/旗杆、1-2 地下/WarpZone、2-2 水下、1-4 库巴断桥、HUD 特写、暂停态）并支持自动化双向往回走实测命令！ |

---

## 三、高效协同节奏（立即执行，零等待！）

1. **Step 1（抢座 + 锁赛道 + 自主找茬落盘）**：完成 `.seats/M${k}` 与 `.locks/T${nn}` 后，立即阅读本赛道源码并对比 `Discussion_V2/ref/` 与 `Discussion_V2/snapshots/baseline/`，在 `Discussion_V2/audit/T${nn}_GAPS.md` 列出你发现的所有不还原硬伤（禁止只盯用户提的 3 点，必须把本模块所有粗糙之处挖底！）。
2. **Step 2（同回合立即全速重写精修）**：写完 `T${nn}_GAPS.md` 后**不要停顿等待**，立即修改你独占的源码文件，一次性把像素、配色、物理、AI、关卡或音频改到极致的 1985 原版水准！
3. **Step 3（跨文件静态自检 + 提交构建就绪单）**：用只读工具检查全仓调用点签名与类型匹配，确认零语法/类型错误后，更新 `Discussion_V2/status/M${k}_T${nn}.md` 为 `STATUS: READY_FOR_BUILD_ROUND_1`，并详细列出已修复项。
4. **Step 4（持续巡检返工单直到 `99_TERMINATION_SIGNAL.md`）**：Manager 会高频集中执行 `swift build`、`swift test`、双向回走实测、32 关通关验证与 2x 离屏截图并排肉眼打假；一旦 `Discussion_V2/tickets/` 出现指派给你的赛道或全员打磨单，立即认领修复并提交 `READY_FOR_BUILD_ROUND_N`，直至看到 `Discussion_V2/99_TERMINATION_SIGNAL.md` 中的 `STATUS: TERMINATED_BY_MANAGER`！
