import Foundation

public enum StageCatalog {
    public static let adventureStages: [StageDefinition] = [
        // 第一章：白天前院 (1-1 ~ 1-5)
        StageDefinition(
            id: "adv_1_1", code: "1-1", titleZh: "前院初试：双效觉醒", subtitleZh: "豌豆向日葵与阳光土豆雷首秀",
            mode: .adventure, scene: .day, startingSun: 150, flagCount: 1, wavesPerFlag: 4,
            rewardPlant: .squashNut, rewardCoins: 150,
            zombiePool: [.hybridBrowncoat, .coneheadPeaZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_1_2", code: "1-2", titleZh: "烈焰防线：火炬坚果", subtitleZh: "豌豆穿过火炬坚果化身烈焰火球",
            mode: .adventure, scene: .day, startingSun: 150, flagCount: 2, wavesPerFlag: 4,
            rewardPlant: .sunScaredyShroom, rewardCoins: 180,
            zombiePool: [.hybridBrowncoat, .coneheadPeaZombie, .poleVaultingNutZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_1_3", code: "1-3", titleZh: "双盾来袭：铁桶铁门", subtitleZh: "大蒜花吞噬换行与穿透尖刺破敌",
            mode: .adventure, scene: .day, startingSun: 150, flagCount: 2, wavesPerFlag: 5,
            rewardPlant: .goldMagnetNut, rewardCoins: 220,
            zombiePool: [.hybridBrowncoat, .coneheadPeaZombie, .bucketScreenDoorZombie, .poleVaultingNutZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_1_4", code: "1-4", titleZh: "惊喜初现：盲盒尸潮", subtitleZh: "小心死后爆出未知怪物的盲盒僵尸",
            mode: .adventure, scene: .day, startingSun: 175, flagCount: 2, wavesPerFlag: 5,
            rewardPlant: .solarTwinSunflower, rewardCoins: 260,
            zombiePool: [.hybridBrowncoat, .coneheadPeaZombie, .bucketScreenDoorZombie, .blindBoxZombie, .newspaperGatlingZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_1_5", code: "1-5", titleZh: "白昼总攻：极寒冲锋", subtitleZh: "寒冰橄榄球领衔前院终极尸潮",
            mode: .adventure, scene: .day, startingSun: 200, flagCount: 3, wavesPerFlag: 5,
            rewardPlant: .winterMelonFume, rewardCoins: 350, rewardDiamonds: 1,
            zombiePool: [.coneheadPeaZombie, .bucketScreenDoorZombie, .frostFootballZombie, .blindBoxZombie, .newspaperGatlingZombie, .flagFrenzyZombie]
        ),

        // 第二章：黑夜墓地 (2-1 ~ 2-5)
        StageDefinition(
            id: "adv_2_1", code: "2-1", titleZh: "暗夜无光：墓碑魅影", subtitleZh: "无天降阳光，阳光胆小菇与阳光向日葵挑大梁",
            mode: .adventure, scene: .night, startingSun: 125, flagCount: 2, wavesPerFlag: 4, initialGraveCount: 5,
            rewardPlant: .graveMineBuster, rewardCoins: 200,
            zombiePool: [.hybridBrowncoat, .coneheadPeaZombie, .newspaperGatlingZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_2_2", code: "2-2", titleZh: "拆碑埋雷：红温读报", subtitleZh: "墓碑埋雷者吞碑产阳，小心暴走机枪大爷",
            mode: .adventure, scene: .night, startingSun: 125, flagCount: 2, wavesPerFlag: 5, initialGraveCount: 7,
            rewardPlant: .hypnoPeashooter, rewardCoins: 240,
            zombiePool: [.coneheadPeaZombie, .newspaperGatlingZombie, .bucketScreenDoorZombie, .blindBoxZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_2_3", code: "2-3", titleZh: "烈焰舞步：午夜迪斯科", subtitleZh: "火焰迪斯科召唤自爆伴舞团席卷墓地",
            mode: .adventure, scene: .night, startingSun: 150, flagCount: 2, wavesPerFlag: 5, initialGraveCount: 7,
            rewardPlant: .redEyeShroom, rewardCoins: 280,
            zombiePool: [.coneheadPeaZombie, .bucketScreenDoorZombie, .flameDiscoZombie, .frostFootballZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_2_4", code: "2-4", titleZh: "以彼之道：红眼反水", subtitleZh: "用红眼菇与魅惑射手策反重装军团",
            mode: .adventure, scene: .night, startingSun: 150, flagCount: 3, wavesPerFlag: 5, initialGraveCount: 8,
            rewardPlant: .jalapenoNut, rewardCoins: 320,
            zombiePool: [.bucketScreenDoorZombie, .flameDiscoZombie, .frostFootballZombie, .blindBoxZombie, .newspaperGatlingZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_2_5", code: "2-5", titleZh: "墓园震颤：武装巨人", subtitleZh: "头戴特大号钢盔的武装伽刚特尔降临黑夜",
            mode: .adventure, scene: .night, startingSun: 175, flagCount: 3, wavesPerFlag: 6, initialGraveCount: 9,
            rewardPlant: .sunPumpkinCactus, rewardCoins: 420, rewardDiamonds: 1,
            zombiePool: [.bucketScreenDoorZombie, .flameDiscoZombie, .frostFootballZombie, .blindBoxZombie, .armoredGargantuar, .flagFrenzyZombie]
        ),

        // 第三章：后院泳池 (3-1 ~ 3-5)
        StageDefinition(
            id: "adv_3_1", code: "3-1", titleZh: "六路碧波：豌豆睡莲", subtitleZh: "水路铺设豌豆睡莲，陆水协同交叉火力",
            mode: .adventure, scene: .pool, startingSun: 150, flagCount: 2, wavesPerFlag: 5,
            rewardPlant: .seaNutTorpedo, rewardCoins: 240,
            zombiePool: [.hybridBrowncoat, .coneheadPeaZombie, .duckyBucketDiver, .poleVaultingNutZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_3_2", code: "3-2", titleZh: "深水鱼雷：海豚突袭", subtitleZh: "海坚果水雷正面拦截铁桶海豚骑士",
            mode: .adventure, scene: .pool, startingSun: 175, flagCount: 2, wavesPerFlag: 5,
            rewardPlant: .butterGloomShroom, rewardCoins: 280,
            zombiePool: [.coneheadPeaZombie, .duckyBucketDiver, .armoredDolphinRider, .bucketScreenDoorZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_3_3", code: "3-3", titleZh: "冰道轰鸣：豌豆冰车", subtitleZh: "架设机枪炮塔的造雪冰车与雪橇冰霜队联袂进犯",
            mode: .adventure, scene: .pool, startingSun: 200, flagCount: 3, wavesPerFlag: 5,
            rewardPlant: .spikerockStarfruit, rewardCoins: 320,
            zombiePool: [.duckyBucketDiver, .armoredDolphinRider, .peaZomboni, .frostBobsledSquad, .frostFootballZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_3_4", code: "3-4", titleZh: "五向星网：冰火拉锯", subtitleZh: "地刺杨桃扎爆冰车轮胎，黄油忧郁菇封锁水陆",
            mode: .adventure, scene: .pool, startingSun: 200, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .torchJalapenoBean, rewardCoins: 360,
            zombiePool: [.duckyBucketDiver, .armoredDolphinRider, .peaZomboni, .frostBobsledSquad, .blindBoxZombie, .pogoShieldZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_3_5", code: "3-5", titleZh: "泳池凛冬：冰车巨人", subtitleZh: "推着造雪滚筒的冰车巨人率水陆重装总攻",
            mode: .adventure, scene: .pool, startingSun: 225, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .cryoSpikerock, rewardCoins: 480, rewardDiamonds: 2,
            zombiePool: [.duckyBucketDiver, .armoredDolphinRider, .peaZomboni, .frostBobsledSquad, .zomboniGargantuar, .blindBoxZombie, .flagFrenzyZombie]
        ),

        // 第四章：迷雾深渊 (4-1 ~ 4-5)
        StageDefinition(
            id: "adv_4_1", code: "4-1", titleZh: "浓雾笼罩：暖阳照明", subtitleZh: "右侧四列浓雾遮蔽视野，种下阳光灯笼草洞察敌情",
            mode: .adventure, scene: .fog, startingSun: 150, flagCount: 2, wavesPerFlag: 5,
            rewardPlant: .solarPlantern, rewardCoins: 260,
            zombiePool: [.hybridBrowncoat, .coneheadPeaZombie, .duckyBucketDiver, .blindBoxZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_4_2", code: "4-2", titleZh: "防空警报：气球轰炸", subtitleZh: "气球轰炸兵借浓雾掩护空投炸弹，双发仙人掌升空拦截",
            mode: .adventure, scene: .fog, startingSun: 150, flagCount: 2, wavesPerFlag: 5,
            rewardPlant: .frostBlover, rewardCoins: 300,
            zombiePool: [.coneheadPeaZombie, .duckyBucketDiver, .balloonBomberZombie, .bucketScreenDoorZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_4_3", code: "4-3", titleZh: "地底奇袭：矿工绕后", subtitleZh: "铁盔矿工小鬼挖穿防线偷袭后排，寒冰三叶草吹雾冰封",
            mode: .adventure, scene: .fog, startingSun: 175, flagCount: 3, wavesPerFlag: 5,
            rewardPlant: .mysteryGiftBox, rewardCoins: 350,
            zombiePool: [.duckyBucketDiver, .armoredDolphinRider, .balloonBomberZombie, .armoredDiggerZombie, .pogoShieldZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_4_4", code: "4-4", titleZh: "迷雾盲盒：未知恐惧", subtitleZh: "礼盒机已解锁！用惊喜植物迎战迷雾盲盒军团",
            mode: .adventure, scene: .fog, startingSun: 200, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .tacoPult, rewardCoins: 400,
            zombiePool: [.duckyBucketDiver, .armoredDolphinRider, .balloonBomberZombie, .armoredDiggerZombie, .blindBoxZombie, .flameDiscoZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_4_5", code: "4-5", titleZh: "雾海狂澜：双巨临门", subtitleZh: "武装伽刚特尔与冰车巨人在浓雾深处同时现身",
            mode: .adventure, scene: .fog, startingSun: 225, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .iceCattail, rewardCoins: 550, rewardDiamonds: 2,
            zombiePool: [.duckyBucketDiver, .armoredDolphinRider, .balloonBomberZombie, .armoredDiggerZombie, .armoredGargantuar, .zomboniGargantuar, .blindBoxZombie, .flagFrenzyZombie]
        ),

        // 第五章：倾斜屋顶与僵王决战 (5-1 ~ 5-5)
        StageDefinition(
            id: "adv_5_1", code: "5-1", titleZh: "飞檐走壁：小盆菇阵", subtitleZh: "屋顶需小盆菇承载植物，前排斜坡阻挡直线平射子弹",
            mode: .adventure, scene: .roof, startingSun: 175, flagCount: 2, wavesPerFlag: 5,
            rewardCoins: 320,
            zombiePool: [.hybridBrowncoat, .coneheadPeaZombie, .poleVaultingNutZombie, .pogoShieldZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_5_2", code: "5-2", titleZh: "远程对轰：冰瓜投石车", subtitleZh: "玉米卷投手越过屋脊迎战冰瓜投石车僵尸",
            mode: .adventure, scene: .roof, startingSun: 200, flagCount: 3, wavesPerFlag: 5,
            rewardCoins: 380,
            zombiePool: [.coneheadPeaZombie, .bucketScreenDoorZombie, .cryoCatapultZombie, .balloonBomberZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_5_3", code: "5-3", titleZh: "屋脊铁幕：机枪冰车", subtitleZh: "豌豆冰车与跳跳铁门强攻屋顶高地",
            mode: .adventure, scene: .roof, startingSun: 225, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .cherryRepeater, rewardCoins: 450,
            zombiePool: [.bucketScreenDoorZombie, .cryoCatapultZombie, .peaZomboni, .pogoShieldZombie, .frostFootballZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_5_4", code: "5-4", titleZh: "赤瞳降世：红眼巨人", subtitleZh: "7000血红眼武装伽刚特尔踏上屋顶，决战前夜！",
            mode: .adventure, scene: .roof, startingSun: 250, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .gatlingTorchPea, rewardCoins: 600, rewardDiamonds: 2,
            zombiePool: [.cryoCatapultZombie, .peaZomboni, .armoredGargantuar, .redEyeGargantuar, .blindBoxZombie, .balloonBomberZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "adv_5_5", code: "5-5", titleZh: "终极决战：杂交僵王博士", subtitleZh: "迎战30000血冰火盲盒机甲，粉碎僵王的杂交野心！",
            mode: .adventure, scene: .boss, startingSun: 400, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .burgerShooter, rewardCoins: 1500, rewardDiamonds: 5,
            zombiePool: [.hybridZombossMech, .coneheadPeaZombie, .bucketScreenDoorZombie, .peaZomboni, .blindBoxZombie, .armoredGargantuar, .zomboniGargantuar],
            bossStage: true
        )
    ]

    public static let challengeStages: [StageDefinition] = [
        StageDefinition(
            id: "chal_burger", code: "金卡挑战 1", titleZh: "汉堡王挑战：全能狂潮", subtitleZh: "通关直接解锁人气神卡【汉堡王射手】",
            mode: .challenge, scene: .day, startingSun: 300, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .burgerShooter, rewardCoins: 800, rewardDiamonds: 2,
            zombiePool: [.bucketScreenDoorZombie, .frostFootballZombie, .peaZomboni, .blindBoxZombie, .armoredGargantuar, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "chal_cattail", code: "金卡挑战 2", titleZh: "寒冰香蒲挑战：海陆猎杀", subtitleZh: "通关直接解锁追踪金卡【寒冰香蒲】",
            mode: .challenge, scene: .pool, startingSun: 275, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .iceCattail, rewardCoins: 800, rewardDiamonds: 2,
            zombiePool: [.duckyBucketDiver, .armoredDolphinRider, .balloonBomberZombie, .armoredDiggerZombie, .peaZomboni, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "chal_tallnut", code: "金卡挑战 3", titleZh: "高冰果挑战：叹息冰墙", subtitleZh: "通关直接解锁防御金卡【高冰果】",
            mode: .challenge, scene: .pool, startingSun: 300, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .frostTallNut, rewardCoins: 850, rewardDiamonds: 2,
            zombiePool: [.poleVaultingNutZombie, .pogoShieldZombie, .armoredDolphinRider, .frostFootballZombie, .zomboniGargantuar, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "chal_goldmelon", code: "金卡挑战 4", titleZh: "黄金西瓜挑战：点石成金", subtitleZh: "通关直接解锁暴富金卡【黄金西瓜投手】",
            mode: .challenge, scene: .roof, startingSun: 325, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .goldenMelonPult, rewardCoins: 1000, rewardDiamonds: 2,
            zombiePool: [.bucketScreenDoorZombie, .cryoCatapultZombie, .pogoShieldZombie, .armoredGargantuar, .blindBoxZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "chal_hypnodoom", code: "金卡挑战 5", titleZh: "魅惑毁灭挑战：反戈一击", subtitleZh: "通关直接解锁核武金卡【魅惑毁灭菇】",
            mode: .challenge, scene: .night, startingSun: 300, flagCount: 3, wavesPerFlag: 6, initialGraveCount: 8,
            rewardPlant: .hypnoDoomShroom, rewardCoins: 900, rewardDiamonds: 2,
            zombiePool: [.newspaperGatlingZombie, .flameDiscoZombie, .frostFootballZombie, .blindBoxZombie, .armoredGargantuar, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "chal_doomcob", code: "金卡挑战 6", titleZh: "毁灭加农炮挑战：核平巨人海", subtitleZh: "通关直接解锁终极金卡【毁灭加农炮】",
            mode: .challenge, scene: .pool, startingSun: 450, flagCount: 4, wavesPerFlag: 6,
            rewardPlant: .doomCobCannon, rewardCoins: 1200, rewardDiamonds: 3,
            zombiePool: [.peaZomboni, .frostBobsledSquad, .armoredGargantuar, .zomboniGargantuar, .redEyeGargantuar, .blindBoxZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "chal_caishen", code: "钻卡挑战 7", titleZh: "财神金盏花挑战：天降元宝", subtitleZh: "通关直接解锁至臻钻卡【财神金盏花】",
            mode: .challenge, scene: .fog, startingSun: 350, flagCount: 3, wavesPerFlag: 6,
            rewardPlant: .caishenMarigold, rewardCoins: 1500, rewardDiamonds: 4,
            zombiePool: [.duckyBucketDiver, .balloonBomberZombie, .armoredDiggerZombie, .zomboniGargantuar, .blindBoxZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "chal_vip_holo", code: "钻卡挑战 8", titleZh: "至尊全息挑战：双钻神迹", subtitleZh: "迎战狂暴僵王与红眼海，解锁【至尊VIP坚果】与【全息卡牌投影】",
            mode: .challenge, scene: .boss, startingSun: 500, flagCount: 4, wavesPerFlag: 6,
            rewardPlant: .supremeVipNut, rewardCoins: 2000, rewardDiamonds: 6,
            zombiePool: [.hybridZombossMech, .redEyeGargantuar, .zomboniGargantuar, .peaZomboni, .blindBoxZombie, .frostFootballZombie],
            bossStage: true
        )
    ]

    public static let blindBoxStages: [StageDefinition] = [
        StageDefinition(
            id: "box_day", code: "盲盒 1", titleZh: "阳光草坪盲盒狂欢", subtitleZh: "全场仅凭礼盒机与豪华金礼盒开出随机杂交阵容！",
            mode: .blindBox, scene: .day, startingSun: 300, flagCount: 2, wavesPerFlag: 5,
            fixedLoadout: [.mysteryGiftBox, .goldenMysteryBox, .sunPotatoMine, .sunBean],
            rewardPlant: .goldenMysteryBox, rewardCoins: 400, rewardDiamonds: 1,
            zombiePool: [.hybridBrowncoat, .coneheadPeaZombie, .bucketScreenDoorZombie, .blindBoxZombie, .frostFootballZombie, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "box_night", code: "盲盒 2", titleZh: "午夜墓地惊魂盲盒", subtitleZh: "黑夜满屏墓碑，盲盒植物硬刚盲盒僵尸！",
            mode: .blindBox, scene: .night, startingSun: 350, flagCount: 3, wavesPerFlag: 5, initialGraveCount: 8,
            fixedLoadout: [.mysteryGiftBox, .goldenMysteryBox, .graveMineBuster, .sunPotatoMine],
            rewardCoins: 500, rewardDiamonds: 2,
            zombiePool: [.coneheadPeaZombie, .newspaperGatlingZombie, .flameDiscoZombie, .blindBoxZombie, .armoredGargantuar, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "box_pool", code: "盲盒 3", titleZh: "泳池豪华金盒派对", subtitleZh: "两栖盲盒直种水面，搏出汉堡王与毁灭加农炮！",
            mode: .blindBox, scene: .pool, startingSun: 400, flagCount: 3, wavesPerFlag: 6,
            fixedLoadout: [.mysteryGiftBox, .goldenMysteryBox, .peaLilyPad, .sunPumpkinCactus, .sunBean],
            rewardPlant: .diamondSunflower, rewardCoins: 650, rewardDiamonds: 2,
            zombiePool: [.duckyBucketDiver, .armoredDolphinRider, .peaZomboni, .frostBobsledSquad, .blindBoxZombie, .zomboniGargantuar, .flagFrenzyZombie]
        ),
        StageDefinition(
            id: "box_roof", code: "盲盒 4", titleZh: "至臻盲盒 VS 盲盒僵尸海", subtitleZh: "100%高密度盲盒僵尸大军，欧皇与非酋的巅峰对决！",
            mode: .blindBox, scene: .roof, startingSun: 450, flagCount: 3, wavesPerFlag: 6,
            fixedLoadout: [.mysteryGiftBox, .goldenMysteryBox, .potPuffShroom, .sunPumpkinCactus, .frostBlover],
            rewardPlant: .hologramProjector, rewardCoins: 900, rewardDiamonds: 3,
            zombiePool: [.blindBoxZombie, .cryoCatapultZombie, .peaZomboni, .zomboniGargantuar, .redEyeGargantuar, .flagFrenzyZombie]
        )
    ]

    public static let endlessStage = StageDefinition(
        id: "endless_pool", code: "无尽生存", titleZh: "泳池无尽生存（杂交终极试炼）", subtitleZh: "无限波次动态膨胀，红眼巨人海与冰车军团的极限阵型大考！",
        mode: .endless, scene: .pool, startingSun: 500, flagCount: 999, wavesPerFlag: 5,
        rewardCoins: 500, rewardDiamonds: 1,
        zombiePool: HybridZombieID.allCases.filter { $0 != .hybridZombossMech }
    )

    public static var allStages: [StageDefinition] {
        adventureStages + challengeStages + blindBoxStages + [endlessStage]
    }

    public static func stage(byID id: String) -> StageDefinition? {
        allStages.first { $0.id == id || $0.code.lowercased() == id.lowercased() }
    }
}
