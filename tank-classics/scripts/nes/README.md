# NES 实时 RAM 与选关

OriginalPlayer/nes-live.js 在真实 JSNES 帧边界更新游戏内存。Battle City、Tank 1990、Missile Tank 共用战斗循环，但各自使用原作的关卡表。选关等候游戏进入战斗，在原生关卡载入路径切换地图。开启秘籍不会创建第二名玩家；冻结按战斗帧倒计时。Iron Tank 使用独立的装甲、生命与弹药地址。

在项目根目录运行 node scripts/nes/verify-live.cjs。它从真实标题进入战斗，逐一到达 35/50/50 个关卡位置，读取碰撞和 PPU 数据，并在双人实战中检查独立生命与冻结自动解除。部分后段关卡复用地形。
