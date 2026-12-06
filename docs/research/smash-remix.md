# Super Smash Flash 与 Mario Remix: Boss Edition 来源与补丁记录

调查日期：2026-12-06（Asia/Shanghai）。此记录描述原始资料与静态字节码分析；运行结果由 Manager 的最终验收报告记录。

## 原版与来源

| 项目 | Super Smash Flash | Mario Remix: Boss Edition |
|---|---|---|
| 作者 | Gregory McLeod / Cleod-9 / McLeodGaming | Phendrana |
| 首发 | 2006-08-21 | 2008-01-29 |
| 原站 | https://www.newgrounds.com/portal/view/333995 | https://www.newgrounds.com/portal/view/422430 |
| 发布方/镜像页面 | https://www.supersmashflash.com/play/ssf1/ | https://www.newgrounds.com/portal/view/422430 |
| 保存的 SWF | https://www.supersmashflash.com/flash/games/SuperSmash | https://uploads.ungrounded.net/422000/422430_Mario_Remix_Boss_Edition.swf |
| 大小 | 8,833,126 bytes | 9,288,225 bytes |
| 原版 SHA-256 | 395d8a67da92d6f7f5ab84a229da671a94086f9c672453f1d073f73cc6c43731 | 6634efeed0767e0ef6554577044e802e08347c91f5c704543a00d55bd35e6100 |
| SWF 舞台 | 700 × 400，30 fps | 725 × 550，25 fps |
| 平台 | Flash / AVM1 | Flash / AVM1 |

SSF 的 Newgrounds 作者说明列出 28 名角色、Classic、Adventure、All-Star、Multi-man Melee、Target Test 与 VS 等模式。其原站列出 Daily Feature（2006-08-22）和 Best of the Month（2006-08）。官方维护的 SSF1 页面提供原作与离线版，并明确列出双人键位。因此本合集选取初代而非体积和运行条件不同的 SSF2。

Remix 作者原站说明为 35 位跨系列 Boss、道具系统与小游戏。原站标识 Phendrana 和 2008-01-29；本地文件来自作者 Newgrounds 官方 CDN。曾与 MarioSonicGames 较早镜像交叉比较：仅四份脚本有语义差异，官方版保留了 Boss 清除状态、金币、Yoshi 的 SharedObject 自动保存与读取，故采用官方版。镜像网页的 662 × 500 是页面缩放尺寸，SWF 内部实际舞台为 725 × 550；显示应以内部尺寸为准。

## 操作

| 游戏 | 一号玩家 | 二号玩家 / 其他 |
|---|---|---|
| Super Smash Flash | 方向键移动，O 跳跃，P 攻击；方向键与 P 配合不同招式 | WASD 移动，G 跳跃，F 攻击；Backspace 暂停 |
| Mario Remix: Boss Edition | 左右方向键移动，↓ 蹲下；A 按住加速，S 跳跃踩踏，D 道具特殊攻击 | 1–6 使用道具栏；鼠标选择 Boss、商店与菜单 |

SSF 键位由官方页面与原始 ActionScript 交叉核实。Remix 键位由角色 EnterFrame 中的 Key.isDown(37/39/40/65/83/68) 以及根 keyListener 数字键处理读取。

## 无敌补丁

原版均保持下载字节不变。补丁使用 Python 标准库重新编码 AVM1 和 SWF 标签；原版 SHA-256 不匹配时拒绝处理。super-smash-flash.py 内包含两款共用的字节码容器工具；mario-remix-boss.py 导入该本地模块，不需要网络或 FFDec 才能重建。

### Super Smash Flash

产物：OriginalPlayer/games/super-smash-flash/invincible.swf

补丁 SHA-256：aaae15f359a4ad1a9968a88b0ee6a78757f92723e6fee931c9023ddb623c747f

原作把角色引擎复制到各竞技场的 clip-load 代码中。全面扫描发现 **73 份一号玩家引擎（实例 ground）与 40 份二号玩家引擎（实例 player2）**。这 113 份引擎共修改 452 个函数，防止只覆盖某个训练场的遗漏：

- checkhit、hit：仅在 _root.player1.control == "human" 或相应 P2 条件时提前返回，阻止人类玩家伤害百分比增长与受击击飞；CPU 保留全部原始伤害逻辑。
- checkPoints：保留原作回场时 jumps 清零，人类玩家回场不计死亡、自杀、不扣分；CPU 评分与胜负保持原逻辑。
- checkdeath：保留原作的边界判断与回场动画，执行前后保存/恢复人类玩家的 lives、_root.p1lives，伤害百分比归零。掉出场外可回场而不消耗存量。
- 原作菜单、角色解锁、对手 AI、对手受伤、关卡序列不改。双人同时无敌时适合无限对练；需要分胜负时使用原版。

运行可观察变量：_root.p1health、_root.p2health、_root.p1lives；当前舞台 _root.stage，P1 真实状态 _root.stage.ground.health/lives/dead，P2 _root.stage.player2.health/lives/dead，图像角色 _root.stage.player1._x/_y。

根时间线主要标签：titlescreen 276、main 277、singleplayer 284、vs 300、VS Mode 317（初始化）、VS Mode Menu 318、Level Select 319、greenhills 320、Adventure 361、Adventure Menu 362、Classic 389、Classic Menu 390、Training Mode 459、Training Mode Menu 460。

### Mario Remix: Boss Edition

产物：OriginalPlayer/games/mario-remix-boss/invincible.swf

补丁 SHA-256：6122f3eeedb764eb228191e0617a68edd1be9bd9f2f79a5d8ce0f64fe601939d

玩家不是数字血条，而是 _global.characterStatus（smallMario / largeMario / fireMario / iceMario / deathMario），配合库存中的 1-up 和 _global.marioLives。

- 根 frame 2 的 marioHurt、marioDeath、marioLivesCheck 提前返回，仅阻止玩家受伤/变小/失去生命。
- gameOverFunction 在关卡活跃时恢复角色到该关原始出生点，并归零速度、重力；不重置 Boss、不跳关、不改 Boss 血量。非活跃场景仍使用原始菜单跳转。
- 原作使用 parentMario / parentLuigi 模板动态复制为 character。所有模板与直接角色的 73 个 EnterFrame 处理器都加入出生点缓存和掉落保护，只有实际名为 character 的克隆执行回场逻辑。
- 在进入原作 625px 掉落分支前，于 600px 回场，避免播放死亡声音与越界后卡死。
- sprite 389 / frame 2 唯一的直接玩家死亡赋值被置空。
- 共 78 处语义修改；敌人生命、受击、AI、解锁和奖励代码保持原样。

运行可观察变量：_global.characterStatus、_global.marioLives、_global.inStage、_root.character._x/_y、_root.enemy.enemyHealth、_global.enemiesDefeated。
菜单标签：title 117、mainMenu 206；Boss 示例 motherBrain 268、crocomire 270、whispyWoods 324。

## 实际碰撞观察副本

两份脚本支持：

~~~sh
python3 scripts/swf/super-smash-flash.py --observe-contact --source OriginalPlayer/games/super-smash-flash/original.swf --out /path/to/temporary/observed.swf
python3 scripts/swf/mario-remix-boss.py --observe-contact --source OriginalPlayer/games/mario-remix-boss/invincible.swf --out /path/to/temporary/observed.swf
~~~

观察模式只接受原版/当前补丁的已知散列，并拒绝输出到 OriginalPlayer。它不改变游戏状态，只新增 Trace；不能将观察副本作为原版或发行资源。

- SSF 输出 SSF_CONTACT：使用原作攻击盒几何命中、pNhurt 和 !fading 条件，位于无敌提前返回之前，记录玩家号、伤害百分比、尝试伤害、控制类型、生命与场景。这是实际接触，不是定时伪造受击事件。
- Remix 输出 REMIX_CONTACT：在原作 marioHurt 被调用时、无敌分支之前记录角色状态、生命、Boss 生命、坐标、场景。
- Manager 应结合持续帧采样，验证原版损血/死亡与相同场景无敌版多次接触后仍存活，并验证对手仍可受伤与正常进入后续场景。

生成时的四份临时观察副本及源散列清单位于 Discussion/.seats/M6/contact-observers。Discussion 最终清理后可以按上述命令复现。

## 离线依赖审查

Remix 只有四个广告/站点 getURL 处理器，没有远程关卡或游戏素材加载。

SSF 包含广告/作者链接，以及 frame 6 中独立的 Mochibot 旧统计脚本（请求 mochibot.com/my/core.swf）。其不参与关卡逻辑，原生 Flash localWithFile sandbox 下主动返回。离线宿主应禁用远程访问；需要把已拦截的可选旧统计请求与必需素材缺失区别记录。保留原始 SWF，不通过篡改原版去删除作者信息。

## 静态审阅边界

使用 JPEXS FFDec 26.6.0 无界面导出原作和派生文件，确认修改后的函数与原始作用域一致、AVM1 跳转和标签大小重新计算正确，且原作的 5,298（SSF）与 2,578（Remix）脚本可解析。字节码生成和静态反编译不构成运行验收；此 Member 没有启动浏览器、Ruffle、游戏、编译、测试或打包。正式运行证明由 Manager 的最终报告给出。

## 原生菜单输入路径（静态舞台坐标）

以下坐标来自反编译的按钮命中形状、PlaceObject 变换与加载时的动态位置赋值。它们是可复现的交互输入提示，运行通过与否以 Manager 记录为准。

**Super Smash Flash（700×400）**：首次进入，在根帧 2 点 (548,355)。若无本地存档，根帧 4 点名字输入 (373,333)，输入任意本地昵称，点 (530,334) 保存；根帧 5 点 (516,344) 继续。根帧 6 的介绍可点 (350,204) 跳过；根帧 276 再点同位置进入主菜单。在根帧 277 点 VS (231,159)，根帧 300 点 Melee (211,194)。角色选择根帧 318 默认 P1、P2 都是人类；需要 CPU 时单击 P2 切换器 (259,253) 一次。将 P1 筹码从 (172,224) 拖至 Mario (405,140)，P2 筹码从 (274,224) 拖至 Link (452,140)。两名角色名称均非空后，点开始 (630,305)，再在根帧 319 点 Green Hills (155,145)。正常进入根帧 320 的对战。

**Mario Remix: Boss Edition（725×550）**：根帧 1 的预加载器将根时间线暂停，等载入率等于 100% 后，其子动画 120 切到 loaded（子帧 3）。点 Play (362,339)，按钮 119 的 release 恢复根时间线。根帧 117 再点开始 (362,455)，等待方向说明停在根帧 163，点继续 (183,457)。等待主菜单根帧 206，首次存档列表 pos1 时点 Crocomire (202,312)，进入 startScreen 217，随后进入 270/271。Crocomire 默认生命 13，玩家起点 (130,350)，Boss 位于右方 x≈613。Root 271 停止属于正常设计；角色与敌人在 clip EnterFrame 中继续活动。

Mother Brain 虽然是根时间线排序中的首个 Boss 标签 268，但其真实菜单要求至少击败 20 个 Boss，不能作为初始存档的首场战斗。Crocomire 没有该门槛。

Crocomire 的正常状态有三处可以踩踏的头部区域，世界坐标分别为 x539–573/y282–303、x572–607/y263–284、x607–665/y245–266。角色脚底需要在下降时（ySpeed < 0）进入该区域，每次踩踏扣一点 Boss 生命并给玩家向上速度 12。受伤动画持续约 30 帧。走入其身体 x529–712/y352–452 可以触发玩家受击。胜利后金币增加 5、Yoshi 数量增加 1，首次击败还会增加 enemiesDefeated 并标记 crocomireDefeated，再回到主菜单。
