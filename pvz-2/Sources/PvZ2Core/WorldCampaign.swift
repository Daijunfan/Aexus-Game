import Foundation

public struct WaveSpawnEntry: Codable, Sendable, Equatable {
    public var zombie: ZombieID
    public var count: Int
    public var forcedRow: Int?
    public var carriesPlantFood: Bool
    public var viaSandstorm: Bool

    public init(
        _ zombie: ZombieID,
        count: Int = 1,
        row: Int? = nil,
        plantFood: Bool = false,
        sandstorm: Bool = false
    ) {
        self.zombie = zombie
        self.count = count
        self.forcedRow = row
        self.carriesPlantFood = plantFood
        self.viaSandstorm = sandstorm
    }
}

public struct WaveSpec: Codable, Sendable, Equatable {
    public var isHugeWaveFlag: Bool
    public var entries: [WaveSpawnEntry]

    public init(flag: Bool = false, entries: [WaveSpawnEntry]) {
        self.isHugeWaveFlag = flag
        self.entries = entries
    }
}

public struct StageDefinition: Sendable, Equatable {
    public let id: String               // e.g. "ancient_egypt-1" ... "dark_ages-6"
    public let era: EraID
    public let stageNumber: Int         // 1...6 (6 is Boss Battle)
    public let title: String
    public let subtitle: String
    public let startingSun: Int
    public let plankRows: Set<Int>      // For Pirate Seas (cols 5..8): rows WITHOUT planks are open sea!
    public let minecartTracks: [MinecartTrackSpec]
    public let taijiTiles: [GridCoord]
    public let weaponStands: [WeaponStandPlacement]
    public let powerTiles: [PowerTilePlacement]
    public let initialGraves: [GravePlacement]
    public let bossID: ZombieID?
    public let rewardPlants: [PlantID]
    public let rewardShardPlants: [PlantID]
    public let rewardCoins: Int
    public let rewardGems: Int
    public let dialogues: [DialogueLine]
    public let recommendedSeeds: [PlantID]
    public let waves: [WaveSpec]

    public var isBossStage: Bool {
        bossID != nil
    }

    public var displayCode: String {
        "\(era.chineseTitle) \(stageNumber == 6 ? "Boss" : "第\(stageNumber)天")"
    }
}

public enum WorldCampaign {
    public static let allStages: [StageDefinition] = buildAllStages()

    public static let byID: [String: StageDefinition] = {
        Dictionary(uniqueKeysWithValues: allStages.map { ($0.id, $0) })
    }()

    public static func stages(for era: EraID) -> [StageDefinition] {
        allStages.filter { $0.era == era }.sorted { $0.stageNumber < $1.stageNumber }
    }

    public static func stage(era: EraID, number: Int) -> StageDefinition {
        let clamped = max(1, min(6, number))
        return byID["\(era.rawValue)-\(clamped)"] ?? allStages[0]
    }

    public static func nextStage(after current: StageDefinition) -> StageDefinition? {
        if current.stageNumber < 6 {
            return stage(era: current.era, number: current.stageNumber + 1)
        }
        let eras = EraID.allCases
        if let idx = eras.firstIndex(of: current.era), idx + 1 < eras.count {
            return stage(era: eras[idx + 1], number: 1)
        }
        return nil
    }

    private static func buildAllStages() -> [StageDefinition] {
        var result: [StageDefinition] = []
        result.append(contentsOf: buildAncientEgypt())
        result.append(contentsOf: buildPirateSeas())
        result.append(contentsOf: buildWildWest())
        result.append(contentsOf: buildKongfuWorld())
        result.append(contentsOf: buildFarFuture())
        result.append(contentsOf: buildDarkAges())
        return result
    }

    // MARK: - 1. Ancient Egypt
    private static func buildAncientEgypt() -> [StageDefinition] {
        let allRows: Set<Int> = [0, 1, 2, 3, 4]
        return [
            StageDefinition(
                id: "ancient_egypt-1", era: .ancientEgypt, stageNumber: 1,
                title: "第 1 天 · 时空墨西哥卷饼之旅",
                subtitle: "初抵公元前 2500 年金字塔绿洲，小心太阳神僵尸抢夺阳光！",
                startingSun: 150, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [GravePlacement(col: 6, row: 1, kind: .normal), GravePlacement(col: 7, row: 3, kind: .sunRune)],
                bossID: nil,
                rewardPlants: [.bonkChoy], rewardShardPlants: [.peashooter, .sunflower, .cabbagePult],
                rewardCoins: 600, rewardGems: 15,
                dialogues: [
                    DialogueLine(.crazyDave, "潘妮！我只是想再吃一口刚那个完美玉米卷，你怎么把咱们传送到长满胡子的金字塔来了？！"),
                    DialogueLine(.penny, "根据时空导航仪显示，戴夫用户，这里是公元前 2500 年的神秘埃及——而且前方侦测到发绿光的能量豆僵尸！"),
                    DialogueLine(.crazyDave, "给植物喂颗绿油油的能量豆！让木乃伊尝尝豌豆机枪的厉害，歪比巴卜！")
                ],
                recommendedSeeds: [.sunflower, .peashooter, .wallNut, .potatoMine, .cabbagePult, .bloomerang, .icebergLettuce, .graveBuster],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.mummyBasic, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.mummyBasic, count: 2), WaveSpawnEntry(.raZombie, count: 1, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.mummyCone, count: 2), WaveSpawnEntry(.mummyBasic, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.mummyCone, count: 3),
                        WaveSpawnEntry(.raZombie, count: 2, plantFood: true),
                        WaveSpawnEntry(.mummyBasic, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "ancient_egypt-2", era: .ancientEgypt, stageNumber: 2,
                title: "第 2 天 · 烈焰火把与寒冰生菜",
                subtitle: "探险家僵尸举着秒杀火把逼近，用寒冰系熄灭火焰！",
                startingSun: 150, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 5, row: 0, kind: .normal),
                    GravePlacement(col: 6, row: 2, kind: .sunRune),
                    GravePlacement(col: 7, row: 4, kind: .normal)
                ],
                bossID: nil,
                rewardPlants: [.repeater, .snowPea], rewardShardPlants: [.bloomerang, .bonkChoy, .icebergLettuce],
                rewardCoins: 750, rewardGems: 18,
                dialogues: [
                    DialogueLine(.penny, "警告：探险家僵尸手中的火把温度高达 900 摄氏度，触碰即焚毁植物。"),
                    DialogueLine(.crazyDave, "那就给他们来点冰镇生菜沙拉！或者给冰冻生菜喂能量豆直接全屏冰封！")
                ],
                recommendedSeeds: [.sunflower, .peashooter, .bloomerang, .bonkChoy, .wallNut, .icebergLettuce, .graveBuster, .cabbagePult],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.mummyBasic, count: 2), WaveSpawnEntry(.explorerZombie, count: 1)]),
                    WaveSpec(entries: [WaveSpawnEntry(.mummyCone, count: 2), WaveSpawnEntry(.explorerZombie, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.raZombie, count: 2), WaveSpawnEntry(.mummyBucket, count: 1)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.explorerZombie, count: 3, plantFood: true),
                        WaveSpawnEntry(.mummyCone, count: 3),
                        WaveSpawnEntry(.mummyBucket, count: 1)
                    ])
                ]
            ),
            StageDefinition(
                id: "ancient_egypt-3", era: .ancientEgypt, stageNumber: 3,
                title: "第 3 天 · 沙尘暴突袭与犬神墓碑",
                subtitle: "沙尘暴会将木乃伊直接卷入腹地，墓碑生成者不断造碑封锁射界！",
                startingSun: 175, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 5, row: 1, kind: .normal),
                    GravePlacement(col: 5, row: 3, kind: .plantFoodRune),
                    GravePlacement(col: 7, row: 2, kind: .sunRune)
                ],
                bossID: nil,
                rewardPlants: [.twinSunflower], rewardShardPlants: [.repeater, .snowPea, .graveBuster],
                rewardCoins: 900, rewardGems: 20,
                dialogues: [
                    DialogueLine(.penny, "气压骤降——沙尘暴奇袭即将把僵尸直接吹送到草坪中央，同时侦测到墓碑生成者！"),
                    DialogueLine(.crazyDave, "带上噬碑藤和回旋镖射手！回旋镖能穿透整排墓碑痛揍后面的家伙！")
                ],
                recommendedSeeds: [.sunflower, .snowPea, .bloomerang, .bonkChoy, .wallNut, .graveBuster, .cabbagePult, .potatoMine],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.mummyBasic, count: 2), WaveSpawnEntry(.tombRaiser, count: 1)]),
                    WaveSpec(entries: [WaveSpawnEntry(.mummyCone, count: 2, sandstorm: true), WaveSpawnEntry(.raZombie, count: 1, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.tombRaiser, count: 2), WaveSpawnEntry(.explorerZombie, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.mummyCone, count: 3, sandstorm: true),
                        WaveSpawnEntry(.tombRaiser, count: 2, plantFood: true),
                        WaveSpawnEntry(.mummyBucket, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "ancient_egypt-4", era: .ancientEgypt, stageNumber: 4,
                title: "第 4 天 · 法老石棺苏醒",
                subtitle: "法老僵尸的黄金石棺极其坚硬，碎裂后真身移速飙升！",
                startingSun: 200, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 4, row: 2, kind: .sunRune),
                    GravePlacement(col: 6, row: 0, kind: .normal),
                    GravePlacement(col: 6, row: 4, kind: .plantFoodRune)
                ],
                bossID: nil,
                rewardPlants: [], rewardShardPlants: [.twinSunflower, .bonkChoy, .wallNut, .bloomerang],
                rewardCoins: 1100, rewardGems: 22,
                dialogues: [
                    DialogueLine(.crazyDave, "哇哦！那个棺材自己在走路！里面装的是陈年辣酱吗？"),
                    DialogueLine(.penny, "那是法老石棺，外壳击碎后法老僵尸会以双倍速度扑向植物，请提前布置菜问与坚果防线。")
                ],
                recommendedSeeds: [.twinSunflower, .snowPea, .repeater, .bonkChoy, .wallNut, .graveBuster, .bloomerang, .icebergLettuce],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.mummyCone, count: 2), WaveSpawnEntry(.pharaohZombie, count: 1)]),
                    WaveSpec(entries: [WaveSpawnEntry(.explorerZombie, count: 2, sandstorm: true), WaveSpawnEntry(.tombRaiser, count: 1, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.pharaohZombie, count: 2, plantFood: true), WaveSpawnEntry(.raZombie, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.pharaohZombie, count: 3),
                        WaveSpawnEntry(.mummyBucket, count: 2, sandstorm: true),
                        WaveSpawnEntry(.explorerZombie, count: 2, plantFood: true)
                    ])
                ]
            ),
            StageDefinition(
                id: "ancient_egypt-5", era: .ancientEgypt, stageNumber: 5,
                title: "第 5 天 · 金字塔巨人之影",
                subtitle: "埃及巨人僵尸挥舞巨型石棺登场，善用能量豆与战术技能迎战！",
                startingSun: 225, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 5, row: 1, kind: .plantFoodRune),
                    GravePlacement(col: 5, row: 3, kind: .sunRune),
                    GravePlacement(col: 7, row: 0, kind: .normal),
                    GravePlacement(col: 7, row: 4, kind: .normal)
                ],
                bossID: nil,
                rewardPlants: [], rewardShardPlants: [.peashooter, .repeater, .snowPea, .cabbagePult],
                rewardCoins: 1400, rewardGems: 25,
                dialogues: [
                    DialogueLine(.penny, "强烈震动预警！埃及巨人僵尸正在靠近，普通坚果只能挡住他一锤，但喂了能量豆的铁甲坚果能硬扛重击！"),
                    DialogueLine(.crazyDave, "实在不行咱右下角还有单机金币买的闪电手指和战术黄瓜！爽快轰他！")
                ],
                recommendedSeeds: [.twinSunflower, .snowPea, .repeater, .bonkChoy, .wallNut, .potatoMine, .bloomerang, .icebergLettuce],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.mummyCone, count: 3), WaveSpawnEntry(.raZombie, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.pharaohZombie, count: 2), WaveSpawnEntry(.tombRaiser, count: 2, sandstorm: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.mummyGargantuar, count: 1, row: 2, plantFood: true), WaveSpawnEntry(.explorerZombie, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.mummyGargantuar, count: 1, row: 1),
                        WaveSpawnEntry(.pharaohZombie, count: 2, plantFood: true),
                        WaveSpawnEntry(.mummyBucket, count: 3, sandstorm: true)
                    ])
                ]
            ),
            StageDefinition(
                id: "ancient_egypt-6", era: .ancientEgypt, stageNumber: 6,
                title: "第 6 天 · 决战狮身人面像僵尸博士！",
                subtitle: "击破僵王博士的埃及机甲！在它蓄力冲撞时释放能量豆大招可将其眩晕打断！",
                startingSun: 450, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 5, row: 0, kind: .plantFoodRune),
                    GravePlacement(col: 5, row: 4, kind: .plantFoodRune)
                ],
                bossID: .bossSphinxinator,
                rewardPlants: [.kernelPult, .snapdragon, .springBean],
                rewardShardPlants: [.bonkChoy, .bloomerang, .repeater, .twinSunflower],
                rewardCoins: 2500, rewardGems: 45,
                dialogues: [
                    DialogueLine(.zomboss, "愚蠢的戴夫！为了抢你半口玉米卷，本博士亲自驾驶【狮身人面像机甲】来碾碎你的大脑了！"),
                    DialogueLine(.penny, "注意！机甲会跨两行蓄力冲锋并召唤法老与沙尘暴。在它张嘴蓄力时释放能量豆大招可直接眩晕它！"),
                    DialogueLine(.crazyDave, "打赢他就能拿到时空钥匙去海盗港湾吹海风啦！冲啊植物们！")
                ],
                recommendedSeeds: [.twinSunflower, .repeater, .snowPea, .bonkChoy, .bloomerang, .wallNut, .cabbagePult, .graveBuster],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.mummyCone, count: 2), WaveSpawnEntry(.raZombie, count: 1, plantFood: true)]),
                    WaveSpec(flag: true, entries: [WaveSpawnEntry(.pharaohZombie, count: 2, plantFood: true), WaveSpawnEntry(.explorerZombie, count: 2)])
                ]
            )
        ]
    }

    // MARK: - 2. Pirate Seas
    private static func buildPirateSeas() -> [StageDefinition] {
        return [
            StageDefinition(
                id: "pirate_seas-1", era: .pirateSeas, stageNumber: 1,
                title: "第 1 天 · 登船跳板与断层海面",
                subtitle: "右侧第 1、5 行是无甲板深海！弹簧豆可将海盗直接弹落大海秒杀！",
                startingSun: 150, plankRows: [1, 2, 3], minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [], bossID: nil,
                rewardPlants: [.spikeweed], rewardShardPlants: [.snapdragon, .kernelPult, .springBean],
                rewardCoins: 800, rewardGems: 18,
                dialogues: [
                    DialogueLine(.crazyDave, "阿霍伊！潘妮，我们站在一艘货真价实的 1679 年海盗船甲板上！"),
                    DialogueLine(.penny, "右侧只有中间三条木跳板连接敌船，其余两行是深海断层。把弹簧豆种在跳板尽头，能把僵尸弹进海里直接喂鱼！")
                ],
                recommendedSeeds: [.sunflower, .kernelPult, .snapdragon, .springBean, .wallNut, .peashooter, .bonkChoy, .icebergLettuce],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.pirateBasic, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.pirateCone, count: 2), WaveSpawnEntry(.swashbuckler, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.pirateCone, count: 3), WaveSpawnEntry(.seagullZombie, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.swashbuckler, count: 3, plantFood: true),
                        WaveSpawnEntry(.pirateBucket, count: 1),
                        WaveSpawnEntry(.seagullZombie, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "pirate_seas-2", era: .pirateSeas, stageNumber: 2,
                title: "第 2 天 · 飞索突袭与海鸥空军",
                subtitle: "飞索海盗荡秋千空降无甲板行，玉米投手的黄油能一击坠毁海鸥僵尸！",
                startingSun: 175, plankRows: [0, 4], minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [], bossID: nil,
                rewardPlants: [.threepeater, .cherryBomb], rewardShardPlants: [.kernelPult, .snapdragon, .spikeweed],
                rewardCoins: 950, rewardGems: 20,
                dialogues: [
                    DialogueLine(.penny, "侦测到大量飞索海盗正试图荡过中央海面空降第 5 列甲板，同时海鸥僵尸可无视深海飞行！"),
                    DialogueLine(.crazyDave, "火龙草守中路喷火烤全翅，玉米投手扔黄油粘住海鸥嘴巴！")
                ],
                recommendedSeeds: [.twinSunflower, .kernelPult, .snapdragon, .springBean, .spikeweed, .wallNut, .repeater, .icebergLettuce],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.pirateBasic, count: 2), WaveSpawnEntry(.seagullZombie, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.swashbuckler, count: 3, plantFood: true), WaveSpawnEntry(.pirateCone, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.seagullZombie, count: 3), WaveSpawnEntry(.pirateBucket, count: 1, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.swashbuckler, count: 4),
                        WaveSpawnEntry(.seagullZombie, count: 3, plantFood: true),
                        WaveSpawnEntry(.pirateBucket, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "pirate_seas-3", era: .pirateSeas, stageNumber: 3,
                title: "第 3 天 · 轰隆滚桶与地刺破阵",
                subtitle: "滚桶僵尸会直接碾扁普通植物，在跳板口铺设地刺即可扎爆木桶！",
                startingSun: 175, plankRows: [1, 2, 3, 4], minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [], bossID: nil,
                rewardPlants: [.spikerock], rewardShardPlants: [.threepeater, .cherryBomb, .spikeweed],
                rewardCoins: 1100, rewardGems: 22,
                dialogues: [
                    DialogueLine(.crazyDave, "小心那个推着大醋桶的海盗！他会把我的向日葵压成葵花籽饼！"),
                    DialogueLine(.penny, "地刺不会受木桶碾压，反而能一击扎破木桶，再用火龙草清掉桶里钻出来的小鬼。")
                ],
                recommendedSeeds: [.twinSunflower, .snapdragon, .spikeweed, .kernelPult, .threepeater, .wallNut, .cherryBomb, .springBean],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.pirateCone, count: 2), WaveSpawnEntry(.barrelRoller, count: 1)]),
                    WaveSpec(entries: [WaveSpawnEntry(.barrelRoller, count: 2, plantFood: true), WaveSpawnEntry(.swashbuckler, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.pirateCaptain, count: 2), WaveSpawnEntry(.seagullZombie, count: 3)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.barrelRoller, count: 3, plantFood: true),
                        WaveSpawnEntry(.pirateCaptain, count: 2),
                        WaveSpawnEntry(.pirateBucket, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "pirate_seas-4", era: .pirateSeas, stageNumber: 4,
                title: "第 4 天 · 漫天小鬼火炮齐射",
                subtitle: "敌舰跳板架起小鬼火炮！解锁椰子加农炮，点击炮身发射重磅榴弹轰碎敌阵！",
                startingSun: 225, plankRows: [0, 2, 4], minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [], bossID: nil,
                rewardPlants: [.coconutCannon], rewardShardPlants: [.spikerock, .snapdragon, .kernelPult],
                rewardCoins: 1250, rewardGems: 24,
                dialogues: [
                    DialogueLine(.penny, "敌船架起了海盗小鬼炮！如果不尽快远程摧毁，它会把成群小鬼直接发射到我方后排！"),
                    DialogueLine(.crazyDave, "来而不往非礼也！咱们等会儿就解锁椰子加农炮，一炮轰翻对面整条甲板！")
                ],
                recommendedSeeds: [.twinSunflower, .threepeater, .snapdragon, .spikerock, .kernelPult, .wallNut, .cherryBomb, .springBean],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.pirateCone, count: 2), WaveSpawnEntry(.impCannon, count: 1, row: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.swashbuckler, count: 3, plantFood: true), WaveSpawnEntry(.impCannon, count: 1, row: 0)]),
                    WaveSpec(entries: [WaveSpawnEntry(.barrelRoller, count: 2), WaveSpawnEntry(.pirateCaptain, count: 2, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.impCannon, count: 2),
                        WaveSpawnEntry(.pirateBucket, count: 2, plantFood: true),
                        WaveSpawnEntry(.seagullZombie, count: 4)
                    ])
                ]
            ),
            StageDefinition(
                id: "pirate_seas-5", era: .pirateSeas, stageNumber: 5,
                title: "第 5 天 · 加勒比风暴总攻",
                subtitle: "点击已装填的椰子加农炮发射重炮，配合弹簧豆能量豆大招把全场海盗震入海底！",
                startingSun: 275, plankRows: [1, 3], minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [], bossID: nil,
                rewardPlants: [], rewardShardPlants: [.coconutCannon, .snapdragon, .spikerock, .threepeater],
                rewardCoins: 1500, rewardGems: 26,
                dialogues: [
                    DialogueLine(.crazyDave, "试试给弹簧豆喂一颗能量豆！整条船一抖，跳板旁边的僵尸全得下海游泳！"),
                    DialogueLine(.penny, "椰子加农炮已就位：直接鼠标点击发光炮身即可向该行发射 3×3 高爆椰子重弹。")
                ],
                recommendedSeeds: [.twinSunflower, .coconutCannon, .snapdragon, .spikerock, .springBean, .kernelPult, .wallNut, .cherryBomb],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.pirateCone, count: 3), WaveSpawnEntry(.swashbuckler, count: 3, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.impCannon, count: 2), WaveSpawnEntry(.barrelRoller, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.pirateCaptain, count: 3, plantFood: true), WaveSpawnEntry(.seagullZombie, count: 4)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.barrelRoller, count: 3),
                        WaveSpawnEntry(.impCannon, count: 2, plantFood: true),
                        WaveSpawnEntry(.swashbuckler, count: 4)
                    ])
                ]
            ),
            StageDefinition(
                id: "pirate_seas-6", era: .pirateSeas, stageNumber: 6,
                title: "第 6 天 · 决战海盗甲板机甲僵尸博士！",
                subtitle: "独眼僵王驾驶巨型甲板步行机甲来袭！用椰子重炮、火龙草与钢地刺彻底击沉它！",
                startingSun: 500, plankRows: [0, 1, 2, 3, 4], minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [], bossID: .bossPlankWalker,
                rewardPlants: [.splitPea, .chiliBean, .lightningReed],
                rewardShardPlants: [.coconutCannon, .snapdragon, .spikerock, .springBean],
                rewardCoins: 2800, rewardGems: 50,
                dialogues: [
                    DialogueLine(.zomboss, "升起骷髅旗！我的【甲板行者号机甲】将把漫天海盗小鬼轰进你的脑壳里！"),
                    DialogueLine(.penny, "机甲炮口亮起时会在甲板上空降成群小鬼，火龙草与三线射手能瞬间清理弹幕。"),
                    DialogueLine(.crazyDave, "开炮！把他的独眼海盗机甲轰成劈柴，下一站去狂野西部淘金喽！")
                ],
                recommendedSeeds: [.twinSunflower, .coconutCannon, .snapdragon, .threepeater, .spikerock, .kernelPult, .wallNut, .cherryBomb],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.pirateCone, count: 2), WaveSpawnEntry(.swashbuckler, count: 2, plantFood: true)]),
                    WaveSpec(flag: true, entries: [WaveSpawnEntry(.barrelRoller, count: 2, plantFood: true), WaveSpawnEntry(.pirateCaptain, count: 2)])
                ]
            )
        ]
    }

    // MARK: - 3. Wild West
    private static func buildWildWest() -> [StageDefinition] {
        let allRows: Set<Int> = [0, 1, 2, 3, 4]
        return [
            StageDefinition(
                id: "wild_west-1", era: .wildWest, stageNumber: 1,
                title: "第 1 天 · 飞驰吧！轨道矿车",
                subtitle: "把主力射手种在铁轨矿车上，用鼠标上下拖拽矿车即可一夫当关守五路！",
                startingSun: 175, plankRows: allRows,
                minecartTracks: [
                    MinecartTrackSpec(col: 1, rowStart: 0, rowEnd: 4, initialRow: 2),
                    MinecartTrackSpec(col: 3, rowStart: 1, rowEnd: 3, initialRow: 2)
                ],
                taijiTiles: [], weaponStands: [], powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [.tallNut], rewardShardPlants: [.splitPea, .lightningReed, .chiliBean],
                rewardCoins: 950, rewardGems: 20,
                dialogues: [
                    DialogueLine(.penny, "欢迎来到 1850 年狂野西部！看到草坪上的金属导轨和矿车了吗？"),
                    DialogueLine(.crazyDave, "把强力植物种进矿车里，鼠标按住矿车上下一滑，哪行来僵尸就滑去哪行突突他！太省阳光啦！")
                ],
                recommendedSeeds: [.twinSunflower, .repeater, .lightningReed, .splitPea, .chiliBean, .wallNut, .bonkChoy, .snowPea],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.cowboyBasic, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.cowboyCone, count: 2), WaveSpawnEntry(.prospectorZombie, count: 1, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.cowboyCone, count: 3), WaveSpawnEntry(.ponchoZombie, count: 1)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.prospectorZombie, count: 2, plantFood: true),
                        WaveSpawnEntry(.cowboyBucket, count: 2),
                        WaveSpawnEntry(.cowboyCone, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "wild_west-2", era: .wildWest, stageNumber: 2,
                title: "第 2 天 · 炸药绕后与闪电鸡群",
                subtitle: "淘金僵尸会炸飞到第 1 列反向啃食；鸡贼僵尸释放极速僵尸鸡，闪电芦苇一电一片！",
                startingSun: 175, plankRows: allRows,
                minecartTracks: [
                    MinecartTrackSpec(col: 0, rowStart: 0, rowEnd: 4, initialRow: 1),
                    MinecartTrackSpec(col: 2, rowStart: 0, rowEnd: 2, initialRow: 1),
                    MinecartTrackSpec(col: 2, rowStart: 3, rowEnd: 4, initialRow: 3)
                ],
                taijiTiles: [], weaponStands: [], powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [.melonPult, .jalapeno], rewardShardPlants: [.lightningReed, .splitPea, .tallNut],
                rewardCoins: 1100, rewardGems: 22,
                dialogues: [
                    DialogueLine(.crazyDave, "咯咯哒！！那个披铁丝网的家伙浑身都是发疯的闪电鸡！"),
                    DialogueLine(.penny, "闪电芦苇的连锁电弧可以瞬间清空整群僵尸鸡；至于引燃炸药绕后的淘金僵尸，用双向射手或寒冰熄灭引信即可。")
                ],
                recommendedSeeds: [.twinSunflower, .lightningReed, .splitPea, .snowPea, .tallNut, .chiliBean, .snapdragon, .spikerock],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.cowboyBasic, count: 2), WaveSpawnEntry(.chickenWrangler, count: 1)]),
                    WaveSpec(entries: [WaveSpawnEntry(.prospectorZombie, count: 2, plantFood: true), WaveSpawnEntry(.chickenWrangler, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.ponchoZombie, count: 2), WaveSpawnEntry(.chickenWrangler, count: 2, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.chickenWrangler, count: 3, plantFood: true),
                        WaveSpawnEntry(.prospectorZombie, count: 3),
                        WaveSpawnEntry(.cowboyBucket, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "wild_west-3", era: .wildWest, stageNumber: 3,
                title: "第 3 天 · 午夜酒吧钢琴曲",
                subtitle: "钢琴僵尸奏响西部舞曲令全场牛仔上下乱窜换道！地刺与巴豆可一击终结！",
                startingSun: 200, plankRows: allRows,
                minecartTracks: [
                    MinecartTrackSpec(col: 1, rowStart: 0, rowEnd: 4, initialRow: 2),
                    MinecartTrackSpec(col: 4, rowStart: 0, rowEnd: 4, initialRow: 2)
                ],
                taijiTiles: [], weaponStands: [], powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [.torchwood], rewardShardPlants: [.melonPult, .jalapeno, .chiliBean],
                rewardCoins: 1250, rewardGems: 24,
                dialogues: [
                    DialogueLine(.penny, "听到那阵荒诞的钢琴声了吗？钢琴僵尸会让附近的牛仔僵尸随着节拍上下换道，并且钢琴本身会碾碎普通植物。"),
                    DialogueLine(.crazyDave, "滑开矿车别让钢琴撞上！然后在地上摆颗钢地刺，扎碎他的破钢琴！")
                ],
                recommendedSeeds: [.twinSunflower, .melonPult, .lightningReed, .splitPea, .spikerock, .chiliBean, .tallNut, .jalapeno],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.cowboyCone, count: 2), WaveSpawnEntry(.pianistZombie, count: 1, row: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.ponchoZombie, count: 2, plantFood: true), WaveSpawnEntry(.chickenWrangler, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.pianistZombie, count: 2, plantFood: true), WaveSpawnEntry(.prospectorZombie, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.pianistZombie, count: 2),
                        WaveSpawnEntry(.chickenWrangler, count: 3, plantFood: true),
                        WaveSpawnEntry(.ponchoZombie, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "wild_west-4", era: .wildWest, stageNumber: 4,
                title: "第 4 天 · 三轨纵横冰西瓜",
                subtitle: "三列超长导轨横贯荒野，解锁重装控场神器【冰西瓜】！",
                startingSun: 250, plankRows: allRows,
                minecartTracks: [
                    MinecartTrackSpec(col: 1, rowStart: 0, rowEnd: 4, initialRow: 0),
                    MinecartTrackSpec(col: 2, rowStart: 0, rowEnd: 4, initialRow: 2),
                    MinecartTrackSpec(col: 3, rowStart: 0, rowEnd: 4, initialRow: 4)
                ],
                taijiTiles: [], weaponStands: [], powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [.winterMelon], rewardShardPlants: [.melonPult, .torchwood, .lightningReed],
                rewardCoins: 1400, rewardGems: 26,
                dialogues: [
                    DialogueLine(.crazyDave, "三条贯通全场的长铁轨！把西瓜投手和椰子炮架在矿车上，咱们就是西部移动装甲列车！"),
                    DialogueLine(.penny, "过关即可解锁终极减速重炮【冰西瓜】，群体溅射外加熄灭淘金僵尸全部炸药引信。")
                ],
                recommendedSeeds: [.twinSunflower, .melonPult, .coconutCannon, .lightningReed, .splitPea, .torchwood, .spikerock, .tallNut],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.cowboyCone, count: 3), WaveSpawnEntry(.prospectorZombie, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.pianistZombie, count: 1), WaveSpawnEntry(.ponchoZombie, count: 3)]),
                    WaveSpec(entries: [WaveSpawnEntry(.chickenWrangler, count: 3, plantFood: true), WaveSpawnEntry(.cowboyBucket, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.pianistZombie, count: 2, plantFood: true),
                        WaveSpawnEntry(.prospectorZombie, count: 3),
                        WaveSpawnEntry(.chickenWrangler, count: 4)
                    ])
                ]
            ),
            StageDefinition(
                id: "wild_west-5", era: .wildWest, stageNumber: 5,
                title: "第 5 天 · 大峡谷正午决斗",
                subtitle: "冰西瓜坐镇滑轨矿车，迎战全编制的西部亡命牛仔军团！",
                startingSun: 300, plankRows: allRows,
                minecartTracks: [
                    MinecartTrackSpec(col: 1, rowStart: 0, rowEnd: 4, initialRow: 1),
                    MinecartTrackSpec(col: 3, rowStart: 0, rowEnd: 4, initialRow: 3)
                ],
                taijiTiles: [], weaponStands: [], powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [], rewardShardPlants: [.winterMelon, .lightningReed, .tallNut, .splitPea],
                rewardCoins: 1650, rewardGems: 28,
                dialogues: [
                    DialogueLine(.penny, "正午十二点已到，大峡谷最大规模尸潮来袭！"),
                    DialogueLine(.crazyDave, "把冰西瓜种在矿车里，喂颗能量豆直接全屏下冰雹西瓜雨！")
                ],
                recommendedSeeds: [.twinSunflower, .winterMelon, .lightningReed, .splitPea, .spikerock, .tallNut, .jalapeno, .chiliBean],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.ponchoZombie, count: 3), WaveSpawnEntry(.chickenWrangler, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.pianistZombie, count: 2), WaveSpawnEntry(.prospectorZombie, count: 3)]),
                    WaveSpec(entries: [WaveSpawnEntry(.cowboyBucket, count: 3, plantFood: true), WaveSpawnEntry(.chickenWrangler, count: 3)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.pianistZombie, count: 2, plantFood: true),
                        WaveSpawnEntry(.ponchoZombie, count: 4),
                        WaveSpawnEntry(.prospectorZombie, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "wild_west-6", era: .wildWest, stageNumber: 6,
                title: "第 6 天 · 决战西部铁甲战车僵尸博士！",
                subtitle: "当战车博士用红十字准星锁定矿车发射导弹时，迅速拖动矿车滑离原位完美闪避！",
                startingSun: 550, plankRows: allRows,
                minecartTracks: [
                    MinecartTrackSpec(col: 0, rowStart: 0, rowEnd: 4, initialRow: 2),
                    MinecartTrackSpec(col: 2, rowStart: 0, rowEnd: 4, initialRow: 1),
                    MinecartTrackSpec(col: 4, rowStart: 0, rowEnd: 4, initialRow: 3)
                ],
                taijiTiles: [], weaponStands: [], powerTiles: [], initialGraves: [], bossID: .bossWarWagon,
                rewardPlants: [.resistantRadish, .fireGourd, .heavenlyPeach],
                rewardShardPlants: [.winterMelon, .melonPult, .lightningReed, .coconutCannon],
                rewardCoins: 3200, rewardGems: 55,
                dialogues: [
                    DialogueLine(.zomboss, "吁——驾！见识本博士的蒸汽铁甲机械战马【战争篷车号】吧！连你的矿车一起炸上天！"),
                    DialogueLine(.penny, "提示：看到地面出现红色导弹准星时，用鼠标拖动矿车滑到别的格子就能无伤躲开导弹！"),
                    DialogueLine(.crazyDave, "打翻这匹铁皮驴子，咱们下一站穿越去神秘东方的功夫世界学武功！")
                ],
                recommendedSeeds: [.twinSunflower, .winterMelon, .lightningReed, .splitPea, .coconutCannon, .spikerock, .tallNut, .jalapeno],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.cowboyCone, count: 2), WaveSpawnEntry(.chickenWrangler, count: 2, plantFood: true)]),
                    WaveSpec(flag: true, entries: [WaveSpawnEntry(.ponchoZombie, count: 2, plantFood: true), WaveSpawnEntry(.prospectorZombie, count: 2)])
                ]
            )
        ]
    }

    // MARK: - 4. Kongfu World
    private static func buildKongfuWorld() -> [StageDefinition] {
        let allRows: Set<Int> = [0, 1, 2, 3, 4]
        return [
            StageDefinition(
                id: "kongfu_world-1", era: .kongfuWorld, stageNumber: 1,
                title: "第 1 天 · 八卦太极生生不息",
                subtitle: "在发光【八卦能量太极阵】上种植植物，太极阵会随时间源源不断自动凝结能量豆！",
                startingSun: 175, plankRows: allRows, minecartTracks: [],
                taijiTiles: [GridCoord(col: 1, row: 1), GridCoord(col: 1, row: 3), GridCoord(col: 3, row: 2)],
                weaponStands: [WeaponStandPlacement(col: 6, row: 1, kind: .nunchaku), WeaponStandPlacement(col: 6, row: 3, kind: .torch)],
                powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [.bambooShoot], rewardShardPlants: [.resistantRadish, .fireGourd, .heavenlyPeach],
                rewardCoins: 1150, rewardGems: 24,
                dialogues: [
                    DialogueLine(.crazyDave, "嚯哈！！云海石台、阴阳八卦阵！我觉得我的胡子都充满内力了！"),
                    DialogueLine(.penny, "在发光八卦太极格上种下植物即可汲取天地灵气，持续自动产出能量豆！但千万小心右侧兵器架——普通武僧碰到兵器架会立刻满血变身为双截棍或火把精英！")
                ],
                recommendedSeeds: [.twinSunflower, .winterMelon, .resistantRadish, .fireGourd, .heavenlyPeach, .bonkChoy, .snapdragon, .snowPea],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.kongfuBasic, count: 3)]),
                    WaveSpec(entries: [WaveSpawnEntry(.monkCone, count: 2), WaveSpawnEntry(.torchMonk, count: 1, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.kongfuBasic, count: 3), WaveSpawnEntry(.qigongZombie, count: 1)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.monkCone, count: 3, plantFood: true),
                        WaveSpawnEntry(.torchMonk, count: 2),
                        WaveSpawnEntry(.qigongZombie, count: 1)
                    ])
                ]
            ),
            StageDefinition(
                id: "kongfu_world-2", era: .kongfuWorld, stageNumber: 2,
                title: "第 2 天 · 吸星气功与定海白萝卜",
                subtitle: "气功僵尸会隔空把整行植物吸向尸群！前排种下【白萝卜】即可稳如泰山免疫移位！",
                startingSun: 200, plankRows: allRows, minecartTracks: [],
                taijiTiles: [GridCoord(col: 0, row: 0), GridCoord(col: 0, row: 2), GridCoord(col: 0, row: 4)],
                weaponStands: [
                    WeaponStandPlacement(col: 6, row: 0, kind: .broadsword),
                    WeaponStandPlacement(col: 7, row: 2, kind: .nunchaku),
                    WeaponStandPlacement(col: 6, row: 4, kind: .powderKeg)
                ],
                powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [], rewardShardPlants: [.resistantRadish, .bambooShoot, .fireGourd],
                rewardCoins: 1300, rewardGems: 26,
                dialogues: [
                    DialogueLine(.penny, "气功僵尸正在运功拉扯整排植物，而且双截棍武僧能反弹直射豌豆！"),
                    DialogueLine(.crazyDave, "前排种一排大白萝卜扎稳马步，后排用冰西瓜和点击喷火的火葫芦把兵器架一块儿烧成灰！")
                ],
                recommendedSeeds: [.twinSunflower, .winterMelon, .resistantRadish, .fireGourd, .bambooShoot, .heavenlyPeach, .snapdragon, .bonkChoy],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.kongfuBasic, count: 3), WaveSpawnEntry(.qigongZombie, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.drinkingMonk, count: 2, plantFood: true), WaveSpawnEntry(.torchMonk, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.qigongZombie, count: 2), WaveSpawnEntry(.powderKegZombie, count: 2, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.qigongZombie, count: 3),
                        WaveSpawnEntry(.drinkingMonk, count: 2, plantFood: true),
                        WaveSpawnEntry(.powderKegZombie, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "kongfu_world-3", era: .kongfuWorld, stageNumber: 3,
                title: "第 3 天 · 烈火武僧与霹雳火药桶",
                subtitle: "火把武僧与自爆火药桶双路突进，用冰西瓜灭火并靠仙桃光环持续治愈前排！",
                startingSun: 225, plankRows: allRows, minecartTracks: [],
                taijiTiles: [GridCoord(col: 1, row: 1), GridCoord(col: 2, row: 2), GridCoord(col: 1, row: 3)],
                weaponStands: [
                    WeaponStandPlacement(col: 5, row: 1, kind: .torch),
                    WeaponStandPlacement(col: 5, row: 3, kind: .powderKeg),
                    WeaponStandPlacement(col: 7, row: 2, kind: .nunchaku)
                ],
                powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [], rewardShardPlants: [.heavenlyPeach, .fireGourd, .bonkChoy, .winterMelon],
                rewardCoins: 1450, rewardGems: 28,
                dialogues: [
                    DialogueLine(.crazyDave, "仙桃闻起来太香了！把它种在白萝卜和菜问中间，大家边回血边打咏春拳！"),
                    DialogueLine(.penny, "太极格产出的多余能量豆可以尽情喂给火葫芦，三昧真火能瞬间清空整行精英武僧。")
                ],
                recommendedSeeds: [.twinSunflower, .winterMelon, .resistantRadish, .heavenlyPeach, .fireGourd, .bonkChoy, .bambooShoot, .icebergLettuce],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.torchMonk, count: 2), WaveSpawnEntry(.monkCone, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.powderKegZombie, count: 2, plantFood: true), WaveSpawnEntry(.drinkingMonk, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.qigongZombie, count: 2), WaveSpawnEntry(.torchMonk, count: 3, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.powderKegZombie, count: 3),
                        WaveSpawnEntry(.torchMonk, count: 3, plantFood: true),
                        WaveSpawnEntry(.drinkingMonk, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "kongfu_world-4", era: .kongfuWorld, stageNumber: 4,
                title: "第 4 天 · 十八铜人巨像阵",
                subtitle: "少林铜人巨像披挂重铜护甲震地而来，利用五星梅花太极阵连环爆发大招！",
                startingSun: 275, plankRows: allRows, minecartTracks: [],
                taijiTiles: [
                    GridCoord(col: 1, row: 0), GridCoord(col: 1, row: 2), GridCoord(col: 1, row: 4),
                    GridCoord(col: 2, row: 1), GridCoord(col: 2, row: 3)
                ],
                weaponStands: [
                    WeaponStandPlacement(col: 6, row: 1, kind: .broadsword),
                    WeaponStandPlacement(col: 6, row: 3, kind: .nunchaku)
                ],
                powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [], rewardShardPlants: [.resistantRadish, .bambooShoot, .coconutCannon, .melonPult],
                rewardCoins: 1650, rewardGems: 30,
                dialogues: [
                    DialogueLine(.penny, "五座八卦太极阵全部激活！只要全部种满植物，每隔十余秒就能收获一波能量豆雨！"),
                    DialogueLine(.crazyDave, "管他什么十八铜人，能量豆管够，挨个轰飞！")
                ],
                recommendedSeeds: [.twinSunflower, .winterMelon, .coconutCannon, .resistantRadish, .heavenlyPeach, .fireGourd, .bambooShoot, .spikerock],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.monkCone, count: 3), WaveSpawnEntry(.qigongZombie, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.bronzeGargantuar, count: 1, row: 2), WaveSpawnEntry(.drinkingMonk, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.torchMonk, count: 3, plantFood: true), WaveSpawnEntry(.powderKegZombie, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.bronzeGargantuar, count: 2, plantFood: true),
                        WaveSpawnEntry(.qigongZombie, count: 2),
                        WaveSpawnEntry(.drinkingMonk, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "kongfu_world-5", era: .kongfuWorld, stageNumber: 5,
                title: "第 5 天 · 武林盟主擂台赛",
                subtitle: "滑轨矿车与八卦太极阵同场联动，抵御四大门派精英武僧与铜人围攻！",
                startingSun: 300, plankRows: allRows,
                minecartTracks: [MinecartTrackSpec(col: 3, rowStart: 0, rowEnd: 4, initialRow: 2)],
                taijiTiles: [GridCoord(col: 0, row: 1), GridCoord(col: 0, row: 3), GridCoord(col: 2, row: 2)],
                weaponStands: [
                    WeaponStandPlacement(col: 6, row: 0, kind: .nunchaku),
                    WeaponStandPlacement(col: 6, row: 2, kind: .torch),
                    WeaponStandPlacement(col: 6, row: 4, kind: .powderKeg)
                ],
                powerTiles: [], initialGraves: [], bossID: nil,
                rewardPlants: [], rewardShardPlants: [.fireGourd, .heavenlyPeach, .winterMelon, .bonkChoy],
                rewardCoins: 1850, rewardGems: 32,
                dialogues: [
                    DialogueLine(.crazyDave, "既有八卦太极格产能量豆，中间还有一辆滑轨矿车！这简直是神仙擂台！"),
                    DialogueLine(.penny, "守住这波围攻，武林幕后黑手【持刀大侠机甲宗师】就要现身了。")
                ],
                recommendedSeeds: [.twinSunflower, .winterMelon, .resistantRadish, .heavenlyPeach, .fireGourd, .bambooShoot, .lightningReed, .cherryBomb],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.kongfuBasic, count: 4), WaveSpawnEntry(.qigongZombie, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.bronzeGargantuar, count: 1, row: 1), WaveSpawnEntry(.powderKegZombie, count: 3)]),
                    WaveSpec(entries: [WaveSpawnEntry(.drinkingMonk, count: 3, plantFood: true), WaveSpawnEntry(.torchMonk, count: 3)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.bronzeGargantuar, count: 2, plantFood: true),
                        WaveSpawnEntry(.powderKegZombie, count: 3),
                        WaveSpawnEntry(.qigongZombie, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "kongfu_world-6", era: .kongfuWorld, stageNumber: 6,
                title: "第 6 天 · 决战持刀大侠机甲宗师！",
                subtitle: "借助四象八卦太极阵源源不断凝聚能量豆，击破剑气纵横的持刀大侠宗师 Boss！",
                startingSun: 600, plankRows: allRows, minecartTracks: [],
                taijiTiles: [
                    GridCoord(col: 1, row: 0), GridCoord(col: 1, row: 2), GridCoord(col: 1, row: 4),
                    GridCoord(col: 2, row: 1), GridCoord(col: 2, row: 3)
                ],
                weaponStands: [WeaponStandPlacement(col: 5, row: 2, kind: .broadsword)],
                powerTiles: [], initialGraves: [], bossID: .bossGrandmasterMech,
                rewardPlants: [.laserBean, .citron, .emPeach, .infiNut],
                rewardShardPlants: [.resistantRadish, .fireGourd, .heavenlyPeach, .bambooShoot],
                rewardCoins: 3600, rewardGems: 60,
                dialogues: [
                    DialogueLine(.zomboss, "天下武功，唯快不破！尝尝我这尊融合玄铁机关的【持刀大侠机甲宗师】的半月刀气吧！"),
                    DialogueLine(.penny, "宗师挥刀前地面会亮起凌厉刀芒，用白萝卜与仙桃稳住前排，靠八卦阵狂暴倾泻能量豆大招反击！"),
                    DialogueLine(.crazyDave, "看我的降龙十八颗能量豆！打赢直接飞向公元 2323 年未来世界！")
                ],
                recommendedSeeds: [.twinSunflower, .winterMelon, .coconutCannon, .resistantRadish, .heavenlyPeach, .fireGourd, .bambooShoot, .bonkChoy],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.monkCone, count: 3), WaveSpawnEntry(.torchMonk, count: 2, plantFood: true)]),
                    WaveSpec(flag: true, entries: [WaveSpawnEntry(.bronzeGargantuar, count: 1, plantFood: true), WaveSpawnEntry(.drinkingMonk, count: 2)])
                ]
            )
        ]
    }

    // MARK: - 5. Far Future
    private static func buildFarFuture() -> [StageDefinition] {
        let allRows: Set<Int> = [0, 1, 2, 3, 4]
        return [
            StageDefinition(
                id: "far_future-1", era: .farFuture, stageNumber: 1,
                title: "第 1 天 · 同色联动能量瓷砖！",
                subtitle: "给任意【能量瓷砖】上的植物喂 1 颗能量豆，所有同色瓷砖上的植物全部同步免费放大招！",
                startingSun: 200, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [],
                powerTiles: [
                    PowerTilePlacement(col: 1, row: 0, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 2, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 4, group: .alphaGreen),
                    PowerTilePlacement(col: 3, row: 1, group: .betaRed),
                    PowerTilePlacement(col: 3, row: 3, group: .betaRed)
                ],
                initialGraves: [], bossID: nil,
                rewardPlants: [.tileTurnip], rewardShardPlants: [.laserBean, .citron, .infiNut],
                rewardCoins: 1300, rewardGems: 26,
                dialogues: [
                    DialogueLine(.penny, "抵达公元 2323 年未来世界！全息甲板上铺设了联动能量瓷砖（绿■、红●、青▲）。"),
                    DialogueLine(.crazyDave, "把三棵激光豆种在三块绿瓷砖上，只喂一颗能量豆，三条毁灭激光同时轰出去！这也太爽了吧！！")
                ],
                recommendedSeeds: [.twinSunflower, .laserBean, .citron, .emPeach, .infiNut, .snapdragon, .winterMelon, .bonkChoy],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.futureBasic, count: 3)]),
                    WaveSpec(entries: [WaveSpawnEntry(.jetpackZombie, count: 3, plantFood: true), WaveSpawnEntry(.futureBasic, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.shieldZombie, count: 2), WaveSpawnEntry(.roboCone, count: 1, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.shieldZombie, count: 2, plantFood: true),
                        WaveSpawnEntry(.jetpackZombie, count: 4),
                        WaveSpawnEntry(.roboCone, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "far_future-2", era: .farFuture, stageNumber: 2,
                title: "第 2 天 · 电磁护盾与脉冲瘫痪",
                subtitle: "电磁盾机甲张开 3 行护盾吸收子弹；激光豆可直接穿透，脉冲黄桃能一发瘫痪所有机甲！",
                startingSun: 225, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [],
                powerTiles: [
                    PowerTilePlacement(col: 0, row: 1, group: .betaRed),
                    PowerTilePlacement(col: 0, row: 3, group: .betaRed),
                    PowerTilePlacement(col: 2, row: 0, group: .gammaCyan),
                    PowerTilePlacement(col: 2, row: 2, group: .gammaCyan),
                    PowerTilePlacement(col: 2, row: 4, group: .gammaCyan)
                ],
                initialGraves: [], bossID: nil,
                rewardPlants: [.powerLily], rewardShardPlants: [.emPeach, .laserBean, .tileTurnip],
                rewardCoins: 1450, rewardGems: 28,
                dialogues: [
                    DialogueLine(.penny, "全息坚果喂食能量豆后会架起纵贯全部 5 行的能量力场屏障，连喷气背包僵尸也飞不过去！"),
                    DialogueLine(.crazyDave, "再丢一颗 25 阳光的脉冲黄桃，对面整群铁皮机甲全得趴窝冒电火花！")
                ],
                recommendedSeeds: [.twinSunflower, .laserBean, .citron, .emPeach, .infiNut, .tileTurnip, .lightningReed, .winterMelon],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.futureBasic, count: 2), WaveSpawnEntry(.shieldZombie, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.roboCone, count: 2, plantFood: true), WaveSpawnEntry(.jetpackZombie, count: 3)]),
                    WaveSpec(entries: [WaveSpawnEntry(.discoTron3000, count: 1, row: 2), WaveSpawnEntry(.shieldZombie, count: 2, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.discoTron3000, count: 2),
                        WaveSpawnEntry(.roboCone, count: 2, plantFood: true),
                        WaveSpawnEntry(.jetpackZombie, count: 4)
                    ])
                ]
            ),
            StageDefinition(
                id: "far_future-3", era: .farFuture, stageNumber: 3,
                title: "第 3 天 · 机械冲撞与迪斯科霓虹",
                subtitle: "机械橄榄球会把植物一格格撞退挤飞！用脉冲黄桃控场并靠能量花量产能量豆！",
                startingSun: 250, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [],
                powerTiles: [
                    PowerTilePlacement(col: 1, row: 0, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 1, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 3, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 4, group: .alphaGreen),
                    PowerTilePlacement(col: 2, row: 2, group: .deltaGold)
                ],
                initialGraves: [], bossID: nil,
                rewardPlants: [.magnifyingGrass], rewardShardPlants: [.powerLily, .citron, .infiNut],
                rewardCoins: 1650, rewardGems: 30,
                dialogues: [
                    DialogueLine(.crazyDave, "那个橄榄球机器人不吃脑子改推人啦！它把我的向日葵全挤下草坪了！"),
                    DialogueLine(.penny, "给充能柚子喂能量豆，一发雷霆电浆球能把整行机械橄榄球和迪斯科机甲直接撞飞清场！")
                ],
                recommendedSeeds: [.twinSunflower, .citron, .laserBean, .emPeach, .infiNut, .powerLily, .tileTurnip, .winterMelon],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.jetpackZombie, count: 3), WaveSpawnEntry(.mechaFootball, count: 1, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.discoTron3000, count: 1), WaveSpawnEntry(.mechaFootball, count: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.shieldZombie, count: 2, plantFood: true), WaveSpawnEntry(.roboCone, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.mechaFootball, count: 3, plantFood: true),
                        WaveSpawnEntry(.discoTron3000, count: 2),
                        WaveSpawnEntry(.shieldZombie, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "far_future-4", era: .farFuture, stageNumber: 4,
                title: "第 4 天 · 棱镜聚焦与机甲巨人",
                subtitle: "点击【棱镜草】消耗 50 阳光瞬发高能彩虹光束，点杀空降的未来机甲巨人！",
                startingSun: 300, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [],
                powerTiles: [
                    PowerTilePlacement(col: 0, row: 0, group: .gammaCyan),
                    PowerTilePlacement(col: 0, row: 2, group: .gammaCyan),
                    PowerTilePlacement(col: 0, row: 4, group: .gammaCyan),
                    PowerTilePlacement(col: 2, row: 1, group: .alphaGreen),
                    PowerTilePlacement(col: 2, row: 3, group: .alphaGreen)
                ],
                initialGraves: [], bossID: nil,
                rewardPlants: [], rewardShardPlants: [.magnifyingGrass, .laserBean, .citron, .emPeach],
                rewardCoins: 1850, rewardGems: 32,
                dialogues: [
                    DialogueLine(.penny, "未来机甲巨人已切入大气层，它的眼部激光可远程灼烧后排植物。"),
                    DialogueLine(.crazyDave, "前排铺双子向日葵产阳光，给绿瓷砖再补几个瓷砖萝卜，全场联动五炮齐发！")
                ],
                recommendedSeeds: [.twinSunflower, .magnifyingGrass, .laserBean, .citron, .emPeach, .infiNut, .powerLily, .tileTurnip],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.roboCone, count: 2), WaveSpawnEntry(.shieldZombie, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.gargantuarPrime, count: 1, row: 2), WaveSpawnEntry(.jetpackZombie, count: 4)]),
                    WaveSpec(entries: [WaveSpawnEntry(.mechaFootball, count: 2, plantFood: true), WaveSpawnEntry(.discoTron3000, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.gargantuarPrime, count: 2, plantFood: true),
                        WaveSpawnEntry(.mechaFootball, count: 2),
                        WaveSpawnEntry(.shieldZombie, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "far_future-5", era: .farFuture, stageNumber: 5,
                title: "第 5 天 · 星际矩阵五重奏",
                subtitle: "整列 5 块同色绿色能量瓷砖全部贯通！体验一颗能量豆触发五路超级激光齐射的极致震撼！",
                startingSun: 350, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [],
                powerTiles: [
                    PowerTilePlacement(col: 1, row: 0, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 1, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 2, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 3, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 4, group: .alphaGreen),
                    PowerTilePlacement(col: 3, row: 1, group: .betaRed),
                    PowerTilePlacement(col: 3, row: 3, group: .betaRed)
                ],
                initialGraves: [], bossID: nil,
                rewardPlants: [], rewardShardPlants: [.powerLily, .tileTurnip, .laserBean, .citron],
                rewardCoins: 2050, rewardGems: 35,
                dialogues: [
                    DialogueLine(.crazyDave, "五块绿色能量瓷砖连成一整排！！种满五棵激光豆或充能柚子，喂一颗豆子就是毁天灭地！"),
                    DialogueLine(.penny, "能量读数突破峰值——准备好迎接明日机甲僵尸博士的挑战吧！")
                ],
                recommendedSeeds: [.twinSunflower, .laserBean, .citron, .emPeach, .infiNut, .powerLily, .winterMelon, .magnifyingGrass],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.shieldZombie, count: 3), WaveSpawnEntry(.jetpackZombie, count: 4, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.discoTron3000, count: 2), WaveSpawnEntry(.mechaFootball, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.gargantuarPrime, count: 2), WaveSpawnEntry(.roboCone, count: 3, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.gargantuarPrime, count: 2, plantFood: true),
                        WaveSpawnEntry(.discoTron3000, count: 2),
                        WaveSpawnEntry(.mechaFootball, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "far_future-6", era: .farFuture, stageNumber: 6,
                title: "第 6 天 · 决战明日机甲僵尸博士！",
                subtitle: "明日机甲会发射导弹炸毁能量瓷砖！用脉冲黄桃瘫痪它，并用联动瓷砖爆发齐射终结战斗！",
                startingSun: 650, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [],
                powerTiles: [
                    PowerTilePlacement(col: 1, row: 0, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 2, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 4, group: .alphaGreen),
                    PowerTilePlacement(col: 2, row: 1, group: .betaRed),
                    PowerTilePlacement(col: 2, row: 3, group: .betaRed)
                ],
                initialGraves: [], bossID: .bossTomorrowTron,
                rewardPlants: [.sunBean, .puffShroom, .lavaGuava],
                rewardShardPlants: [.laserBean, .citron, .powerLily, .tileTurnip],
                rewardCoins: 4000, rewardGems: 65,
                dialogues: [
                    DialogueLine(.zomboss, "未来属于僵尸帝国！我的【明日机甲号】导弹连你脚下的能量瓷砖都能炸成碎渣！"),
                    DialogueLine(.penny, "重要情报：瓷砖萝卜可以随时修补被炸毁的能量瓷砖，脉冲黄桃也能直接令明日机甲短暂瘫痪！"),
                    DialogueLine(.crazyDave, "全舰激光充能！轰碎这个铁疙瘩，最后一站杀回中世纪黑暗时代！")
                ],
                recommendedSeeds: [.twinSunflower, .laserBean, .citron, .emPeach, .infiNut, .powerLily, .tileTurnip, .winterMelon],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.roboCone, count: 2), WaveSpawnEntry(.jetpackZombie, count: 3, plantFood: true)]),
                    WaveSpec(flag: true, entries: [WaveSpawnEntry(.shieldZombie, count: 2, plantFood: true), WaveSpawnEntry(.mechaFootball, count: 2)])
                ]
            )
        ]
    }

    // MARK: - 6. Dark Ages
    private static func buildDarkAges() -> [StageDefinition] {
        let allRows: Set<Int> = [0, 1, 2, 3, 4]
        return [
            StageDefinition(
                id: "dark_ages-1", era: .darkAges, stageNumber: 1,
                title: "第 1 夜 · 符文墓碑与午夜微光",
                subtitle: "夜晚天空不再掉落阳光，但击碎发光【太阳符文墓碑】与【绿叶符文墓碑】会爆出海量阳光与能量豆！",
                startingSun: 150, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 4, row: 1, kind: .sunRune),
                    GravePlacement(col: 5, row: 3, kind: .sunRune),
                    GravePlacement(col: 6, row: 2, kind: .plantFoodRune),
                    GravePlacement(col: 7, row: 0, kind: .normal)
                ],
                bossID: nil,
                rewardPlants: [], rewardShardPlants: [.puffShroom, .sunBean, .lavaGuava],
                rewardCoins: 1400, rewardGems: 28,
                dialogues: [
                    DialogueLine(.penny, "这里是公元 948 年黑暗时代。夜间没有自然日照，但地面冒出的符文墓碑蕴藏着浓缩阳光与能量豆！"),
                    DialogueLine(.crazyDave, "免费的小喷菇喂一颗能量豆，全场所有小喷菇都会一起疯狂喷射！墓碑瞬间变提款机！")
                ],
                recommendedSeeds: [.twinSunflower, .puffShroom, .sunBean, .laserBean, .snapdragon, .graveBuster, .wallNut, .lavaGuava],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.peasantBasic, count: 3)]),
                    WaveSpec(entries: [WaveSpawnEntry(.peasantCone, count: 2), WaveSpawnEntry(.darkImp, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.knightZombie, count: 1), WaveSpawnEntry(.peasantCone, count: 3)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.knightZombie, count: 2, plantFood: true),
                        WaveSpawnEntry(.peasantCone, count: 3),
                        WaveSpawnEntry(.darkImp, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "dark_ages-2", era: .darkAges, stageNumber: 2,
                title: "第 2 夜 · 致命杂耍！小丑反弹子弹",
                subtitle: "千万别用豌豆或投手打【小丑僵尸】，它会把实体子弹反弹回来轰杀植物！请用激光豆、火龙草或闪电芦苇！",
                startingSun: 175, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 4, row: 0, kind: .sunRune),
                    GravePlacement(col: 4, row: 4, kind: .sunRune),
                    GravePlacement(col: 6, row: 1, kind: .plantFoodRune),
                    GravePlacement(col: 6, row: 3, kind: .normal)
                ],
                bossID: nil,
                rewardPlants: [], rewardShardPlants: [.laserBean, .snapdragon, .lightningReed, .lavaGuava],
                rewardCoins: 1550, rewardGems: 30,
                dialogues: [
                    DialogueLine(.penny, "高度危险！宫廷小丑僵尸高速旋转时会把豌豆、西瓜、椰子炮全部反弹回植物身上！"),
                    DialogueLine(.crazyDave, "看我的激光豆、火龙草和闪电芦苇！光束、火焰和闪电他可没法用手接住反弹！")
                ],
                recommendedSeeds: [.twinSunflower, .puffShroom, .laserBean, .snapdragon, .lightningReed, .lavaGuava, .infiNut, .graveBuster],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.peasantCone, count: 2), WaveSpawnEntry(.jesterZombie, count: 1)]),
                    WaveSpec(entries: [WaveSpawnEntry(.jesterZombie, count: 2, plantFood: true), WaveSpawnEntry(.knightZombie, count: 1)]),
                    WaveSpec(entries: [WaveSpawnEntry(.jesterZombie, count: 2), WaveSpawnEntry(.darkImp, count: 3, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.jesterZombie, count: 3, plantFood: true),
                        WaveSpawnEntry(.knightZombie, count: 2),
                        WaveSpawnEntry(.peasantCone, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "dark_ages-3", era: .darkAges, stageNumber: 3,
                title: "第 3 夜 · 咩咩魔咒！暗黑大法师",
                subtitle: "大法师在远处挥杖把植物变成绵羊！用激光豆穿透前排击杀法师，所有绵羊即可瞬间解除诅咒！",
                startingSun: 200, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 4, row: 2, kind: .sunRune),
                    GravePlacement(col: 5, row: 0, kind: .plantFoodRune),
                    GravePlacement(col: 5, row: 4, kind: .sunRune),
                    GravePlacement(col: 7, row: 1, kind: .normal),
                    GravePlacement(col: 7, row: 3, kind: .normal)
                ],
                bossID: nil,
                rewardPlants: [], rewardShardPlants: [.sunBean, .puffShroom, .cherryBomb, .jalapeno],
                rewardCoins: 1750, rewardGems: 32,
                dialogues: [
                    DialogueLine(.crazyDave, "咩——？！那个白胡子巫师把我的双子向日葵变成小绵羊了！！"),
                    DialogueLine(.penny, "绵羊无法攻击或产阳光，但只要击毙施法的大法师僵尸，他施展的所有绵羊魔咒都会立即解除恢复原状！")
                ],
                recommendedSeeds: [.twinSunflower, .puffShroom, .laserBean, .lightningReed, .cherryBomb, .lavaGuava, .sunBean, .infiNut],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.peasantCone, count: 2), WaveSpawnEntry(.wizardZombie, count: 1)]),
                    WaveSpec(entries: [WaveSpawnEntry(.knightZombie, count: 2), WaveSpawnEntry(.wizardZombie, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.jesterZombie, count: 2), WaveSpawnEntry(.wizardZombie, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.wizardZombie, count: 3, plantFood: true),
                        WaveSpawnEntry(.jesterZombie, count: 2),
                        WaveSpawnEntry(.knightZombie, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "dark_ages-4", era: .darkAges, stageNumber: 4,
                title: "第 4 夜 · 铁骑破城与熔岩裂谷",
                subtitle: "重甲骑士掩护小丑与法师推进，用阳光豆榨取骑士阳光并以岩浆番石榴焚毁敌阵！",
                startingSun: 225, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 3, row: 1, kind: .sunRune),
                    GravePlacement(col: 3, row: 3, kind: .sunRune),
                    GravePlacement(col: 5, row: 2, kind: .plantFoodRune),
                    GravePlacement(col: 6, row: 0, kind: .plantFoodRune),
                    GravePlacement(col: 6, row: 4, kind: .normal)
                ],
                bossID: nil,
                rewardPlants: [], rewardShardPlants: [.lavaGuava, .sunBean, .laserBean, .bonkChoy],
                rewardCoins: 1950, rewardGems: 35,
                dialogues: [
                    DialogueLine(.penny, "重甲骑士血量极高，正好让它吃下一颗阳光豆——每打它一下都会爆出源源不断的阳光！"),
                    DialogueLine(.crazyDave, "再丢一颗岩浆番石榴炸穿整排铁甲！")
                ],
                recommendedSeeds: [.twinSunflower, .sunBean, .puffShroom, .laserBean, .snapdragon, .lavaGuava, .cherryBomb, .infiNut],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.knightZombie, count: 2), WaveSpawnEntry(.jesterZombie, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.wizardZombie, count: 2), WaveSpawnEntry(.darkGargantuar, count: 1, row: 2)]),
                    WaveSpec(entries: [WaveSpawnEntry(.knightZombie, count: 3, plantFood: true), WaveSpawnEntry(.jesterZombie, count: 2)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.darkGargantuar, count: 2, plantFood: true),
                        WaveSpawnEntry(.wizardZombie, count: 3),
                        WaveSpawnEntry(.jesterZombie, count: 2)
                    ])
                ]
            ),
            StageDefinition(
                id: "dark_ages-5", era: .darkAges, stageNumber: 5,
                title: "第 5 夜 · 哥特满月百鬼夜行",
                subtitle: "墓碑狂潮不断破土，暗黑巨人、小丑与大法师倾巢而出！",
                startingSun: 275, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [], powerTiles: [],
                initialGraves: [
                    GravePlacement(col: 4, row: 0, kind: .sunRune),
                    GravePlacement(col: 4, row: 2, kind: .plantFoodRune),
                    GravePlacement(col: 4, row: 4, kind: .sunRune),
                    GravePlacement(col: 6, row: 1, kind: .plantFoodRune),
                    GravePlacement(col: 6, row: 3, kind: .sunRune)
                ],
                bossID: nil,
                rewardPlants: [], rewardShardPlants: [.laserBean, .lightningReed, .powerLily, .lavaGuava],
                rewardCoins: 2200, rewardGems: 38,
                dialogues: [
                    DialogueLine(.crazyDave, "满月升到古堡尖顶了！用瓷砖萝卜配激光豆，在黑夜里拉出漫天彩虹电网！"),
                    DialogueLine(.penny, "突破今夜，暗黑巨龙僵尸博士的巢穴就在前方。")
                ],
                recommendedSeeds: [.twinSunflower, .laserBean, .lightningReed, .powerLily, .tileTurnip, .lavaGuava, .infiNut, .cherryBomb],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.knightZombie, count: 3), WaveSpawnEntry(.wizardZombie, count: 2, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.jesterZombie, count: 3), WaveSpawnEntry(.darkGargantuar, count: 1, plantFood: true)]),
                    WaveSpec(entries: [WaveSpawnEntry(.wizardZombie, count: 3), WaveSpawnEntry(.darkImp, count: 4, plantFood: true)]),
                    WaveSpec(flag: true, entries: [
                        WaveSpawnEntry(.darkGargantuar, count: 2, plantFood: true),
                        WaveSpawnEntry(.jesterZombie, count: 3),
                        WaveSpawnEntry(.wizardZombie, count: 3)
                    ])
                ]
            ),
            StageDefinition(
                id: "dark_ages-6", era: .darkAges, stageNumber: 6,
                title: "第 6 夜 · 终极决战！暗黑巨龙僵尸博士！",
                subtitle: "喷吐炼狱龙炎的机械暗黑巨龙降临！击碎能量墓碑收集大招，守护整个时空线的和平！",
                startingSun: 700, plankRows: allRows, minecartTracks: [], taijiTiles: [], weaponStands: [],
                powerTiles: [
                    PowerTilePlacement(col: 1, row: 1, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 2, group: .alphaGreen),
                    PowerTilePlacement(col: 1, row: 3, group: .alphaGreen)
                ],
                initialGraves: [
                    GravePlacement(col: 4, row: 0, kind: .sunRune),
                    GravePlacement(col: 4, row: 4, kind: .sunRune),
                    GravePlacement(col: 5, row: 2, kind: .plantFoodRune)
                ],
                bossID: .bossDarkDragon,
                rewardPlants: [],
                rewardShardPlants: [.laserBean, .winterMelon, .coconutCannon, .powerLily, .snapdragon, .lavaGuava],
                rewardCoins: 5000, rewardGems: 100,
                dialogues: [
                    DialogueLine(.zomboss, "吼哈哈哈！在【暗黑机械巨龙】的烈焰与大法师的绵羊魔咒面前颤抖吧，戴夫！"),
                    DialogueLine(.penny, "注意！巨龙深呼吸时即将喷吐覆盖两整行的炼狱火海，且场上有小丑出没，切忌使用实体投掷弹药硬拼，用激光与闪电全力输出！"),
                    DialogueLine(.crazyDave, "为了跨越千年的美味墨西哥玉米卷！全体植物能量豆全开——总攻！！")
                ],
                recommendedSeeds: [.twinSunflower, .laserBean, .lightningReed, .snapdragon, .powerLily, .tileTurnip, .infiNut, .cherryBomb],
                waves: [
                    WaveSpec(entries: [WaveSpawnEntry(.knightZombie, count: 2), WaveSpawnEntry(.jesterZombie, count: 2, plantFood: true)]),
                    WaveSpec(flag: true, entries: [WaveSpawnEntry(.wizardZombie, count: 2, plantFood: true), WaveSpawnEntry(.darkGargantuar, count: 1)])
                ]
            )
        ]
    }
}
