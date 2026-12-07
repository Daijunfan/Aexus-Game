import Foundation

public struct ZombieSpec: Sendable, Equatable {
    public let id: ZombieID
    public let chineseName: String
    public let englishName: String
    public let era: EraID
    public let baseHP: Double
    public let armorHP: Double
    public let speed: Double           // logical px per second
    public let biteDPS: Double
    public let isFlying: Bool
    public let isMechanical: Bool
    public let reflectsProjectiles: Bool
    public let crushesOnContact: Bool
    public let coinDropChance: Double
    public let traitSummary: String
}

public enum ZombieCatalog {
    public static let all: [ZombieSpec] = [
        // 1. Ancient Egypt
        ZombieSpec(
            id: .mummyBasic, chineseName: "木乃伊僵尸", englishName: "Mummy Zombie", era: .ancientEgypt,
            baseHP: 190, armorHP: 0, speed: 19, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.25, traitSummary: "裹着古老亚麻绷带的普通埃及僵尸"
        ),
        ZombieSpec(
            id: .mummyCone, chineseName: "路障木乃伊", englishName: "Conehead Mummy", era: .ancientEgypt,
            baseHP: 190, armorHP: 370, speed: 19, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.30, traitSummary: "头顶彩绘沙岩路障，防御翻倍"
        ),
        ZombieSpec(
            id: .mummyBucket, chineseName: "铁桶木乃伊", englishName: "Buckethead Mummy", era: .ancientEgypt,
            baseHP: 190, armorHP: 1100, speed: 18, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.45, traitSummary: "头戴坚硬青铜重桶，极耐打击"
        ),
        ZombieSpec(
            id: .raZombie, chineseName: "太阳神僵尸", englishName: "Ra Zombie", era: .ancientEgypt,
            baseHP: 320, armorHP: 0, speed: 18, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.50, traitSummary: "高举太阳权杖隔空吸走场上未拾取阳光，击杀后全数爆出返还"
        ),
        ZombieSpec(
            id: .explorerZombie, chineseName: "探险家僵尸", englishName: "Explorer Zombie", era: .ancientEgypt,
            baseHP: 340, armorHP: 0, speed: 24, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.45, traitSummary: "手持烈焰火把触碰瞬间烧毁植物，寒冰射手/冰生菜/冰霜技能可灭火"
        ),
        ZombieSpec(
            id: .tombRaiser, chineseName: "墓碑生成者", englishName: "Tomb Raiser Zombie", era: .ancientEgypt,
            baseHP: 450, armorHP: 0, speed: 17, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.50, traitSummary: "远程抛掷犬神骨头在草坪上凭空立起阻挡子弹与吞噬格子的埃及墓碑"
        ),
        ZombieSpec(
            id: .pharaohZombie, chineseName: "法老僵尸", englishName: "Pharaoh Zombie", era: .ancientEgypt,
            baseHP: 420, armorHP: 1250, speed: 16, biteDPS: 110,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.60, traitSummary: "厚重黄金石棺护体，石棺碎裂后真身法老暴起高速突进"
        ),
        ZombieSpec(
            id: .mummyGargantuar, chineseName: "埃及巨人僵尸", englishName: "Mummified Gargantuar", era: .ancientEgypt,
            baseHP: 3600, armorHP: 0, speed: 14, biteDPS: 1800,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "挥舞巨型石棺砸扁植物，半血向后排投掷木乃伊小鬼"
        ),
        ZombieSpec(
            id: .bossSphinxinator, chineseName: "狮身人面像僵尸博士", englishName: "Zombot Sphinx-inator", era: .ancientEgypt,
            baseHP: 18500, armorHP: 0, speed: 0, biteDPS: 2500,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "神秘埃及终极机甲：召唤墓碑与法老大军、沙尘暴突袭、跨两行毁灭冲撞（能量豆大招可打断！）"
        ),

        // 2. Pirate Seas
        ZombieSpec(
            id: .pirateBasic, chineseName: "海盗僵尸", englishName: "Pirate Zombie", era: .pirateSeas,
            baseHP: 190, armorHP: 0, speed: 20, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.25, traitSummary: "系着红头巾沿登船跳板进攻的水手僵尸"
        ),
        ZombieSpec(
            id: .pirateCone, chineseName: "路障海盗", englishName: "Conehead Pirate", era: .pirateSeas,
            baseHP: 190, armorHP: 370, speed: 20, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.30, traitSummary: "戴着木纹甲板路障的海盗水手"
        ),
        ZombieSpec(
            id: .pirateBucket, chineseName: "铁桶海盗", englishName: "Buckethead Pirate", era: .pirateSeas,
            baseHP: 190, armorHP: 1100, speed: 18, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.45, traitSummary: "顶着铆钉水手铁桶的重甲海盗"
        ),
        ZombieSpec(
            id: .swashbuckler, chineseName: "飞索海盗", englishName: "Swashbuckler Zombie", era: .pirateSeas,
            baseHP: 310, armorHP: 0, speed: 25, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.45, traitSummary: "抓着船帆缆绳荡秋千越过海面直接空降第 5 列甲板！弹簧豆可弹落海底秒杀"
        ),
        ZombieSpec(
            id: .seagullZombie, chineseName: "海鸥僵尸", englishName: "Seagull Zombie", era: .pirateSeas,
            baseHP: 280, armorHP: 0, speed: 26, biteDPS: 90,
            isFlying: true, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.40, traitSummary: "吊在海鸥脚下飞越海面与地刺，被玉米投手黄油命中直接秒杀坠落"
        ),
        ZombieSpec(
            id: .barrelRoller, chineseName: "滚桶僵尸", englishName: "Barrel Roller Zombie", era: .pirateSeas,
            baseHP: 320, armorHP: 950, speed: 16, biteDPS: 100,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 0.55, traitSummary: "推着大木桶碾压沿途植物，碰到地刺/钢地刺瞬间爆桶并跳出海盗小鬼"
        ),
        ZombieSpec(
            id: .impCannon, chineseName: "海盗小鬼炮", englishName: "Imp Cannon", era: .pirateSeas,
            baseHP: 880, armorHP: 0, speed: 8, biteDPS: 80,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.65, traitSummary: "架在敌船跳板端不断向我方甲板腹地抛射漫天海盗炮弹小鬼"
        ),
        ZombieSpec(
            id: .pirateCaptain, chineseName: "海盗船长僵尸", englishName: "Pirate Captain Zombie", era: .pirateSeas,
            baseHP: 520, armorHP: 0, speed: 16, biteDPS: 100,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.60, traitSummary: "肩头海盗鹦鹉周期飞出俯冲偷袭我方植物"
        ),
        ZombieSpec(
            id: .pirateImp, chineseName: "海盗炮弹小鬼", englishName: "Imp Pirate Zombie", era: .pirateSeas,
            baseHP: 160, armorHP: 0, speed: 30, biteDPS: 85,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.20, traitSummary: "由小鬼火炮或滚桶弹射进我方中后排的高速小鬼"
        ),
        ZombieSpec(
            id: .bossPlankWalker, chineseName: "海盗甲板机甲僵尸博士", englishName: "Zombot Plank Walker", era: .pirateSeas,
            baseHP: 21000, armorHP: 0, speed: 0, biteDPS: 2500,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "海盗港湾终极机甲：发射漫天海盗小鬼弹幕、飞索大军与跨海重装冲锋"
        ),

        // 3. Wild West
        ZombieSpec(
            id: .cowboyBasic, chineseName: "牛仔僵尸", englishName: "Cowboy Zombie", era: .wildWest,
            baseHP: 190, armorHP: 0, speed: 20, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.25, traitSummary: "头戴牛仔宽边帽游荡荒野的僵尸"
        ),
        ZombieSpec(
            id: .cowboyCone, chineseName: "路障牛仔", englishName: "Conehead Cowboy", era: .wildWest,
            baseHP: 190, armorHP: 370, speed: 20, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.30, traitSummary: "顶着西部皮革路障的牛仔"
        ),
        ZombieSpec(
            id: .cowboyBucket, chineseName: "铁桶牛仔", englishName: "Buckethead Cowboy", era: .wildWest,
            baseHP: 190, armorHP: 1100, speed: 18, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.45, traitSummary: "顶着淘金铁皮桶的重装牛仔"
        ),
        ZombieSpec(
            id: .prospectorZombie, chineseName: "淘金僵尸", englishName: "Prospector Zombie", era: .wildWest,
            baseHP: 290, armorHP: 0, speed: 22, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.50, traitSummary: "引燃炸药包直接飞跃到最左第 1 列，掉头往右偷袭后排！（冰系灭火或双向射手克制）"
        ),
        ZombieSpec(
            id: .pianistZombie, chineseName: "钢琴僵尸", englishName: "Pianist Zombie", era: .wildWest,
            baseHP: 820, armorHP: 0, speed: 14, biteDPS: 900,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 0.65, traitSummary: "推着酒吧立式钢琴碾压植物，弹奏欢快琴声令周围所有牛仔僵尸频繁上下换道！"
        ),
        ZombieSpec(
            id: .ponchoZombie, chineseName: "斗篷铁板僵尸", englishName: "Poncho Zombie", era: .wildWest,
            baseHP: 260, armorHP: 980, speed: 19, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.45, traitSummary: "墨西哥披风下暗藏厚重防弹铸铁炉箅"
        ),
        ZombieSpec(
            id: .chickenWrangler, chineseName: "鸡贼僵尸", englishName: "Chicken Wrangler Zombie", era: .wildWest,
            baseHP: 320, armorHP: 0, speed: 20, biteDPS: 90,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.50, traitSummary: "受击解开铁丝笼放出三行极速狂奔的闪电僵尸鸡群！闪电芦苇与地刺完美克制"
        ),
        ZombieSpec(
            id: .zombieChicken, chineseName: "闪电僵尸鸡", englishName: "Zombie Chicken", era: .wildWest,
            baseHP: 32, armorHP: 0, speed: 82, biteDPS: 115,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.10, traitSummary: "成群结队闪电般冲刺啄食植物"
        ),
        ZombieSpec(
            id: .bossWarWagon, chineseName: "西部铁甲战车僵尸博士", englishName: "Zombot War Wagon", era: .wildWest,
            baseHP: 23500, armorHP: 0, speed: 0, biteDPS: 2500,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "狂野西部终极机甲：高爆导弹锁定矿车（滑动矿车即可闪避！）、召唤鸡群与铁蹄冲撞"
        ),

        // 4. Kongfu World
        ZombieSpec(
            id: .kongfuBasic, chineseName: "功夫僵尸", englishName: "Kongfu Zombie", era: .kongfuWorld,
            baseHP: 220, armorHP: 0, speed: 22, biteDPS: 100,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.28, traitSummary: "身着练功服的武馆弟子，触碰兵器架立即拾取武器满血晋升精英！"
        ),
        ZombieSpec(
            id: .monkCone, chineseName: "路障武僧僵尸", englishName: "Conehead Monk", era: .kongfuWorld,
            baseHP: 220, armorHP: 420, speed: 21, biteDPS: 100,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.35, traitSummary: "头顶练功木桩护具的武僧，也可拾取兵器架进化"
        ),
        ZombieSpec(
            id: .torchMonk, chineseName: "火把武僧僵尸", englishName: "Torch Kongfu Zombie", era: .kongfuWorld,
            baseHP: 420, armorHP: 0, speed: 26, biteDPS: 110,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.50, traitSummary: "挥舞少林烈火棍瞬间焚毁触碰的植物，唯有冰系攻击可扑灭火光"
        ),
        ZombieSpec(
            id: .qigongZombie, chineseName: "气功僵尸", englishName: "Qigong Zombie", era: .kongfuWorld,
            baseHP: 560, armorHP: 0, speed: 16, biteDPS: 105,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.55, traitSummary: "运起吸星气功将整行植物强行向右吸移一格（白萝卜可稳稳镇守整行！）"
        ),
        ZombieSpec(
            id: .drinkingMonk, chineseName: "双截棍醉拳武僧", englishName: "Nunchaku Master Zombie", era: .kongfuWorld,
            baseHP: 640, armorHP: 0, speed: 28, biteDPS: 130,
            isFlying: false, isMechanical: false, reflectsProjectiles: true, crushesOnContact: false,
            coinDropChance: 0.55, traitSummary: "舞动旋风双截棍格挡反弹普通豌豆，需用激光、火焰或投掷植物击破"
        ),
        ZombieSpec(
            id: .powderKegZombie, chineseName: "火药桶自爆僵尸", englishName: "Exploding Keg Zombie", era: .kongfuWorld,
            baseHP: 520, armorHP: 0, speed: 25, biteDPS: 1200,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.50, traitSummary: "怀抱引燃霹雳火药桶冲向防线自爆，冰系可浇灭引信"
        ),
        ZombieSpec(
            id: .bronzeGargantuar, chineseName: "少林铜人巨像", englishName: "Bronze Gargantuar", era: .kongfuWorld,
            baseHP: 4200, armorHP: 800, speed: 14, biteDPS: 2000,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "刀枪不入的巨型机关铜人，挥舞千斤铜锤震碎植物"
        ),
        ZombieSpec(
            id: .bossGrandmasterMech, chineseName: "持刀大侠机甲宗师", englishName: "Blade-Wielding Hero Mech", era: .kongfuWorld,
            baseHP: 26000, armorHP: 0, speed: 0, biteDPS: 2500,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "功夫世界终极首领：挥斩横贯草坪的半月刀气、布设兵器架并召唤铜人阵"
        ),

        // 5. Far Future
        ZombieSpec(
            id: .futureBasic, chineseName: "未来僵尸", englishName: "Future Zombie", era: .farFuture,
            baseHP: 210, armorHP: 0, speed: 20, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.25, traitSummary: "身着悬浮太空制服的未来时空僵尸"
        ),
        ZombieSpec(
            id: .roboCone, chineseName: "机甲路障僵尸", englishName: "Robo-Cone Zombie", era: .farFuture,
            baseHP: 250, armorHP: 1950, speed: 14, biteDPS: 120,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.65, traitSummary: "重型橙色锥形步行机甲，脉冲黄桃可令其长时间瘫痪死机"
        ),
        ZombieSpec(
            id: .jetpackZombie, chineseName: "喷气背包僵尸", englishName: "Jetpack Zombie", era: .farFuture,
            baseHP: 340, armorHP: 0, speed: 29, biteDPS: 95,
            isFlying: true, isMechanical: true, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.45, traitSummary: "喷射离子尾焰飞越低矮植物与地刺（高坚果与全息屏障可拦截）"
        ),
        ZombieSpec(
            id: .shieldZombie, chineseName: "电磁盾机甲", englishName: "Shield Zombie", era: .farFuture,
            baseHP: 650, armorHP: 1400, speed: 15, biteDPS: 105,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.65, traitSummary: "张开跨越上下 3 行的蔚蓝电磁力场护盾吸收普通子弹，激光豆可穿透、脉冲黄桃可破盾！"
        ),
        ZombieSpec(
            id: .mechaFootball, chineseName: "机械橄榄球僵尸", englishName: "Mecha-Football Zombie", era: .farFuture,
            baseHP: 1650, armorHP: 0, speed: 21, biteDPS: 110,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.70, traitSummary: "不啃食植物而是用机械铁肩将植物一格格撞退挤出草坪！"
        ),
        ZombieSpec(
            id: .discoTron3000, chineseName: "迪斯科3000机甲", englishName: "Disco-tron 3000", era: .farFuture,
            baseHP: 1850, armorHP: 0, speed: 14, biteDPS: 110,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.75, traitSummary: "闪烁霓虹灯球不断在上下四方全息传送喷气伴舞僵尸"
        ),
        ZombieSpec(
            id: .gargantuarPrime, chineseName: "未来机甲巨人", englishName: "Gargantuar Prime", era: .farFuture,
            baseHP: 4400, armorHP: 0, speed: 14, biteDPS: 2200,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "从太空空降的重装机甲巨人，双眼周期向后排植物扫射高能毁灭激光"
        ),
        ZombieSpec(
            id: .bossTomorrowTron, chineseName: "明日机甲僵尸博士", englishName: "Zombot Tomorrow-tron", era: .farFuture,
            baseHP: 30000, armorHP: 0, speed: 0, biteDPS: 2800,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "未来世界终极机甲：发射锁定导弹炸毁植物与能量瓷砖、传送机甲军团、双行等离子冲撞"
        ),

        // 6. Dark Ages
        ZombieSpec(
            id: .peasantBasic, chineseName: "中世纪农夫僵尸", englishName: "Peasant Zombie", era: .darkAges,
            baseHP: 200, armorHP: 0, speed: 20, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.25, traitSummary: "夜幕古堡外游荡的中世纪农夫僵尸"
        ),
        ZombieSpec(
            id: .peasantCone, chineseName: "路障农夫僵尸", englishName: "Conehead Peasant", era: .darkAges,
            baseHP: 200, armorHP: 380, speed: 20, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.32, traitSummary: "戴着木箍尖顶帽的农夫僵尸"
        ),
        ZombieSpec(
            id: .knightZombie, chineseName: "铁甲骑士僵尸", englishName: "Knight Zombie", era: .darkAges,
            baseHP: 240, armorHP: 1850, speed: 16, biteDPS: 115,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.65, traitSummary: "头戴厚重中世纪十字铁盔，防御力堪比机甲"
        ),
        ZombieSpec(
            id: .jesterZombie, chineseName: "宫廷小丑僵尸", englishName: "Jester Zombie", era: .darkAges,
            baseHP: 430, armorHP: 0, speed: 23, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: true, crushesOnContact: false,
            coinDropChance: 0.65, traitSummary: "高速杂耍旋转将豌豆、卷心菜、西瓜、椰子炮等实体子弹原路反弹轰杀我方植物！激光豆/火龙草/闪电芦苇完美克制"
        ),
        ZombieSpec(
            id: .wizardZombie, chineseName: "暗黑大法师僵尸", englishName: "Wizard Zombie", era: .darkAges,
            baseHP: 520, armorHP: 0, speed: 15, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.70, traitSummary: "在后排挥舞羊头魔杖将我方植物变成毫无战斗力的绵羊，击杀法师后所有绵羊立即恢复原身！"
        ),
        ZombieSpec(
            id: .darkImp, chineseName: "暗黑魔龙小鬼", englishName: "Imp Dragon Zombie", era: .darkAges,
            baseHP: 240, armorHP: 0, speed: 30, biteDPS: 95,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: false,
            coinDropChance: 0.30, traitSummary: "披着火龙玩偶皮套免疫火焰伤害的敏捷小鬼"
        ),
        ZombieSpec(
            id: .darkGargantuar, chineseName: "暗黑重锤巨人", englishName: "Dark Ages Gargantuar", era: .darkAges,
            baseHP: 4000, armorHP: 400, speed: 14, biteDPS: 2200,
            isFlying: false, isMechanical: false, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "挥舞狼牙铁锤砸碎防线的暗黑巨人"
        ),
        ZombieSpec(
            id: .bossDarkDragon, chineseName: "暗黑巨龙僵尸博士", englishName: "Zombot Dark Dragon", era: .darkAges,
            baseHP: 32000, armorHP: 0, speed: 0, biteDPS: 3000,
            isFlying: false, isMechanical: true, reflectsProjectiles: false, crushesOnContact: true,
            coinDropChance: 1.0, traitSummary: "黑暗时代终极魔龙机甲：喷吐焚尽双行的炼狱龙炎、召唤大法师与小丑军团"
        )
    ]

    public static let byID: [ZombieID: ZombieSpec] = {
        Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    }()

    public static func spec(for id: ZombieID) -> ZombieSpec {
        byID[id]!
    }
}
