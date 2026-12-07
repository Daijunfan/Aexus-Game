import Foundation

public enum CardTier: String, Codable, CaseIterable, Sendable {
    case white = "white"       // 经典杂交白卡（冒险解锁）
    case gold = "gold"         // 挑战专属金卡（挑战关/商店解锁）
    case diamond = "diamond"   // 至臻财神钻卡（钻石商店/盲盒解锁）

    public var displayName: String {
        switch self {
        case .white: return "经典白卡"
        case .gold: return "挑战金卡"
        case .diamond: return "至臻钻卡"
        }
    }
}

public enum LawnSceneKind: String, Codable, CaseIterable, Sendable {
    case day = "day"           // 白天草坪（5行，天降阳光）
    case night = "night"       // 黑夜墓碑（5行，无天降阳光，刷墓碑）
    case pool = "pool"         // 白天泳池（6行，第3-4行为水路）
    case fog = "fog"           // 浓雾泳池（6行，无天降阳光，右侧浓雾遮挡）
    case roof = "roof"         // 倾斜屋顶（5行，需花盆/小盆菇，前5列斜坡阻挡平射）
    case boss = "boss"         // 黑夜屋顶决战僵王（5行，杂交僵王机甲）

    public var rowCount: Int {
        switch self {
        case .pool, .fog: return 6
        case .day, .night, .roof, .boss: return 5
        }
    }

    public var columnCount: Int { 9 }

    public var hasNaturalSkySun: Bool {
        switch self {
        case .day, .pool, .roof: return true
        case .night, .fog, .boss: return false
        }
    }

    public var hasFog: Bool { self == .fog }

    public var isRoof: Bool { self == .roof || self == .boss }

    public func isWaterRow(_ row: Int) -> Bool {
        guard self == .pool || self == .fog else { return false }
        return row == 2 || row == 3
    }

    public var displayName: String {
        switch self {
        case .day: return "白天前院"
        case .night: return "黑夜墓地"
        case .pool: return "后院泳池"
        case .fog: return "迷雾深渊"
        case .roof: return "倾斜屋顶"
        case .boss: return "月夜决战僵王"
        }
    }
}

public enum GameModeKind: String, Codable, CaseIterable, Sendable {
    case adventure = "adventure"   // 杂交冒险模式（25关递进战役）
    case challenge = "challenge"   // 金卡植物专属挑战模式（8关）
    case blindBox = "blindBox"     // 随机植物盲盒模式（4关）
    case endless = "endless"       // 泳池无尽生存模式
    case almanac = "almanac"       // 完整杂交图鉴
    case shop = "shop"             // 戴夫金钻杂交商店

    public var displayName: String {
        switch self {
        case .adventure: return "杂交冒险模式"
        case .challenge: return "金卡挑战模式"
        case .blindBox: return "随机盲盒模式"
        case .endless: return "泳池无尽生存"
        case .almanac: return "杂交博物图鉴"
        case .shop: return "戴夫金钻商店"
        }
    }
}

public enum PlantSlotLayer: String, Codable, Sendable {
    case base      // 承载底座（豌豆睡莲、小盆菇）
    case main      // 主力植物槽
    case pumpkin   // 外层护罩槽（阳光南瓜掌）
    case floating  // 悬浮伴生槽（阳光豆，不占主格/南瓜槽且免普通啃咬）
}

public enum HybridPlantID: String, Codable, CaseIterable, Sendable, Hashable {
    // 18 款题面点名核心明星杂交植物
    case peaSunflower = "pea_sunflower"               // 1. 豌豆向日葵
    case sunBean = "sun_bean"                         // 2. 阳光豆
    case torchNut = "torch_nut"                       // 3. 火炬坚果
    case sunPotatoMine = "sun_potato_mine"            // 4. 阳光土豆雷
    case iceCattail = "ice_cattail"                   // 5. 寒冰香蒲（金卡）
    case hypnoDoomShroom = "hypno_doom_shroom"        // 6. 魅惑毁灭菇（金卡）
    case garlicChomper = "garlic_chomper"             // 7. 大蒜花
    case dualCactus = "dual_cactus"                   // 8. 双发仙人掌
    case winterMelonFume = "winter_melon_fume"        // 9. 寒冰西瓜喷菇
    case burgerShooter = "burger_shooter"             // 10. 汉堡王射手（金卡）
    case squashNut = "squash_nut"                     // 11. 窝瓜坚果
    case frostTallNut = "frost_tall_nut"              // 12. 冰冻坚果/高冰果（金卡）
    case goldMagnetNut = "gold_magnet_nut"            // 13. 吸金磁坚果
    case goldenMelonPult = "golden_melon_pult"        // 14. 黄金西瓜投手（金卡）
    case hologramProjector = "hologram_projector"     // 15. 全息卡牌投影（钻卡）
    case caishenMarigold = "caishen_marigold"         // 16. 财神金盏花（钻卡）
    case doomCobCannon = "doom_cob_cannon"            // 17. 毁灭加农炮（金卡）
    case mysteryGiftBox = "mystery_gift_box"          // 18. 礼盒机

    // 22 款超人气潜艇伟伟迷经典杂交植物（总计 40 款！）
    case sunScaredyShroom = "sun_scaredy_shroom"      // 19. 阳光胆小菇
    case potPuffShroom = "pot_puff_shroom"            // 20. 小盆菇（屋顶底座+射手）
    case peaLilyPad = "pea_lily_pad"                  // 21. 豌豆睡莲（水路底座+射手）
    case sunPumpkinCactus = "sun_pumpkin_cactus"      // 22. 阳光南瓜掌（套盾+产阳+反伤）
    case solarTwinSunflower = "solar_twin_sunflower"  // 23. 阳光向日葵（成长暴产阳光）
    case redEyeShroom = "red_eye_shroom"              // 24. 红眼菇（啃咬变己方红眼巨人）
    case butterGloomShroom = "butter_gloom_shroom"    // 25. 黄油忧郁菇（八向喷射+黄油定身）
    case graveMineBuster = "grave_mine_buster"        // 26. 墓碑埋雷者（噬碑产阳+留雷）
    case frostBlover = "frost_blover"                 // 27. 寒冰三叶草（吹雾吹气球+全屏冰缓）
    case solarPlantern = "solar_plantern"             // 28. 阳光灯笼草（照明+产阳+攻速光环）
    case spikerockStarfruit = "spikerock_starfruit"   // 29. 地刺杨桃（免啃扎胎+五向星镖）
    case torchJalapenoBean = "torch_jalapeno_bean"    // 30. 火炬辣椒豆（整行火海+融冰）
    case tacoPult = "taco_pult"                       // 31. 玉米卷投手（黄油/火辣/芝士三暴击）
    case gatlingTorchPea = "gatling_torch_pea"        // 32. 机枪火炬豌豆（四连发紫火球·金卡）
    case seaNutTorpedo = "sea_nut_torpedo"            // 33. 海坚果水雷（深海重甲+拖水秒杀）
    case cryoSpikerock = "cryo_spikerock"             // 34. 冰晶地刺王（抗碾压+穿甲冰刺）
    case cherryRepeater = "cherry_repeater"           // 35. 爆裂樱桃射手（迷你樱桃爆破·金卡）
    case hypnoPeashooter = "hypno_peashooter"         // 36. 魅惑射手（概率催眠反水）
    case jalapenoNut = "jalapeno_nut"                 // 37. 辣椒坚果（反伤+亡语整行灰烬）
    case supremeVipNut = "supreme_vip_nut"            // 38. 至尊VIP坚果（自愈+产金+震退·钻卡）
    case goldenMysteryBox = "golden_mystery_box"      // 39. 豪华金礼盒（必出高阶/金钻卡·金卡）
    case diamondSunflower = "diamond_sunflower"       // 40. 钻石向日葵（产阳+金币蓝钻+折射激光·钻卡）
}

public enum HybridZombieID: String, Codable, CaseIterable, Sendable, Hashable {
    // 9 款题面点名明星杂交僵尸 + 13 款特色杂交僵尸（总计 22 款！）
    case hybridBrowncoat = "hybrid_browncoat"                   // 1. 杂交领带先锋
    case coneheadPeaZombie = "conehead_pea_zombie"              // 2. 路障豌豆僵尸
    case bucketScreenDoorZombie = "bucket_screendoor_zombie"    // 3. 铁桶门板复合僵尸 ★
    case flagFrenzyZombie = "flag_frenzy_zombie"                // 4. 摇旗狂暴先锋
    case poleVaultingNutZombie = "pole_vaulting_nut_zombie"     // 5. 撑杆坚果僵尸
    case newspaperGatlingZombie = "newspaper_gatling_zombie"    // 6. 读报机枪僵尸
    case frostFootballZombie = "frost_football_zombie"          // 7. 寒冰橄榄球僵尸 ★
    case flameDiscoZombie = "flame_disco_zombie"                // 8. 火焰迪斯科僵尸 ★
    case flameBackupDancer = "flame_backup_dancer"              // 9. 火焰伴舞僵尸
    case duckyBucketDiver = "ducky_bucket_diver"                // 10. 鸭子铁桶水兵
    case armoredDolphinRider = "armored_dolphin_rider"          // 11. 铁桶海豚骑士
    case peaZomboni = "pea_zomboni"                             // 12. 豌豆冰车僵尸 ★
    case frostBobsledSquad = "frost_bobsled_squad"              // 13. 雪橇冰霜队 ★
    case blindBoxZombie = "blind_box_zombie"                    // 14. 盲盒僵尸 ★
    case balloonBomberZombie = "balloon_bomber_zombie"          // 15. 气球轰炸僵尸
    case armoredDiggerZombie = "armored_digger_zombie"          // 16. 铁盔矿工小鬼
    case pogoShieldZombie = "pogo_shield_zombie"                // 17. 跳跳铁门僵尸
    case cryoCatapultZombie = "cryo_catapult_zombie"            // 18. 冰瓜投石车僵尸
    case armoredGargantuar = "armored_gargantuar"               // 19. 武装伽刚特尔 ★
    case zomboniGargantuar = "zomboni_gargantuar"               // 20. 冰车巨人 ★
    case redEyeGargantuar = "red_eye_gargantuar"                // 21. 红眼武装伽刚特尔 ★
    case hybridZombossMech = "hybrid_zomboss_mech"              // 22. 杂交僵王博士机甲
}

public enum ProjectileKind: String, Codable, Sendable {
    case pea                // 普通豌豆（可被火炬坚果点燃）
    case snowPea            // 寒冰豌豆（减速，过火炬融化为普通豌豆）
    case firePea            // 烈焰火球（2倍伤害+小范围溅射+融冰）
    case plasmaPea          // 紫红超级火球（3倍穿甲溅射）
    case homingIceSpike     // 全屏追踪寒冰香蒲刺
    case cactusThorn        // 双发仙人掌穿透刺（破气球）
    case fumeIceWave        // 穿透整行寒冰喷雾
    case star               // 五向穿透杨桃星镖
    case spore              // 蘑菇孢子
    case sunSpore           // 阳光胆小菇孢子
    case melon              // 普通重型西瓜（抛物线）
    case winterMelon        // 寒冰西瓜（抛物线大范围冰缓）
    case goldenMelon        // 黄金西瓜（抛物线高伤爆钱）
    case taco               // 旋转美味玉米卷（抛物线三特效）
    case butter             // 定身黄油
    case cherryPea          // 爆裂樱桃弹
    case hypnoPea           // 迷幻催眠豆
    case doomCobRocket      // 洲际毁灭玉米核弹
    case goldIngot          // 财神追踪金元宝
    case diamondLaser       // 钻石折射光束
    case stolenHelmet       // 吸金磁坚果夺取的铁桶投射物
    case enemyPea           // 僵尸发射的敌方豌豆
    case enemyIceBall       // 投石车抛射寒冰球
    case bossFireball       // 僵王滚地烈焰巨球
    case bossIceball        // 僵王滚地寒冰巨球
}

public enum CollectibleKind: String, Codable, Sendable {
    case normalSun          // 25 阳光
    case smallSun           // 15 阳光
    case giantSun           // 50 阳光
    case silverCoin         // 10 金币
    case goldCoin           // 50 金币
    case blueDiamond        // 1 钻石 + 200 金币
}

public struct LiveCheatState: Codable, Equatable, Sendable {
    public var infiniteSun: Bool = false
    public var infiniteCoins: Bool = false
    public var infiniteDiamonds: Bool = false
    public var noCooldown: Bool = false
    public var autoCollect: Bool = false
    public var oneHitKill: Bool = false
    public var invinciblePlants: Bool = false
    public var unlockAllGoldCards: Bool = false
    public var speedMultiplier: Int = 1 // 1, 2, or 3

    public init(
        infiniteSun: Bool = false,
        infiniteCoins: Bool = false,
        infiniteDiamonds: Bool = false,
        noCooldown: Bool = false,
        autoCollect: Bool = false,
        oneHitKill: Bool = false,
        invinciblePlants: Bool = false,
        unlockAllGoldCards: Bool = false,
        speedMultiplier: Int = 1
    ) {
        self.infiniteSun = infiniteSun
        self.infiniteCoins = infiniteCoins
        self.infiniteDiamonds = infiniteDiamonds
        self.noCooldown = noCooldown
        self.autoCollect = autoCollect
        self.oneHitKill = oneHitKill
        self.invinciblePlants = invinciblePlants
        self.unlockAllGoldCards = unlockAllGoldCards
        self.speedMultiplier = min(max(speedMultiplier, 1), 3)
    }

    public var hasAnyActiveCheat: Bool {
        infiniteSun || infiniteCoins || infiniteDiamonds || noCooldown ||
        autoCollect || oneHitKill || invinciblePlants || unlockAllGoldCards ||
        speedMultiplier > 1
    }

    public mutating func resetAll() {
        self = LiveCheatState()
    }
}

public struct HybridPlantSpec: Codable, Sendable, Identifiable {
    public var id: HybridPlantID
    public var nameZh: String
    public var nameEn: String
    public var parentsZh: String
    public var tier: CardTier
    public var slotLayer: PlantSlotLayer
    public var sunCost: Int
    public var cooldownSeconds: Double
    public var maxHP: Double
    public var attackDamage: Double
    public var attackInterval: Double
    public var sunProdAmount: Int
    public var sunProdInterval: Double
    public var aquaticOnly: Bool
    public var amphibious: Bool
    public var unchewableGround: Bool
    public var blocksVaultAndPogo: Bool
    public var shopCoinPrice: Int
    public var shopDiamondPrice: Int
    public var dualTraitSummary: String
    public var almanacLore: String

    public init(
        id: HybridPlantID,
        nameZh: String,
        nameEn: String,
        parentsZh: String,
        tier: CardTier,
        slotLayer: PlantSlotLayer = .main,
        sunCost: Int,
        cooldownSeconds: Double,
        maxHP: Double = 300,
        attackDamage: Double = 0,
        attackInterval: Double = 0,
        sunProdAmount: Int = 0,
        sunProdInterval: Double = 0,
        aquaticOnly: Bool = false,
        amphibious: Bool = false,
        unchewableGround: Bool = false,
        blocksVaultAndPogo: Bool = false,
        shopCoinPrice: Int = 0,
        shopDiamondPrice: Int = 0,
        dualTraitSummary: String,
        almanacLore: String
    ) {
        self.id = id
        self.nameZh = nameZh
        self.nameEn = nameEn
        self.parentsZh = parentsZh
        self.tier = tier
        self.slotLayer = slotLayer
        self.sunCost = sunCost
        self.cooldownSeconds = cooldownSeconds
        self.maxHP = maxHP
        self.attackDamage = attackDamage
        self.attackInterval = attackInterval
        self.sunProdAmount = sunProdAmount
        self.sunProdInterval = sunProdInterval
        self.aquaticOnly = aquaticOnly
        self.amphibious = amphibious
        self.unchewableGround = unchewableGround
        self.blocksVaultAndPogo = blocksVaultAndPogo
        self.shopCoinPrice = shopCoinPrice
        self.shopDiamondPrice = shopDiamondPrice
        self.dualTraitSummary = dualTraitSummary
        self.almanacLore = almanacLore
    }
}

public struct HybridZombieSpec: Codable, Sendable, Identifiable {
    public var id: HybridZombieID
    public var nameZh: String
    public var nameEn: String
    public var hybridFormulaZh: String
    public var baseHP: Double
    public var helmetArmorHP: Double
    public var shieldArmorHP: Double
    public var hasMetallicArmor: Bool
    public var speedCellsPerSec: Double
    public var dpsBite: Double
    public var aquaticOnly: Bool
    public var isVehicle: Bool
    public var isFlying: Bool
    public var chillImmune: Bool
    public var threatWeight: Int
    public var traitSummary: String
    public var almanacLore: String

    public init(
        id: HybridZombieID,
        nameZh: String,
        nameEn: String,
        hybridFormulaZh: String,
        baseHP: Double,
        helmetArmorHP: Double = 0,
        shieldArmorHP: Double = 0,
        hasMetallicArmor: Bool = false,
        speedCellsPerSec: Double = 0.23,
        dpsBite: Double = 100,
        aquaticOnly: Bool = false,
        isVehicle: Bool = false,
        isFlying: Bool = false,
        chillImmune: Bool = false,
        threatWeight: Int = 1,
        traitSummary: String,
        almanacLore: String
    ) {
        self.id = id
        self.nameZh = nameZh
        self.nameEn = nameEn
        self.hybridFormulaZh = hybridFormulaZh
        self.baseHP = baseHP
        self.helmetArmorHP = helmetArmorHP
        self.shieldArmorHP = shieldArmorHP
        self.hasMetallicArmor = hasMetallicArmor
        self.speedCellsPerSec = speedCellsPerSec
        self.dpsBite = dpsBite
        self.aquaticOnly = aquaticOnly
        self.isVehicle = isVehicle
        self.isFlying = isFlying
        self.chillImmune = chillImmune
        self.threatWeight = threatWeight
        self.traitSummary = traitSummary
        self.almanacLore = almanacLore
    }
}

public struct StageDefinition: Codable, Sendable, Identifiable {
    public var id: String
    public var code: String
    public var titleZh: String
    public var subtitleZh: String
    public var mode: GameModeKind
    public var scene: LawnSceneKind
    public var startingSun: Int
    public var flagCount: Int
    public var wavesPerFlag: Int
    public var initialGraveCount: Int
    public var fixedLoadout: [HybridPlantID]?
    public var rewardPlant: HybridPlantID?
    public var rewardCoins: Int
    public var rewardDiamonds: Int
    public var zombiePool: [HybridZombieID]
    public var bossStage: Bool

    public init(
        id: String,
        code: String,
        titleZh: String,
        subtitleZh: String,
        mode: GameModeKind,
        scene: LawnSceneKind,
        startingSun: Int = 150,
        flagCount: Int = 2,
        wavesPerFlag: Int = 5,
        initialGraveCount: Int = 0,
        fixedLoadout: [HybridPlantID]? = nil,
        rewardPlant: HybridPlantID? = nil,
        rewardCoins: Int = 200,
        rewardDiamonds: Int = 0,
        zombiePool: [HybridZombieID],
        bossStage: Bool = false
    ) {
        self.id = id
        self.code = code
        self.titleZh = titleZh
        self.subtitleZh = subtitleZh
        self.mode = mode
        self.scene = scene
        self.startingSun = startingSun
        self.flagCount = flagCount
        self.wavesPerFlag = wavesPerFlag
        self.initialGraveCount = initialGraveCount
        self.fixedLoadout = fixedLoadout
        self.rewardPlant = rewardPlant
        self.rewardCoins = rewardCoins
        self.rewardDiamonds = rewardDiamonds
        self.zombiePool = zombiePool
        self.bossStage = bossStage
    }
}
