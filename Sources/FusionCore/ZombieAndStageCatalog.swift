import Foundation

public enum ZombieAndStageCatalog {
    // MARK: - 24 Classic & Fusion Zombies
    public static let allZombies: [ZombieSpec] = [
        ZombieSpec(id: "normal_zombie", nameCN: "普通僵尸", nameEN: "Zombie", maxHP: 270, sunCostIZombie: 50, summaryCN: "成群出没的基础花园僵尸。"),
        ZombieSpec(id: "flag_zombie", nameCN: "旗帜僵尸", nameEN: "Flag Zombie", maxHP: 270, speedTilesPerSec: 0.30, sunCostIZombie: 50, summaryCN: "高举脑子旗帜引领尸潮冲锋。"),
        ZombieSpec(id: "conehead_zombie", nameCN: "路障僵尸", nameEN: "Conehead Zombie", maxHP: 270, armorHP: 370, sunCostIZombie: 75, summaryCN: "头顶塑料路障，防御翻倍。"),
        ZombieSpec(id: "pole_vaulter", nameCN: "撑杆跳僵尸", nameEN: "Pole Vaulting Zombie", maxHP: 500, speedTilesPerSec: 0.42, sunCostIZombie: 75, traits: [.poleVault], summaryCN: "高速助跑越过第一株低矮植物（被高坚果系拦截）。"),
        ZombieSpec(id: "buckethead_zombie", nameCN: "铁桶僵尸", nameEN: "Buckethead Zombie", maxHP: 270, armorHP: 1100, sunCostIZombie: 125, dropIronBucketChance: 0.65, summaryCN: "头戴精钢铁桶，击败后高概率掉落【铁桶组件】供植物融合！"),
        ZombieSpec(id: "newspaper_zombie", nameCN: "读报僵尸", nameEN: "Newspaper Zombie", maxHP: 270, armorHP: 250, sunCostIZombie: 100, traits: [.newspaperRage], summaryCN: "报纸被打碎后暴怒狂奔。"),
        ZombieSpec(id: "screen_door_zombie", nameCN: "铁栅门僵尸", nameEN: "Screen Door Zombie", maxHP: 270, armorHP: 1100, sunCostIZombie: 100, dropIronBucketChance: 0.45, traits: [.screenDoorShield], summaryCN: "铁栅门阻挡平射豌豆，害怕大喷菇穿透与磁力菇。"),
        ZombieSpec(id: "football_zombie", nameCN: "橄榄球僵尸", nameEN: "Football Zombie", maxHP: 270, armorHP: 1400, speedTilesPerSec: 0.44, sunCostIZombie: 175, dropFootballHelmetChance: 0.70, summaryCN: "极速冲刺的重甲健将，击败后掉落【橄榄球头盔】供植物融合！"),
        ZombieSpec(id: "dancing_zombie", nameCN: "舞王僵尸", nameEN: "Dancing Zombie", maxHP: 500, speedTilesPerSec: 0.28, sunCostIZombie: 150, summaryCN: "太空步召唤伴舞僵尸群协同推进。"),
        ZombieSpec(id: "snorkel_zombie", nameCN: "潜水僵尸", nameEN: "Snorkel Zombie", maxHP: 350, isAquatic: true, sunCostIZombie: 100, traits: [.snorkelSubmerged], summaryCN: "潜入泳池水下躲避平射子弹，唯有贴脸啃食时浮出或被海藻秒杀。"),
        ZombieSpec(id: "zomboni", nameCN: "冰车僵尸", nameEN: "Zomboni", maxHP: 1350, speedTilesPerSec: 0.22, sunCostIZombie: 175, traits: [.zomboniVehicle], summaryCN: "直接碾压普通植物并留下冰道，惧怕地刺系与黑曜石免碾压防线。"),
        ZombieSpec(id: "dolphin_rider", nameCN: "海豚骑士僵尸", nameEN: "Dolphin Rider", maxHP: 500, speedTilesPerSec: 0.46, isAquatic: true, sunCostIZombie: 125, traits: [.dolphinJump], summaryCN: "骑乘海豚高速跃过水路第一道防线（被高坚果/黑曜石拦截）。"),
        ZombieSpec(id: "balloon_zombie", nameCN: "气球僵尸", nameEN: "Balloon Zombie", maxHP: 300, speedTilesPerSec: 0.34, sunCostIZombie: 150, traits: [.balloonFlying], summaryCN: "悬浮空中无视地面植物，需仙人掌、香蒲、三叶草、杨桃或黑曜石高坚果拦截。"),
        ZombieSpec(id: "pogo_zombie", nameCN: "跳跳僵尸", nameEN: "Pogo Zombie", maxHP: 500, armorHP: 300, speedTilesPerSec: 0.36, sunCostIZombie: 150, traits: [.pogoJump], summaryCN: "连续弹跳越过低矮防线，被高坚果拦截或被磁力吸走弹跳杆。"),
        ZombieSpec(id: "bungee_zombie", nameCN: "蹦极僵尸", nameEN: "Bungee Zombie", maxHP: 450, sunCostIZombie: 125, traits: [.bungeeSteal], summaryCN: "从天而降突袭屋顶阵地，被保护伞系直接弹飞！"),
        ZombieSpec(id: "catapult_zombie", nameCN: "投石车僵尸", nameEN: "Catapult Zombie", maxHP: 850, speedTilesPerSec: 0.20, sunCostIZombie: 175, traits: [.catapultVehicle], summaryCN: "远距离抛射篮球轰击后排植物，惧怕保护伞与地刺王。"),
        ZombieSpec(id: "gargantuar", nameCN: "白眼巨人僵尸", nameEN: "Gargantuar", maxHP: 3000, speedTilesPerSec: 0.19, biteDPS: 1800, sunCostIZombie: 300, traits: [.gargantuarSmash], summaryCN: "3000HP巨型破坏狂，重锤一击秒杀普通植物，半血投掷小鬼僵尸！"),
        ZombieSpec(id: "imp", nameCN: "小鬼僵尸", nameEN: "Imp", maxHP: 200, speedTilesPerSec: 0.42, sunCostIZombie: 50, summaryCN: "被巨人投掷深入后排防线的敏捷小鬼。"),
        // --- 6 Iconic PvZ Fusion Zombies (融合僵尸军团) ---
        ZombieSpec(
            id: "pea_zombie", nameCN: "豌豆射手僵尸", nameEN: "Peashooter Zombie", maxHP: 350, isFusionZombie: true,
            sunCostIZombie: 100, traits: [.peaShooterHead], summaryCN: "【植物僵尸融合】边走边向前排植物发射20伤豌豆子弹！"
        ),
        ZombieSpec(
            id: "cherry_shooter_zombie", nameCN: "樱桃射手僵尸", nameEN: "Cherry-Shooter Zombie", maxHP: 500, isFusionZombie: true,
            sunCostIZombie: 150, traits: [.cherryShooterHead], summaryCN: "【植物僵尸融合】每1.5秒发射60伤爆裂樱桃弹（樱桃坚果可完美免疫并回血）！"
        ),
        ZombieSpec(
            id: "wallnut_bucket_zombie", nameCN: "铁桶坚果僵尸", nameEN: "Bucket-Nut Zombie", maxHP: 600, armorHP: 2200,
            speedTilesPerSec: 0.21, isFusionZombie: true, sunCostIZombie: 175, dropIronBucketChance: 0.85,
            summaryCN: "【重甲融合僵尸】身披铁桶坚果双重重甲（总计2800HP），击败必掉铁桶催化物！"
        ),
        ZombieSpec(
            id: "gatling_newspaper_zombie", nameCN: "樱桃机枪读报僵尸", nameEN: "Gatling Cherry Newspaper", maxHP: 650, armorHP: 500,
            speedTilesPerSec: 0.24, isFusionZombie: true, sunCostIZombie: 225, traits: [.newspaperRage, .gatlingRageHead],
            summaryCN: "【高危融合僵尸】报纸破碎瞬间化身狂暴红温机枪，高速倾泻樱桃爆裂弹幕！"
        ),
        ZombieSpec(
            id: "football_tallnut_zombie", nameCN: "黑橄榄球高坚果僵尸", nameEN: "Giga Football Tall-nut", maxHP: 1200, armorHP: 3200,
            speedTilesPerSec: 0.42, biteDPS: 220, isFusionZombie: true, sunCostIZombie: 275, dropFootballHelmetChance: 0.90,
            summaryCN: "【精英融合僵尸】4400HP极速冲锋重装战神，击败必掉橄榄球头盔催化物！"
        ),
        ZombieSpec(
            id: "obsidian_gargantuar", nameCN: "黑曜石红眼巨人僵尸", nameEN: "Obsidian Giga-Gargantuar", maxHP: 9000, armorHP: 3000,
            speedTilesPerSec: 0.24, biteDPS: 2400, isFusionZombie: true, sunCostIZombie: 450,
            dropIronBucketChance: 0.5, dropFootballHelmetChance: 0.5,
            traits: [.gargantuarSmash, .obsidianArmor],
            summaryCN: "【终局融合首领】12000总血量黑曜石红眼魔神！自带单次受击减免、双倍挥锤攻速与装甲小鬼空投，唯有究极植物军团可敌！"
        )
    ]

    public static let zombiesById: [String: ZombieSpec] = {
        var d: [String: ZombieSpec] = [:]
        for z in allZombies { d[z.id] = z }
        return d
    }()

    // MARK: - 24 Odyssey Modifiers (究极旅行三选一词条库)
    public static let allModifiers: [OdysseyModifier] = [
        // Common Buffs
        OdysseyModifier(id: "BUF_GLOVE_HASTE", nameCN: "空间折跃手套", category: .commonBuff, descriptionCN: "融合手套冷却降至1秒，移动植物时为其回复30%最大生命值。"),
        OdysseyModifier(id: "BUF_SUN_REACTOR", nameCN: "光合聚变引擎", category: .commonBuff, descriptionCN: "所有产阳光植物单次产量翻倍（+100%），天降阳光变为50点。"),
        OdysseyModifier(id: "BUF_SEED_HASTE", nameCN: "极速育种基因", category: .commonBuff, descriptionCN: "全部植物卡片恢复冷却缩短50%，灰烬与催化组件阳光消耗减半。"),
        OdysseyModifier(id: "BUF_CRIT_BARRAGE", nameCN: "狂暴基因暴击", category: .commonBuff, descriptionCN: "全部植物攻击获得30%暴击率，暴击造成2.2倍伤害并附带微击退。"),
        OdysseyModifier(id: "BUF_FUSION_REFUND", nameCN: "等价催化补贴", category: .commonBuff, descriptionCN: "每次在草坪完成二阶或究极叠种融合，立即返还50%阳光并全屏冰缓2秒！"),
        OdysseyModifier(id: "BUF_SYMBIOTIC_REGEN", nameCN: "共生菌丝护甲", category: .commonBuff, descriptionCN: "全场所有坚果、南瓜与究极植物每秒自动恢复3%最大生命值。"),
        // Ultimate Exclusive Synergies (究极植物专属词条)
        OdysseyModifier(id: "ULT_CHERRIZILLA_FEAST", nameCN: "【战神嗜血】深渊暴食", category: .ultimateSynergy, targetPlantId: "ultimate_cherrizilla", descriptionCN: "究极樱桃/大蒜战神吸血回复翻3倍（达165%），可直接一口生吞半血以下巨人僵尸并永久增加最大生命！"),
        OdysseyModifier(id: "ULT_CHERRIZILLA_BLAST", nameCN: "【红莲爆裂】不死狂战", category: .ultimateSynergy, targetPlantId: "ultimate_cherrizilla", descriptionCN: "究极樱桃战神每次撕咬额外引爆全行樱桃震荡波，锁血无敌时间延长至10秒！"),
        OdysseyModifier(id: "ULT_OBSIDIAN_IMMORTAL", nameCN: "【不朽黑曜】九万神壁", category: .ultimateSynergy, targetPlantId: "ultimate_obsidian_tall_nut", descriptionCN: "究极黑曜石高坚果与地雷坚果生命上限×3（飙升至96,000 HP），单次受击上限压低至150点！"),
        OdysseyModifier(id: "ULT_OBSIDIAN_GUARD", nameCN: "【绝对守护】冰火联防", category: .ultimateSynergy, targetPlantId: "ultimate_obsidian_tall_nut", descriptionCN: "究极黑曜石高坚果替同行前后格友方植物吸收100%伤害，反伤翻倍并附带冰火震爆！"),
        OdysseyModifier(id: "ULT_EMERALD_PRISM", nameCN: "【翠玉棱镜】四倍折射", category: .ultimateSynergy, targetPlantId: "ultimate_emerald_leaf", descriptionCN: "究极绿宝石伞与红宝石伞对路过友方弹幕增伤提升至300%，并折射分裂追踪子弹！"),
        OdysseyModifier(id: "ULT_EMERALD_STARFALL", nameCN: "【翡翠星落】天降神罚", category: .ultimateSynergy, targetPlantId: "ultimate_emerald_leaf", descriptionCN: "宝石伞每6秒免费释放一次全屏宝石陨石雨造成800群体伤害并掉落金币钻石！"),
        OdysseyModifier(id: "ULT_COBLIVION_SALVO", nameCN: "【核冬连发】双联湮灭", category: .ultimateSynergy, targetPlantId: "ultimate_coblivion_cannon", descriptionCN: "究极加农炮装填时间减半（3.8秒），每次发射连轰两枚3600伤冰核导弹！"),
        OdysseyModifier(id: "ULT_COBLIVION_FALLOUT", nameCN: "【极寒辐射】碎冰真伤", category: .ultimateSynergy, targetPlantId: "ultimate_coblivion_cannon", descriptionCN: "究极加农炮辐射区延长至12秒，冰封僵尸每次命中额外承受15%当前生命真实伤害！"),
        OdysseyModifier(id: "ULT_CHERRY_BARRAGE", nameCN: "【毁天弹幕】八连核爆", category: .ultimateSynergy, targetPlantId: "ultimate_cherry_gatling", descriptionCN: "究极樱桃机枪攻速提升40%，每次齐射升级为连喷8枚3×3高爆樱桃炸弹！"),
        OdysseyModifier(id: "ULT_CHERRY_CLUSTER", nameCN: "【爆破共振】樱桃回春", category: .ultimateSynergy, targetPlantId: "ultimate_cherry_gatling", descriptionCN: "樱桃核弹命中后二次分裂子母雷，且爆炸中心为附近己方植物回复500生命！"),
        OdysseyModifier(id: "ULT_ICICLE_PIERCE", nameCN: "【零度贯穿】十二倍碎冰", category: .ultimateSynergy, targetPlantId: "ultimate_icicle_gatling", descriptionCN: "究极寒冰/太阳神机枪无限穿透全行，对冰冻及免控巨人造成12倍毁灭暴击！"),
        OdysseyModifier(id: "ULT_SOLAR_FLARE", nameCN: "【曜日神罚】圣光贯穿", category: .ultimateSynergy, targetPlantId: "ultimate_solar_gatling", descriptionCN: "究极太阳神机枪每第6轮齐射召唤一道2400伤太阳耀斑横扫全行并迸发100阳光！"),
        OdysseyModifier(id: "ULT_SPIKESIDIAN_BLEED", nameCN: "【玄钢断魂】巨人绞杀", category: .ultimateSynergy, targetPlantId: "ultimate_spikesidian", descriptionCN: "玄钢地刺王每次切割附加目标4%最大生命值流血破甲，对巨人族伤害翻3倍！"),
        OdysseyModifier(id: "ULT_SPIKESIDIAN_WAVE", nameCN: "【黑曜共振】玄钢剑气", category: .ultimateSynergy, targetPlantId: "ultimate_spikesidian", descriptionCN: "玄钢地刺王每秒向本行与上下相邻三行发射穿透玄钢剑气，并与黑曜石高坚果共享回血！"),
        OdysseyModifier(id: "ULT_DOOM_NUKE4", nameCN: "【核威慑】免装填连核", category: .ultimateSynergy, targetPlantId: "ultimate_doom_gatling", descriptionCN: "究极毁灭机枪取消装填硬直，每第3次射击必出5×5毁灭核弹！"),
        OdysseyModifier(id: "ULT_MAGNETAR_METEOR", nameCN: "【群星坠落】磁暴天星", category: .ultimateSynergy, targetPlantId: "ultimate_magnetar", descriptionCN: "究极杨桃大帝陨石召唤缩短至4.5秒，星弹无限穿透并剥离黑曜石巨人护甲！"),
        // High-Risk High-Reward Curses
        OdysseyModifier(id: "CUR_TITAN_BOUNTY", nameCN: "【契约】黑曜狂潮悬赏", category: .highRiskCurse, descriptionCN: "负面：每波额外刷新黑曜石巨人；回报：立即获得2500阳光，全军植物最终伤害永久+65%！"),
        OdysseyModifier(id: "CUR_BLITZ_OVERDRIVE", nameCN: "【契约】超频闪电战", category: .highRiskCurse, descriptionCN: "负面：僵尸移速+25%；回报：全植物攻击速度永久+50%，阳光产出翻倍！")
    ]

    public static let modifiersById: [String: OdysseyModifier] = {
        var d: [String: OdysseyModifier] = [:]
        for m in allModifiers { d[m.id] = m }
        return d
    }()

    // MARK: - Full Stage Roster Across 4 Modes
    public static let allStages: [StageSpec] = adventureStages + odysseyStages + puzzleStages + survivalStages

    public static let stagesById: [String: StageSpec] = {
        var d: [String: StageSpec] = [:]
        for s in allStages { d[s.id] = s }
        return d
    }()

    // 1. 融合冒险模式 (25 Stages: Day 1-1..1-5, Night 2-1..2-5, Pool 3-1..3-5, Fog 4-1..4-5, Roof 5-1..5-5)
    public static let adventureStages: [StageSpec] = [
        // Chapter 1: Day
        StageSpec(id: "adv_1_1", code: "1-1", nameCN: "初识叠种·豌豆向日葵", mode: .adventure, scene: .dayGrass5x9, initialSun: 250, totalWaves: 8, flagsCount: 1, unlockedRewardPlantId: "cherry_bomb", featuredFusionIds: ["pea_sunflower", "twin_sunflower", "repeater"], presetDeck: ["peashooter", "sunflower", "wall_nut", "potato_mine", "cherry_bomb", "iron_bucket"], zombiePool: ["normal_zombie", "flag_zombie", "pea_zombie"], briefingCN: "将向日葵种在豌豆射手同格，触发绿色融合光环合成【豌豆向日葵】！"),
        StageSpec(id: "adv_1_2", code: "1-2", nameCN: "绯红爆裂·樱桃射手", mode: .adventure, scene: .dayGrass5x9, initialSun: 250, totalWaves: 10, flagsCount: 1, unlockedRewardPlantId: "wall_nut", featuredFusionIds: ["cherry_shooter", "sun_bomb"], presetDeck: ["peashooter", "sunflower", "cherry_bomb", "wall_nut", "potato_mine", "iron_bucket"], zombiePool: ["normal_zombie", "conehead_zombie", "pea_zombie", "cherry_shooter_zombie"], briefingCN: "将樱桃炸弹叠种到豌豆射手上进化【樱桃射手】，或叠向日葵引爆【阳光炸弹】！"),
        StageSpec(id: "adv_1_3", code: "1-3", nameCN: "坚壁反击·樱桃与向日葵坚果", mode: .adventure, scene: .dayGrass5x9, initialSun: 250, totalWaves: 12, flagsCount: 2, unlockedRewardPlantId: "potato_mine", featuredFusionIds: ["sun_nut", "cherry_nut", "bucket_nut"], presetDeck: ["peashooter", "sunflower", "cherry_bomb", "wall_nut", "potato_mine", "iron_bucket"], zombiePool: ["conehead_zombie", "pole_vaulter", "buckethead_zombie", "cherry_shooter_zombie"], briefingCN: "【樱桃坚果】完全免疫敌方樱桃射手僵尸的爆炸子弹并反回血！击败铁桶僵尸拾取铁桶合成【铁桶坚果】！"),
        StageSpec(id: "adv_1_4", code: "1-4", nameCN: "连环雷甲·土豆与大嘴坚果", mode: .adventure, scene: .dayGrass5x9, initialSun: 300, totalWaves: 14, flagsCount: 2, unlockedRewardPlantId: "chomper", featuredFusionIds: ["potato_nut", "chomp_nut", "cherry_chomper"], presetDeck: ["peashooter", "sunflower", "cherry_bomb", "wall_nut", "potato_mine", "chomper", "iron_bucket"], zombiePool: ["conehead_zombie", "buckethead_zombie", "newspaper_zombie", "wallnut_bucket_zombie"], briefingCN: "大嘴花+坚果墙合成【大嘴坚果】，大嘴花+樱桃炸弹合成【樱桃大嘴花】！"),
        StageSpec(id: "adv_1_5", code: "1-5", nameCN: "火力全开·樱桃机枪决战", mode: .adventure, scene: .dayGrass5x9, initialSun: 350, totalWaves: 16, flagsCount: 2, unlockedRewardPlantId: "puff_shroom", featuredFusionIds: ["gatling_pea", "super_cherry_shooter", "cherry_gatling"], presetDeck: ["peashooter", "sunflower", "cherry_bomb", "wall_nut", "potato_mine", "chomper", "snow_pea", "iron_bucket", "football_helmet"], zombiePool: ["buckethead_zombie", "pole_vaulter", "cherry_shooter_zombie", "wallnut_bucket_zombie", "gatling_newspaper_zombie"], briefingCN: "连续叠种豌豆升阶【机枪射手】，再叠樱桃炸弹化身四连发【樱桃机枪射手】迎战樱桃机枪读报僵尸！"),
        // Chapter 2: Night
        StageSpec(id: "adv_2_1", code: "2-1", nameCN: "夜幕菌群·零耗起家", mode: .adventure, scene: .nightGrave5x9, initialSun: 150, totalWaves: 10, flagsCount: 1, graveCount: 4, unlockedRewardPlantId: "fume_shroom", featuredFusionIds: ["sun_mine", "icicle_puff"], presetDeck: ["puff_shroom", "sun_shroom", "sunflower", "peashooter", "wall_nut", "potato_mine", "ice_shroom"], zombiePool: ["normal_zombie", "conehead_zombie", "newspaper_zombie", "pea_zombie"], briefingCN: "黑夜无天降阳光，利用0阳光小喷菇与阳光菇迅速铺场，土豆雷+向日葵合成【阳光土豆雷】！"),
        StageSpec(id: "adv_2_2", code: "2-2", nameCN: "铁门破壁·寒冰与铁桶大喷菇", mode: .adventure, scene: .nightGrave5x9, initialSun: 175, totalWaves: 12, flagsCount: 2, graveCount: 5, unlockedRewardPlantId: "hypno_shroom", featuredFusionIds: ["ice_fume_shroom", "bucket_fume"], presetDeck: ["puff_shroom", "sun_shroom", "fume_shroom", "ice_shroom", "wall_nut", "cherry_bomb", "iron_bucket"], zombiePool: ["conehead_zombie", "screen_door_zombie", "buckethead_zombie", "cherry_shooter_zombie"], briefingCN: "大喷菇+寒冰菇合成【寒冰大喷菇】，穿透铁栅门群体冻结尸潮！"),
        StageSpec(id: "adv_2_3", code: "2-3", nameCN: "迷幻倒戈·魅惑坚果与帝王菇", mode: .adventure, scene: .nightGrave5x9, initialSun: 200, totalWaves: 14, flagsCount: 2, graveCount: 6, unlockedRewardPlantId: "ice_shroom", featuredFusionIds: ["hypno_nut", "hypno_fume_shroom", "empress_hypno"], presetDeck: ["puff_shroom", "sun_shroom", "fume_shroom", "hypno_shroom", "wall_nut", "ice_shroom", "football_helmet"], zombiePool: ["screen_door_zombie", "football_zombie", "dancing_zombie", "wallnut_bucket_zombie"], briefingCN: "坚果墙+魅惑菇合成【魅惑坚果】，双叠魅惑菇升阶【魅惑帝王菇】策反橄榄球僵尸！"),
        StageSpec(id: "adv_2_4", code: "2-4", nameCN: "极速黑甲·橄榄球高坚果", mode: .adventure, scene: .nightGrave5x9, initialSun: 225, totalWaves: 16, flagsCount: 2, graveCount: 6, unlockedRewardPlantId: "doom_shroom", featuredFusionIds: ["football_tall_nut", "gatling_puff"], presetDeck: ["puff_shroom", "sun_shroom", "peashooter", "fume_shroom", "tall_nut", "ice_shroom", "hypno_shroom", "football_helmet"], zombiePool: ["football_zombie", "dancing_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie"], briefingCN: "高坚果+橄榄球头盔锻造16000HP【橄榄球高坚果】正面硬撼黑橄榄球高坚果僵尸！"),
        StageSpec(id: "adv_2_5", code: "2-5", nameCN: "永夜核威慑·毁灭大喷与钢铁毁灭", mode: .adventure, scene: .nightGrave5x9, initialSun: 275, totalWaves: 18, flagsCount: 3, graveCount: 8, unlockedRewardPlantId: "lily_pad", featuredFusionIds: ["doom_fume_shroom", "iron_doom_shroom"], presetDeck: ["puff_shroom", "sun_shroom", "fume_shroom", "doom_shroom", "ice_shroom", "wall_nut", "hypno_shroom", "iron_bucket"], zombiePool: ["screen_door_zombie", "football_zombie", "dancing_zombie", "wallnut_bucket_zombie", "football_tallnut_zombie"], briefingCN: "大喷菇+毁灭菇合成无弹坑【毁灭大喷菇】，铁桶+毁灭菇锻造【钢铁毁灭菇】荡平墓碑尸潮！"),
        // Chapter 3: Pool
        StageSpec(id: "adv_3_1", code: "3-1", nameCN: "碧波莲台·水上融合阵地", mode: .adventure, scene: .poolYard6x9, initialSun: 250, totalWaves: 12, flagsCount: 2, unlockedRewardPlantId: "tangle_kelp", featuredFusionIds: ["pea_sunflower", "cattail"], presetDeck: ["lily_pad", "sunflower", "peashooter", "cherry_bomb", "wall_nut", "tangle_kelp", "cattail"], zombiePool: ["normal_zombie", "conehead_zombie", "snorkel_zombie", "pea_zombie"], briefingCN: "中间两行泳池水路先种睡莲荷叶，可在荷叶上自由叠种任意陆地融合植物或进化【香蒲】！"),
        StageSpec(id: "adv_3_2", code: "3-2", nameCN: "深海猎手·海藻香蒲", mode: .adventure, scene: .poolYard6x9, initialSun: 275, totalWaves: 14, flagsCount: 2, unlockedRewardPlantId: "threepeater", featuredFusionIds: ["kelp_cattail", "ice_cattail"], presetDeck: ["lily_pad", "sunflower", "peashooter", "tangle_kelp", "cattail", "ice_shroom", "wall_nut"], zombiePool: ["conehead_zombie", "snorkel_zombie", "dolphin_rider", "buckethead_zombie"], briefingCN: "将缠绕海藻叠种到香蒲上进化王牌水生霸主【海藻香蒲】，全屏追踪藤刺瞬杀潜水与海豚骑士！"),
        StageSpec(id: "adv_3_3", code: "3-3", nameCN: "苍蓝神火·烈焰与窝瓜火炬", mode: .adventure, scene: .poolYard6x9, initialSun: 300, totalWaves: 16, flagsCount: 2, unlockedRewardPlantId: "torchwood", featuredFusionIds: ["blazing_torchwood", "squash_torchwood", "cherry_torchwood"], presetDeck: ["lily_pad", "sunflower", "peashooter", "threepeater", "torchwood", "jalapeno", "squash", "cherry_bomb"], zombiePool: ["buckethead_zombie", "snorkel_zombie", "dolphin_rider", "zomboni", "cherry_shooter_zombie"], briefingCN: "火炬树桩+火爆辣椒升阶【烈焰火炬】（3倍蓝火），再叠窝瓜解锁过火召唤窝瓜雨的【窝瓜火炬】！"),
        StageSpec(id: "adv_3_4", code: "3-4", nameCN: "冰车粉碎者·元素地刺王", mode: .adventure, scene: .poolYard6x9, initialSun: 325, totalWaves: 18, flagsCount: 3, unlockedRewardPlantId: "spikeweed", featuredFusionIds: ["spikerock", "ice_spikerock", "flame_spikerock", "steel_spikerock"], presetDeck: ["lily_pad", "sunflower", "peashooter", "spikeweed", "ice_shroom", "jalapeno", "cattail", "tangle_kelp", "iron_bucket"], zombiePool: ["zomboni", "dolphin_rider", "buckethead_zombie", "wallnut_bucket_zombie", "gatling_newspaper_zombie"], briefingCN: "双叠地刺进化【地刺王】，再叠寒冰菇、火爆辣椒或铁桶打造元素地刺防线扎爆双路冰车！"),
        StageSpec(id: "adv_3_5", code: "3-5", nameCN: "冰火双壁·高坚果终极试炼", mode: .adventure, scene: .poolYard6x9, initialSun: 350, totalWaves: 20, flagsCount: 3, unlockedRewardPlantId: "plantern", featuredFusionIds: ["glacier_tall_nut", "flame_tall_nut", "fire_cattail"], presetDeck: ["lily_pad", "sunflower", "peashooter", "tall_nut", "ice_shroom", "jalapeno", "cattail", "tangle_kelp", "cherry_bomb"], zombiePool: ["zomboni", "dolphin_rider", "football_zombie", "football_tallnut_zombie", "gargantuar"], briefingCN: "高坚果分别融合寒冰菇与火爆辣椒铸造12000HP【寒冰高坚果】与【烈焰高坚果】，阻断海豚与巨人进军！"),
        // Chapter 4: Fog
        StageSpec(id: "adv_4_1", code: "4-1", nameCN: "迷雾破晓·路灯与激光南瓜", mode: .adventure, scene: .fogPool6x9, initialSun: 200, totalWaves: 12, flagsCount: 2, fogStartCol: 4, unlockedRewardPlantId: "blover", featuredFusionIds: ["laser_pumpkin", "steel_pumpkin"], presetDeck: ["lily_pad", "sun_shroom", "puff_shroom", "fume_shroom", "plantern", "pumpkin", "iron_bucket"], zombiePool: ["normal_zombie", "conehead_zombie", "snorkel_zombie", "balloon_zombie"], briefingCN: "右侧泳池笼罩浓雾！给植物套上南瓜头再叠路灯花进化【激光南瓜】，照亮迷雾并全自动激光索敌！"),
        StageSpec(id: "adv_4_2", code: "4-2", nameCN: "防空风暴·黄金伞与飞刺", mode: .adventure, scene: .fogPool6x9, initialSun: 225, totalWaves: 14, flagsCount: 2, fogStartCol: 4, unlockedRewardPlantId: "starfruit", featuredFusionIds: ["gold_leaf", "kelp_cattail"], presetDeck: ["lily_pad", "sun_shroom", "cactus", "blover", "umbrella_leaf", "marigold", "cattail", "tangle_kelp"], zombiePool: ["balloon_zombie", "snorkel_zombie", "pogo_zombie", "cherry_shooter_zombie"], briefingCN: "三叶草吹散全屏浓雾并秒杀气球僵尸；保护伞+金盏花融合【黄金保护伞】增幅友方弹幕！"),
        StageSpec(id: "adv_4_3", code: "4-3", nameCN: "星辉引力·磁力与路灯杨桃", mode: .adventure, scene: .fogPool6x9, initialSun: 250, totalWaves: 16, flagsCount: 2, fogStartCol: 3, unlockedRewardPlantId: "magnet_shroom", featuredFusionIds: ["magnet_starfruit", "lumos_starfruit"], presetDeck: ["lily_pad", "sun_shroom", "starfruit", "magnet_shroom", "plantern", "pumpkin", "tall_nut", "blover"], zombiePool: ["balloon_zombie", "pogo_zombie", "buckethead_zombie", "wallnut_bucket_zombie", "football_zombie"], briefingCN: "杨桃+磁力菇进化【磁力杨桃】吸铁追踪，杨桃+路灯花进化【路灯杨桃】驱散迷雾！"),
        StageSpec(id: "adv_4_4", code: "4-4", nameCN: "重甲迷影·橄榄球机枪防线", mode: .adventure, scene: .fogPool6x9, initialSun: 275, totalWaves: 18, flagsCount: 3, fogStartCol: 3, unlockedRewardPlantId: "cabbage_pult", featuredFusionIds: ["football_gatling", "snow_gatling"], presetDeck: ["lily_pad", "sun_shroom", "peashooter", "snow_pea", "plantern", "pumpkin", "tall_nut", "football_helmet", "blover"], zombiePool: ["balloon_zombie", "pogo_zombie", "dolphin_rider", "gatling_newspaper_zombie", "football_tallnut_zombie"], briefingCN: "机枪射手+橄榄球头盔锻造高血量速射【橄榄球机枪】，撕碎迷雾中的跳跳与黑橄榄球军团！"),
        StageSpec(id: "adv_4_5", code: "4-5", nameCN: "雾海决战·暗夜巨人突袭", mode: .adventure, scene: .fogPool6x9, initialSun: 325, totalWaves: 20, flagsCount: 3, fogStartCol: 3, unlockedRewardPlantId: "flower_pot", featuredFusionIds: ["chompzilla", "doom_fume_shroom"], presetDeck: ["lily_pad", "sun_shroom", "fume_shroom", "doom_shroom", "chomper", "wall_nut", "plantern", "pumpkin", "cattail", "tangle_kelp"], zombiePool: ["balloon_zombie", "dolphin_rider", "football_tallnut_zombie", "gargantuar"], briefingCN: "构筑水陆立体穿透与吞噬防线，击溃浓雾深处涌出的白眼巨人与海豚突击队！"),
        // Chapter 5: Roof
        StageSpec(id: "adv_5_1", code: "5-1", nameCN: "屋脊骄阳·太阳神卷心菜", mode: .adventure, scene: .roofSlope5x9, initialSun: 300, totalWaves: 14, flagsCount: 2, unlockedRewardPlantId: "kernel_pult", featuredFusionIds: ["solar_cabbage", "gold_cabbage", "helios_cabbage"], presetDeck: ["flower_pot", "sunflower", "cabbage_pult", "marigold", "wall_nut", "cherry_bomb"], preplacedPlants: [PreplacedPlantEntry(row: 0, col: 0, mainPlantId: "sunflower", carrierId: "flower_pot"), PreplacedPlantEntry(row: 1, col: 0, mainPlantId: "sunflower", carrierId: "flower_pot"), PreplacedPlantEntry(row: 2, col: 0, mainPlantId: "cabbage_pult", carrierId: "flower_pot"), PreplacedPlantEntry(row: 3, col: 0, mainPlantId: "sunflower", carrierId: "flower_pot"), PreplacedPlantEntry(row: 4, col: 0, mainPlantId: "sunflower", carrierId: "flower_pot")], zombiePool: ["normal_zombie", "conehead_zombie", "pole_vaulter", "bungee_zombie"], briefingCN: "屋顶需先放花盆！阳光卷心菜+黄金卷心菜（使用融合手套叠种）合成召唤小太阳的【太阳神卷心菜】！"),
        StageSpec(id: "adv_5_2", code: "5-2", nameCN: "单格重炮·玉米加农炮", mode: .adventure, scene: .roofSlope5x9, initialSun: 325, totalWaves: 16, flagsCount: 2, unlockedRewardPlantId: "umbrella_leaf", featuredFusionIds: ["cob_cannon", "cryo_cob_cannon"], presetDeck: ["flower_pot", "sunflower", "kernel_pult", "cabbage_pult", "ice_shroom", "umbrella_leaf", "tall_nut"], preplacedPlants: (0..<5).map { PreplacedPlantEntry(row: $0, col: 0, mainPlantId: "sunflower", carrierId: "flower_pot") }, zombiePool: ["conehead_zombie", "buckethead_zombie", "bungee_zombie", "catapult_zombie"], briefingCN: "两株玉米投手同格叠种直升单格【玉米加农炮】，再叠寒冰菇进化【寒冰加农炮】！"),
        StageSpec(id: "adv_5_3", code: "5-3", nameCN: "天穹防空·冰火双瓜齐飞", mode: .adventure, scene: .roofSlope5x9, initialSun: 350, totalWaves: 18, flagsCount: 3, unlockedRewardPlantId: "melon_pult", featuredFusionIds: ["winter_melon", "fire_melon", "gold_leaf"], presetDeck: ["flower_pot", "sunflower", "melon_pult", "ice_shroom", "jalapeno", "umbrella_leaf", "marigold", "tall_nut"], preplacedPlants: (0..<5).map { PreplacedPlantEntry(row: $0, col: 0, mainPlantId: "twin_sunflower", carrierId: "flower_pot") }, zombiePool: ["bungee_zombie", "catapult_zombie", "pogo_zombie", "wallnut_bucket_zombie", "gatling_newspaper_zombie"], briefingCN: "黄金保护伞弹飞蹦极与投石篮球，西瓜投手分别融合寒冰菇与火爆辣椒组成冰火重投阵线！"),
        StageSpec(id: "adv_5_4", code: "5-4", nameCN: "毁灭炮火·巨人攻城战", mode: .adventure, scene: .roofSlope5x9, initialSun: 400, totalWaves: 20, flagsCount: 3, unlockedRewardPlantId: "garlic", featuredFusionIds: ["doom_cob_cannon", "football_tall_nut"], presetDeck: ["flower_pot", "sunflower", "kernel_pult", "doom_shroom", "ice_shroom", "melon_pult", "umbrella_leaf", "tall_nut", "football_helmet"], preplacedPlants: (0..<5).map { PreplacedPlantEntry(row: $0, col: 0, mainPlantId: "twin_sunflower", carrierId: "flower_pot") }, zombiePool: ["bungee_zombie", "catapult_zombie", "football_tallnut_zombie", "gargantuar"], briefingCN: "玉米加农炮+毁灭菇合成无弹坑【毁灭加农炮】，轰碎多路推进的白眼巨人军团！"),
        StageSpec(id: "adv_5_5", code: "5-5", nameCN: "屋顶终章·黑曜石巨人初临", mode: .adventure, scene: .roofSlope5x9, initialSun: 600, totalWaves: 22, flagsCount: 3, unlockedRewardPlantId: "cattail", featuredFusionIds: ["ultimate_obsidian_tall_nut", "ultimate_coblivion_cannon"], presetDeck: ["flower_pot", "sunflower", "kernel_pult", "ice_shroom", "doom_shroom", "jalapeno", "tall_nut", "umbrella_leaf", "marigold", "blover"], preplacedPlants: (0..<5).map { PreplacedPlantEntry(row: $0, col: 0, mainPlantId: "twin_sunflower", carrierId: "flower_pot") }, zombiePool: ["bungee_zombie", "catapult_zombie", "gatling_newspaper_zombie", "gargantuar", "obsidian_gargantuar"], briefingCN: "冒险关底特别开放究极权限！使用手套将寒冰高坚果叠到烈焰高坚果上锻造【究极黑曜石高坚果】，寒冰加农炮叠毁灭加农炮铸造【究极加农炮】决战黑曜石巨人！")
    ]

    // 2. 究极旅行模式 (12 Stages with Odyssey Modifiers & All 16 Ultimates Enabled!)
    public static let odysseyStages: [StageSpec] = [
        StageSpec(id: "ody_01", code: "旅行-1", nameCN: "启程·究极樱桃战神觉醒", mode: .odyssey, scene: .dayGrass5x9, initialSun: 800, totalWaves: 12, flagsCount: 2, featuredFusionIds: ["ultimate_cherrizilla", "ultimate_garzilla"], presetDeck: ["sunflower", "peashooter", "chomper", "wall_nut", "cherry_bomb", "garlic", "torchwood", "jalapeno", "pumpkin"], zombiePool: ["conehead_zombie", "buckethead_zombie", "cherry_shooter_zombie", "wallnut_bucket_zombie", "gargantuar"], briefingCN: "开局自选究极强化词条！合成大嘴巨兽+樱桃大嘴花召唤【究极樱桃战神】，体验吸血锁血生吞巨人！"),
        StageSpec(id: "ody_02", code: "旅行-2", nameCN: "叹息之墙·黑曜石与地雷坚果", mode: .odyssey, scene: .dayGrass5x9, initialSun: 900, totalWaves: 14, flagsCount: 2, featuredFusionIds: ["ultimate_obsidian_tall_nut", "ultimate_obsidian_mine_nut"], presetDeck: ["sunflower", "peashooter", "tall_nut", "ice_shroom", "jalapeno", "potato_mine", "cherry_bomb", "chomper", "wall_nut"], zombiePool: ["zomboni", "football_tallnut_zombie", "gatling_newspaper_zombie", "gargantuar"], briefingCN: "寒冰高坚果+烈焰高坚果合体32000HP【究极黑曜石高坚果】，选【不朽黑曜】直升96000HP！"),
        StageSpec(id: "ody_03", code: "旅行-3", nameCN: "绯红风暴·究极樱桃机枪", mode: .odyssey, scene: .dayGrass5x9, initialSun: 1100, totalWaves: 16, flagsCount: 2, featuredFusionIds: ["ultimate_cherry_gatling", "ultimate_spikesidian"], presetDeck: ["sunflower", "peashooter", "cherry_bomb", "spikeweed", "ice_shroom", "jalapeno", "tall_nut", "torchwood", "squash"], zombiePool: ["zomboni", "wallnut_bucket_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"], briefingCN: "超级樱桃射手+樱桃机枪射手合体【究极樱桃机枪】，配合【玄钢地刺王】轰平巨人海！"),
        StageSpec(id: "ody_04", code: "旅行-4", nameCN: "永夜寒锋·究极寒冰与太阳神机枪", mode: .odyssey, scene: .nightGrave5x9, initialSun: 950, totalWaves: 14, flagsCount: 2, graveCount: 5, featuredFusionIds: ["ultimate_icicle_gatling", "ultimate_solar_gatling"], presetDeck: ["sun_shroom", "sunflower", "puff_shroom", "peashooter", "ice_shroom", "tall_nut", "jalapeno", "hypno_shroom", "doom_shroom"], zombiePool: ["screen_door_zombie", "football_zombie", "gatling_newspaper_zombie", "gargantuar"], briefingCN: "机枪小喷菇+寒冰菇升阶【究极寒冰机枪】，再叠向日葵化为【究极太阳神机枪】，12倍碎冰贯穿全行！"),
        StageSpec(id: "ody_05", code: "旅行-5", nameCN: "深渊同化·湮灭大喷与毁灭机枪", mode: .odyssey, scene: .nightGrave5x9, initialSun: 1050, totalWaves: 16, flagsCount: 2, graveCount: 6, featuredFusionIds: ["ultimate_oblivion_shroom", "ultimate_doom_gatling"], presetDeck: ["sun_shroom", "peashooter", "fume_shroom", "ice_shroom", "doom_shroom", "tall_nut", "jalapeno", "pumpkin", "iron_bucket"], zombiePool: ["football_tallnut_zombie", "dancing_zombie", "gargantuar", "obsidian_gargantuar"], briefingCN: "寒冰大喷菇+毁灭大喷菇觉醒【究极湮灭大喷菇】，机枪射手+毁灭菇解锁【究极毁灭机枪】！"),
        StageSpec(id: "ody_06", code: "旅行-6", nameCN: "暗夜机甲·激光机甲南瓜要塞", mode: .odyssey, scene: .nightGrave5x9, initialSun: 1200, totalWaves: 18, flagsCount: 3, graveCount: 7, featuredFusionIds: ["ultimate_mecha_pumpkin", "ultimate_obsidian_tall_nut"], presetDeck: ["sun_shroom", "peashooter", "cherry_bomb", "pumpkin", "plantern", "iron_bucket", "tall_nut", "ice_shroom", "jalapeno"], zombiePool: ["football_tallnut_zombie", "gatling_newspaper_zombie", "gargantuar", "obsidian_gargantuar"], briefingCN: "激光南瓜+铁桶组件升阶18000HP【究极激光机甲南瓜】，套在黑曜石高坚果外层打造双层神盾！"),
        StageSpec(id: "ody_07", code: "旅行-7", nameCN: "翠玉红莲·宝石神伞折射矩阵", mode: .odyssey, scene: .poolYard6x9, initialSun: 1100, totalWaves: 16, flagsCount: 2, featuredFusionIds: ["ultimate_emerald_leaf", "ultimate_ruby_leaf"], presetDeck: ["lily_pad", "sunflower", "peashooter", "cherry_bomb", "umbrella_leaf", "marigold", "blover", "cattail", "tangle_kelp"], zombiePool: ["dolphin_rider", "zomboni", "balloon_zombie", "gargantuar", "obsidian_gargantuar"], briefingCN: "黄金保护伞+三叶草升华【究极绿宝石伞】（叠樱桃切换红宝石伞），赋予全军弹幕多倍棱镜增伤与全屏星落！"),
        StageSpec(id: "ody_08", code: "旅行-8", nameCN: "核冬洗礼·究极加农炮齐射", mode: .odyssey, scene: .poolYard6x9, initialSun: 1250, totalWaves: 18, flagsCount: 3, featuredFusionIds: ["ultimate_coblivion_cannon", "kelp_cattail"], presetDeck: ["lily_pad", "sunflower", "kernel_pult", "ice_shroom", "doom_shroom", "tall_nut", "jalapeno", "cattail", "tangle_kelp"], zombiePool: ["dolphin_rider", "zomboni", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"], briefingCN: "寒冰加农炮+毁灭加农炮铸造【究极加农炮】，核冬双联导弹冻结并蒸发成群黑曜石巨人！"),
        StageSpec(id: "ody_09", code: "旅行-9", nameCN: "群星神罚·究极杨桃大帝", mode: .odyssey, scene: .fogPool6x9, initialSun: 1250, totalWaves: 18, flagsCount: 3, fogStartCol: 3, featuredFusionIds: ["ultimate_magnetar", "ultimate_mecha_pumpkin"], presetDeck: ["lily_pad", "sun_shroom", "starfruit", "magnet_shroom", "plantern", "pumpkin", "iron_bucket", "tall_nut", "blover"], zombiePool: ["balloon_zombie", "pogo_zombie", "dolphin_rider", "gargantuar", "obsidian_gargantuar"], briefingCN: "磁力杨桃+路灯杨桃登基【究极杨桃大帝】，全图驱雾吸铁并召唤1800伤天外磁星陨石雨！"),
        StageSpec(id: "ody_10", code: "旅行-10", nameCN: "日月同辉·究极月神卷心菜", mode: .odyssey, scene: .roofSlope5x9, initialSun: 1350, totalWaves: 18, flagsCount: 3, featuredFusionIds: ["ultimate_selene_cabbage", "ultimate_emerald_leaf"], presetDeck: ["flower_pot", "sunflower", "cabbage_pult", "marigold", "plantern", "umbrella_leaf", "blover", "tall_nut", "ice_shroom", "jalapeno"], preplacedPlants: (0..<5).map { PreplacedPlantEntry(row: $0, col: 0, mainPlantId: "twin_sunflower", carrierId: "flower_pot") }, zombiePool: ["bungee_zombie", "catapult_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"], briefingCN: "太阳神卷心菜+路灯花觉醒【究极月神卷心菜】，召唤明月为全草坪植物持续群体回血！"),
        StageSpec(id: "ody_11", code: "旅行-11", nameCN: "诸神黄昏前夜·双线巨人潮", mode: .odyssey, scene: .poolYard6x9, initialSun: 1600, totalWaves: 22, flagsCount: 3, featuredFusionIds: ["ultimate_cherrizilla", "ultimate_obsidian_tall_nut", "ultimate_cherry_gatling", "ultimate_spikesidian"], presetDeck: ["lily_pad", "sunflower", "peashooter", "cherry_bomb", "chomper", "wall_nut", "tall_nut", "ice_shroom", "jalapeno", "spikeweed"], zombiePool: ["zomboni", "dolphin_rider", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"], briefingCN: "集结樱桃战神、黑曜石高坚果、玄钢地刺王与究极樱桃机枪四大神明迎战狂暴巨人潮！"),
        StageSpec(id: "ody_12", code: "旅行-12", nameCN: "终局试炼·黑曜石魔神大决战", mode: .odyssey, scene: .poolYard6x9, initialSun: 2200, totalWaves: 26, flagsCount: 4, featuredFusionIds: ["ultimate_coblivion_cannon", "ultimate_cherry_gatling", "ultimate_obsidian_tall_nut", "ultimate_cherrizilla", "ultimate_solar_gatling"], presetDeck: ["lily_pad", "sunflower", "peashooter", "cherry_bomb", "kernel_pult", "ice_shroom", "doom_shroom", "tall_nut", "jalapeno", "chomper", "wall_nut", "puff_shroom"], zombiePool: ["zomboni", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"], briefingCN: "旅行模式最高巅峰！满词条究极植物全明星阵容正面对决黑曜石红眼巨人海！")
    ]

    // 3. 我是僵尸 / 解谜融合挑战 (8 Curated Stages: 4 Fusion Puzzles + 4 I, Zombie Fusion!)
    public static let puzzleStages: [StageSpec] = [
        StageSpec(
            id: "puz_01", code: "解谜-1", nameCN: "残局融合·一锤定音战神破阵", mode: .puzzle, puzzleSubmode: .fusionRiddle,
            scene: .dayGrass5x9, initialSun: 500, totalWaves: 4, flagsCount: 1,
            featuredFusionIds: ["ultimate_cherrizilla", "cherry_nut"],
            presetDeck: ["cherry_bomb", "chomper", "wall_nut", "garlic"],
            preplacedPlants: [
                PreplacedPlantEntry(row: 1, col: 4, mainPlantId: "chompzilla"),
                PreplacedPlantEntry(row: 2, col: 4, mainPlantId: "chompzilla"),
                PreplacedPlantEntry(row: 3, col: 4, mainPlantId: "chompzilla"),
                PreplacedPlantEntry(row: 0, col: 4, mainPlantId: "wall_nut"),
                PreplacedPlantEntry(row: 4, col: 4, mainPlantId: "wall_nut")
            ],
            zombiePool: ["cherry_shooter_zombie", "football_tallnut_zombie", "gargantuar"],
            briefingCN: "【残局解谜】固定500阳光无自然产光！给中路大嘴巨兽叠种樱桃炸弹觉醒【究极樱桃战神】，边路坚果叠樱桃防爆！"
        ),
        StageSpec(
            id: "puz_02", code: "解谜-2", nameCN: "残局融合·冰火淬炼黑曜防线", mode: .puzzle, puzzleSubmode: .fusionRiddle,
            scene: .dayGrass5x9, initialSun: 450, totalWaves: 5, flagsCount: 1,
            featuredFusionIds: ["ultimate_obsidian_tall_nut", "ultimate_spikesidian"],
            presetDeck: ["ice_shroom", "jalapeno", "spikeweed"],
            preplacedPlants: [
                PreplacedPlantEntry(row: 1, col: 5, mainPlantId: "flame_tall_nut"),
                PreplacedPlantEntry(row: 2, col: 5, mainPlantId: "glacier_tall_nut"),
                PreplacedPlantEntry(row: 3, col: 5, mainPlantId: "flame_tall_nut"),
                PreplacedPlantEntry(row: 2, col: 6, mainPlantId: "ice_spikerock"),
                PreplacedPlantEntry(row: 1, col: 1, mainPlantId: "cherry_gatling"),
                PreplacedPlantEntry(row: 2, col: 1, mainPlantId: "super_cherry_shooter"),
                PreplacedPlantEntry(row: 3, col: 1, mainPlantId: "cherry_gatling")
            ],
            zombiePool: ["zomboni", "gargantuar", "obsidian_gargantuar"],
            briefingCN: "【残局解谜】巧用寒冰菇、火爆辣椒与融合手套，合成【究极黑曜石高坚果】、【玄钢地刺王】与【究极樱桃机枪】拦截冰车巨人潮！"
        ),
        StageSpec(
            id: "puz_03", code: "解谜-3", nameCN: "残局融合·核冬重炮清场考题", mode: .puzzle, puzzleSubmode: .fusionRiddle,
            scene: .poolYard6x9, initialSun: 550, totalWaves: 5, flagsCount: 1,
            featuredFusionIds: ["ultimate_coblivion_cannon", "kelp_cattail"],
            presetDeck: ["ice_shroom", "doom_shroom", "tangle_kelp", "blover"],
            preplacedPlants: [
                PreplacedPlantEntry(row: 1, col: 1, mainPlantId: "cob_cannon"),
                PreplacedPlantEntry(row: 4, col: 1, mainPlantId: "cryo_cob_cannon"),
                PreplacedPlantEntry(row: 2, col: 3, mainPlantId: "cattail", carrierId: "lily_pad"),
                PreplacedPlantEntry(row: 3, col: 3, mainPlantId: "cattail", carrierId: "lily_pad"),
                PreplacedPlantEntry(row: 0, col: 2, mainPlantId: "gold_leaf"),
                PreplacedPlantEntry(row: 5, col: 2, mainPlantId: "gold_leaf")
            ],
            zombiePool: ["dolphin_rider", "balloon_zombie", "football_tallnut_zombie", "obsidian_gargantuar"],
            briefingCN: "【残局解谜】合成【究极加农炮】、【海藻香蒲】与【究极绿宝石伞】，一举歼灭水陆空立体巨人编队！"
        ),
        StageSpec(
            id: "puz_04", code: "解谜-4", nameCN: "残局融合·星河月华终极弈局", mode: .puzzle, puzzleSubmode: .fusionRiddle,
            scene: .nightGrave5x9, initialSun: 400, totalWaves: 5, flagsCount: 1, graveCount: 4,
            featuredFusionIds: ["ultimate_magnetar", "ultimate_oblivion_shroom"],
            presetDeck: ["plantern", "magnet_shroom", "doom_shroom", "sunflower"],
            preplacedPlants: [
                PreplacedPlantEntry(row: 1, col: 2, mainPlantId: "magnet_starfruit"),
                PreplacedPlantEntry(row: 3, col: 2, mainPlantId: "lumos_starfruit"),
                PreplacedPlantEntry(row: 2, col: 3, mainPlantId: "ice_fume_shroom"),
                PreplacedPlantEntry(row: 0, col: 1, mainPlantId: "ultimate_icicle_gatling"),
                PreplacedPlantEntry(row: 4, col: 1, mainPlantId: "helios_cabbage")
            ],
            zombiePool: ["screen_door_zombie", "football_tallnut_zombie", "obsidian_gargantuar"],
            briefingCN: "【残局解谜】仅用4张催化卡激活【究极杨桃大帝】、【究极湮灭大喷菇】、【究极太阳神机枪】与【究极月神卷心菜】！"
        ),
        // I, Zombie Fusion Stages (我是僵尸·融合版)
        StageSpec(
            id: "iz_01", code: "我是僵尸-1", nameCN: "我是僵尸·突破豌豆向日葵防线", mode: .puzzle, puzzleSubmode: .iZombieAttack,
            scene: .dayGrass5x9, initialSun: 350, totalWaves: 1, flagsCount: 1,
            presetDeck: ["normal_zombie", "conehead_zombie", "pea_zombie", "pole_vaulter", "buckethead_zombie"],
            preplacedPlants: [
                PreplacedPlantEntry(row: 0, col: 1, mainPlantId: "pea_sunflower"), PreplacedPlantEntry(row: 0, col: 2, mainPlantId: "sunflower"), PreplacedPlantEntry(row: 0, col: 3, mainPlantId: "wall_nut"),
                PreplacedPlantEntry(row: 1, col: 1, mainPlantId: "sunflower"), PreplacedPlantEntry(row: 1, col: 2, mainPlantId: "cherry_shooter"), PreplacedPlantEntry(row: 1, col: 3, mainPlantId: "sun_nut"),
                PreplacedPlantEntry(row: 2, col: 1, mainPlantId: "pea_sunflower"), PreplacedPlantEntry(row: 2, col: 2, mainPlantId: "potato_nut"),
                PreplacedPlantEntry(row: 3, col: 1, mainPlantId: "sunflower"), PreplacedPlantEntry(row: 3, col: 2, mainPlantId: "pea_sunflower"), PreplacedPlantEntry(row: 3, col: 3, mainPlantId: "wall_nut"),
                PreplacedPlantEntry(row: 4, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 4, col: 2, mainPlantId: "peashooter")
            ],
            zombiePool: [],
            briefingCN: "【我是僵尸·融合版】点击上方融合僵尸卡投放至红线右侧（第6~9列），啃食向日葵获取阳光，吃掉最左端全部5颗脑子即获胜！"
        ),
        StageSpec(
            id: "iz_02", code: "我是僵尸-2", nameCN: "我是僵尸·樱桃对射与防魅惑", mode: .puzzle, puzzleSubmode: .iZombieAttack,
            scene: .nightGrave5x9, initialSun: 475, totalWaves: 1, flagsCount: 1,
            presetDeck: ["pea_zombie", "cherry_shooter_zombie", "wallnut_bucket_zombie", "pole_vaulter", "football_zombie"],
            preplacedPlants: [
                PreplacedPlantEntry(row: 0, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 0, col: 2, mainPlantId: "ice_fume_shroom"), PreplacedPlantEntry(row: 0, col: 3, mainPlantId: "hypno_nut"),
                PreplacedPlantEntry(row: 1, col: 1, mainPlantId: "sun_nut"), PreplacedPlantEntry(row: 1, col: 2, mainPlantId: "pea_sunflower"), PreplacedPlantEntry(row: 1, col: 3, mainPlantId: "cherry_nut"),
                PreplacedPlantEntry(row: 2, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 2, col: 2, mainPlantId: "flame_fume_shroom"), PreplacedPlantEntry(row: 2, col: 3, mainPlantId: "bucket_nut"),
                PreplacedPlantEntry(row: 3, col: 1, mainPlantId: "pea_sunflower"), PreplacedPlantEntry(row: 3, col: 2, mainPlantId: "sun_chomper"), PreplacedPlantEntry(row: 3, col: 3, mainPlantId: "wall_nut"),
                PreplacedPlantEntry(row: 4, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 4, col: 2, mainPlantId: "hypno_fume_shroom")
            ],
            zombiePool: [],
            briefingCN: "【我是僵尸·融合版】小心魅惑坚果（用远程樱桃射手僵尸隔空点杀，别近战去咬！）与樱桃坚果（别用樱桃僵尸打它）！"
        ),
        StageSpec(
            id: "iz_03", code: "我是僵尸-3", nameCN: "我是僵尸·重装突击破高墙", mode: .puzzle, puzzleSubmode: .iZombieAttack,
            scene: .dayGrass5x9, initialSun: 650, totalWaves: 1, flagsCount: 1,
            presetDeck: ["cherry_shooter_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie", "zomboni", "gargantuar"],
            preplacedPlants: [
                PreplacedPlantEntry(row: 0, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 0, col: 2, mainPlantId: "cherry_gatling"), PreplacedPlantEntry(row: 0, col: 4, mainPlantId: "glacier_tall_nut"),
                PreplacedPlantEntry(row: 1, col: 1, mainPlantId: "helios_cabbage"), PreplacedPlantEntry(row: 1, col: 3, mainPlantId: "spikerock"), PreplacedPlantEntry(row: 1, col: 4, mainPlantId: "sun_nut"),
                PreplacedPlantEntry(row: 2, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 2, col: 2, mainPlantId: "super_cherry_shooter"), PreplacedPlantEntry(row: 2, col: 4, mainPlantId: "flame_tall_nut"),
                PreplacedPlantEntry(row: 3, col: 1, mainPlantId: "solar_cabbage"), PreplacedPlantEntry(row: 3, col: 2, mainPlantId: "magnet_starfruit"), PreplacedPlantEntry(row: 3, col: 4, mainPlantId: "bucket_nut"),
                PreplacedPlantEntry(row: 4, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 4, col: 2, mainPlantId: "blazing_torchwood"), PreplacedPlantEntry(row: 4, col: 3, mainPlantId: "pea_sunflower")
            ],
            zombiePool: [],
            briefingCN: "【我是僵尸·融合版】派遣黑橄榄球高坚果僵尸、樱桃机枪读报僵尸与白眼巨人撕碎二阶融合防线！"
        ),
        StageSpec(
            id: "iz_04", code: "我是僵尸-4", nameCN: "我是僵尸·黑曜魔神强拆究极阵", mode: .puzzle, puzzleSubmode: .iZombieAttack,
            scene: .dayGrass5x9, initialSun: 1100, totalWaves: 1, flagsCount: 1,
            presetDeck: ["cherry_shooter_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
            preplacedPlants: [
                PreplacedPlantEntry(row: 0, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 0, col: 2, mainPlantId: "ultimate_icicle_gatling"), PreplacedPlantEntry(row: 0, col: 4, mainPlantId: "football_tall_nut"),
                PreplacedPlantEntry(row: 1, col: 1, mainPlantId: "helios_cabbage"), PreplacedPlantEntry(row: 1, col: 2, mainPlantId: "cherry_gatling"), PreplacedPlantEntry(row: 1, col: 4, mainPlantId: "glacier_tall_nut"),
                PreplacedPlantEntry(row: 2, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 2, col: 3, mainPlantId: "ultimate_cherrizilla"),
                PreplacedPlantEntry(row: 3, col: 1, mainPlantId: "helios_cabbage"), PreplacedPlantEntry(row: 3, col: 2, mainPlantId: "ultimate_magnetar"), PreplacedPlantEntry(row: 3, col: 4, mainPlantId: "flame_tall_nut"),
                PreplacedPlantEntry(row: 4, col: 1, mainPlantId: "twin_sunflower"), PreplacedPlantEntry(row: 4, col: 2, mainPlantId: "super_cherry_shooter"), PreplacedPlantEntry(row: 4, col: 4, mainPlantId: "sun_nut")
            ],
            zombiePool: [],
            briefingCN: "【我是僵尸·终极关】指挥12000HP【黑曜石红眼巨人僵尸】协同远程融合僵尸军团攻克究极植物防线，夺取全部5颗脑子！"
        )
    ]

    // 4. 十旗 / 无尽融合生存 (Survival 10-Flag & Endless Fusion Survival!)
    public static let survivalStages: [StageSpec] = [
        StageSpec(
            id: "surv_10flag", code: "十旗生存", nameCN: "泳池十旗融合生存挑战", mode: .survival,
            scene: .poolYard6x9, initialSun: 1000, totalWaves: 30, flagsCount: 10, endless: false,
            featuredFusionIds: ["ultimate_obsidian_tall_nut", "ultimate_cherry_gatling", "ultimate_coblivion_cannon", "kelp_cattail"],
            presetDeck: ["lily_pad", "sunflower", "peashooter", "cherry_bomb", "kernel_pult", "ice_shroom", "doom_shroom", "tall_nut", "jalapeno", "cattail", "tangle_kelp", "spikeweed"],
            zombiePool: ["conehead_zombie", "buckethead_zombie", "snorkel_zombie", "dolphin_rider", "zomboni", "cherry_shooter_zombie", "wallnut_bucket_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
            briefingCN: "泳池六行阵地坚守整整十面大旗！开放全部究极融合权限，每过两面大旗弹出三选一强化词条！"
        ),
        StageSpec(
            id: "surv_endless", code: "无尽生存", nameCN: "泳池无尽融合生存（无限冲榜）", mode: .survival,
            scene: .poolYard6x9, initialSun: 1500, totalWaves: 9999, flagsCount: 999, endless: true,
            featuredFusionIds: ["ultimate_cherrizilla", "ultimate_obsidian_tall_nut", "ultimate_coblivion_cannon", "ultimate_cherry_gatling", "ultimate_solar_gatling", "ultimate_spikesidian", "ultimate_doom_gatling"],
            presetDeck: ["lily_pad", "sunflower", "peashooter", "cherry_bomb", "chomper", "wall_nut", "kernel_pult", "ice_shroom", "doom_shroom", "tall_nut", "jalapeno", "spikeweed", "puff_shroom"],
            zombiePool: ["buckethead_zombie", "snorkel_zombie", "dolphin_rider", "zomboni", "balloon_zombie", "cherry_shooter_zombie", "wallnut_bucket_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
            briefingCN: "无限旗数、动态递增尸潮与黑曜石巨人倍率！支持全究极叠种与多词条无限构筑，自动记录最高坚守旗数至本地 SQLite 存档！"
        )
    ]
}
