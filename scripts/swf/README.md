# Tank Classics — 原版文件与无敌版变体 SHA-256 清单及补丁原理

本合集共收录 **18 款** 100% 真实原版经典坦克游戏（4 款红白机 FC `.nes` ROM + 14 款 Flash `.swf`），全部经本地无头实机验证通过、零外网依赖离线运行。

## 全量 SHA-256 与无敌版补丁总表

| # | ID | 作品名称 | 分类 | 引擎 | 年份 | 原版 SHA-256 | 无敌版 SHA-256 / RAM 金手指 | 无敌版原理说明 |
| ---: | :--- | :--- | :--- | :--- | ---: | :--- | :--- | :--- |
| 1 | `battle-city-1985` | 坦克大战 1985 (Battle City) | `fc` | `NES` | 1985 | `a869aead5b6957fc62002ff9636e048cc34baf0100d629b07dc51aa18f220c0c` | RAM Cheats: `0x0051=9`, `0x0052=9`, `0x0089=10`, `0x008A=10`, `0x0045=20`, `0x0101=96`, `0x0102=96` | P1/P2 无限生命（锁定 9 命，单人模式不误刷 P2）+ 永久头盔无敌护盾 + 满级三星穿钢炮 + 吃铁锹老家永久钢板加固 |
| 2 | `tank-1990` | 90 坦克 (Tank 1990) | `fc` | `NES` | 1990 | `ec453e7e3cc1d49d11d5860ced7f9e1235e2c7d33927bd6073b631754dc08dbb` | RAM Cheats: `0x0051=9`, `0x0052=9`, `0x0089=10`, `0x008A=10`, `0x0045=20`, `0x0101=96`, `0x0102=96` | P1/P2 无限生命（锁定 9 命，单人模式不误刷 P2）+ 永久头盔无敌护盾 + 满级三星穿钢炮 + 吃铁锹老家永久钢板加固 |
| 3 | `fc-extra-missile-tank` | 导弹坦克 (Missile Tank) | `fc` | `NES` | 1990 | `97556d5969b859f4229c96f8b5c88f01f5bdfd4306df713f99f81cfc808f06c4` | RAM Cheats: `0x0051=9`, `0x0052=9`, `0x0089=10`, `0x008A=10`, `0x0045=20`, `0x0101=96`, `0x0102=96` | P1/P2 无限生命（锁定 9 命，单人模式不误刷 P2）+ 永久头盔无敌护盾 + 满级三星穿钢炮 + 吃铁锹老家永久钢板加固 |
| 4 | `fc-extra-iron-tank` | 钢铁坦克：诺曼底登陆 (Iron Tank: The Invasion of Normandy) | `fc` | `NES` | 1988 | `e219538626a929b5b6c570b9b2d9843afba171d3032de0bd3122f38077a71184` | RAM Cheats: `0x01D1=9`, `0x0306=32`, `0x0039=37`, `0x003A=37`, `0x003B=37`, `0x003C=37` | 无限生命（锁定 9 命）+ 满装甲血量不死 + 全套 V/F/B/L 特种穿甲与爆破弹无限弹药 |
| 5 | `tank-2010` | 坦克大战 2010 (Tank 2010) | `campaign` | `SWF` | 2010 | `228c0034f7fa8d0c213f07026113a9dca1e5d66b751f3cdba98e04784be59bde` | `f64cf9e484bedad7a1e0dcef3867ff5301e5c463ee9e5f0f382b27732424f390` | 无限护甲 + 无限生命（精准修补玩家坦克护甲与生命扣减字节码，敌方坦克与砖墙受击判定 100% 保持原版） |
| 6 | `awesome-tanks-2` | 绝地坦克 2 (Awesome Tanks 2) | `campaign` | `SWF` | 2012 | `1b14a3c0f7b5f4879cde78df09dd33ed49c7d907640af46c6273720f3c736de5` | `463ddeb72a9c6058637c6bb8873df5b3c593e5056bc410a31bc15bf2170f72c1` | 全免疫无敌装甲（同时将炮弹受击 BulletHit 与喷火灼烧 processOnFire 伤害归零，完整保留特效音效与敌方受击判定） |
| 7 | `bubble-tanks-1` | 泡泡坦克 1 (Bubble Tanks) | `campaign` | `SWF` | 2007 | `533db191718656a05ccb63853e507e4614d0cfd574f21974378ca4b99009c3ee` | `88a0ebc8f0617ecbb5e57a5116994c15afe82c933f7bef639538232773eb93b8` | 绝对无敌装甲（AVM1 字节码补丁：AvatarHit 撞击扣血倍率 3→0，CheckBulletCollision 子弹扣血 Subtract→Pop，完整保留吞噬进化与敌人伤害） |
| 8 | `bubble-tanks-2` | 泡泡坦克 2 (Bubble Tanks 2) | `campaign` | `SWF` | 2008 | `927f6cb37d92c3b5e528e06a39ae5956bb815faf57ec6ccbec180078ee32919a` | `f1008c9fb03e36f95f1ac39944e52d0f9cf768ae21a088f0dfccdca1d6448e6f` | 绝对无敌装甲（AVM1 字节码补丁：AvatarHit 扣血倍率 3→0，CheckBulletCollision 子弹扣血 Subtract→Pop，完整保留全部分支进化路线） |
| 9 | `bubble-tanks-arenas` | 泡泡坦克竞技场 (Bubble Tanks Arenas) | `campaign` | `SWF` | 2010 | `31429e44a3d47ef74cd2fd55cfe0a311e0280504c1f349761d12d529a82a70f0` | `1e25170fae577fb049a836ba8db55fa0ccb0f81e17ce64f38b57e79961e0acb8` | 绝对无敌装甲（AVM2 ABC 尾部跳板补丁：_-Qo.Damage 检测 objData.intType == 1 时直接 returnvoid，玩家零伤而敌军正常受击） |
| 10 | `tank-trouble` | 坦克动荡 (Tank Trouble) | `maze` | `SWF` | 2007 | `8f30b15e2bbcb0aaea78dd7c74b1c9527ffc37bdff5c91dd3fab75c47b1a135e` | `59bbb1b75588fe61eb89b64d66bc7e2209cc8701d1831bf7c2621d087a97c0d4` | 1P 无敌护盾（拦截 destroyTank 对 tank0 的销毁判定，免疫反弹子弹、激光、导弹与自伤） |
| 11 | `maze-wii-tanks` | Wii 坦克 Flash 版 (Wii Tanks! Flash Edition) | `maze` | `SWF` | 2008 | `3e668532298c44a051590b1f5292ec8857cd9575f4a036bc3cd853a5f4a98b18` | `7fbe7b096b6b00b6c96c312f199bf855f49a7c7b6b408ca3c3bfbc915c5cbedf` | 玩家坦克绝对无敌（修改 player_CheckDeath 销毁阈值，免疫一切敌军炮弹与地雷爆炸） |
| 12 | `maze-super-tank` | 超级坦克 (SuperTank) | `maze` | `SWF` | 2008 | `638a9733b0e22ed8993d37bd4c1eab7836075bf013b4a6809a5afb19dcf9c2cc` | `6bc7ad60e3b897abb333e28a448c30ca1e37f162466bf82f0ff34e5c8a4c6462` | 无限装甲无敌版（跳过 hurt() 扣血与 die() 失败函数体，血量恒定 100%） |
| 13 | `indestructotank-1` | 毁灭坦克 1 (IndestructoTank!) | `ballistics` | `SWF` | 2007 | `0423c352152a5bdf639cf5ba9171ceb8df12b310d50a9a9914f20fdd04aa0bbc` | `e88f42fd749203dfea342b6b4f2fc3743b55b5a721f18f8b4bd0e27dace9e3f2` | 无限燃料（AVM1 字节码将每帧燃料扣减 Push f64:0.25 原位归零，永不耗油） |
| 14 | `indestructotank-2` | 毁灭坦克 2 (IndestructoTank! 2) | `ballistics` | `SWF` | 2008 | `a8de8f6341ec3116632fe48885adcea559d7e87ac9c5baa3df3ede04b0d6dc91` | `72cc4e056b99859f937ac3f4b8e56b8969e68f9a7186bae07108557ba32c76bf` | 无限燃料（AVM1 字节码将每帧燃料扣减 Push f64:0.8 原位归零，畅玩冲天连击） |
| 15 | `indestructotank-ae` | 毁灭坦克 周年版 (IndestructoTank! AE) | `ballistics` | `SWF` | 2009 | `0650d1f287f1fcd007c1135aa3bb624ba2fb4bbec5bf1cc681c066131a07f126` | `c52d53822a9f023223ddefcb7da497c29421b8ac68851f3e94f7f1daadf4d60d` | 无限燃料（AVM2 DoABC 将 fuel 的 decrement 0x93 原位替换为 nop 0x02） |
| 16 | `ballistics-power-tank` | 重装火力坦克 (Power Tank) | `ballistics` | `SWF` | 2008 | `2cef3ed6ce0a33b4e0a1d63a702bb1549f1a31940c52b9be58fe51b2b39ca9eb` | `416bb1595766a6cf1558ba8cddcda3f3b7fd7cb62d60eddad2ab7581d4c65d19` | 无限生命（AVM1 将 _root.lives-- 递减指令 0x51 原位替换为无副作用保栈 0x4A） |
| 17 | `ballistics-big-battle-tanks` | 大坦克抛物线炮战 (Big Battle Tanks) | `ballistics` | `SWF` | 2010 | `882cf3d2f6129cd92190b63b75afe59210c37dad26e01909a2652ef158d62f8d` | `1947b0b5c693b20d79a4e7cdd23b9d0125802a0aaf681be2c8f4e81bdca065e5` | 玩家坦克无敌（AVM2 DoABC 将 _playerInfo.health -= damage 的 getlocal_1 + subtract 原位替换为 nop; nop，敌方照常受击） |
| 18 | `bonus-m10-bubble-tanks-td` | 泡泡坦克塔防 1.5 (Bubble Tanks Tower Defense 1.5) | `ballistics` | `SWF` | 2010 | `0951a32408f09eba92c576bb58f6880f60b5568f9fcd2d3f573aec405edd7a69` | `4a3141efdf9962e756c3fbfa5bd0500e5b0773f9aa5ecc0acb2d86a62ac19c6c` | 无限生命无敌版（AVM2 单字节修补 Main.EnemyFinished 中的 LIVES decrement 为 nop，漏怪不扣命） |

## 补丁复现与验证

- **Flash SWF 字节码无敌版**：所有 14 款 SWF 无敌版均通过对原版 AVM1 (`DoAction` / `PlaceObject2 ClipAction`) 或 AVM2 (`DoABC`) 字节码执行零长度变化的原位指令补丁（如将扣血/耗油操作数归零、将生命递减 `Decrement 0x51` 替换为无副作用保栈 `ActionToNumber 0x4A` 或 AVM2 `nop 0x02`）生成，保留 100% 原作画面、音效、受击反馈与敌人可击杀逻辑。对应脚本位于 `scripts/swf/patch_*.py`。
- **FC NES RAM 金手指引擎**：所有 4 款 FC 经典坦克均运行未经篡改的真实 iNES ROM，在无头 `JSNES` 实证锁定 P1/P2 生命、护盾与老家钢板 RAM 地址后，由 `OriginalPlayer/nes-host.js` 在无敌模式下逐帧写入锁定，原版模式下完全不介入。
- **校验命令**：运行 `tank-classics verify-catalog --json` 可实时核验全部 18 款原版及无敌版文件的 SHA-256 完整性与 iNES 文件头。
