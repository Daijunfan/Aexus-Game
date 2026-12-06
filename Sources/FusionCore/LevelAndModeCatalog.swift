import Foundation

// MARK: - Complete 50-Stage & 4-Mode Level Catalog

public enum LevelCatalog {
    public static let allLevels: [LevelSpec] = adventureLevels + odysseyLevels + puzzleLevels + survivalLevels

    public static let byId: [String: LevelSpec] = {
        var map: [String: LevelSpec] = [:]
        for lvl in allLevels { map[lvl.id] = lvl }
        return map
    }()

    public static func levels(for mode: GameModeKind) -> [LevelSpec] {
        switch mode {
        case .adventure: return adventureLevels
        case .odyssey: return odysseyLevels
        case .puzzle: return puzzleLevels
        case .survival: return survivalLevels
        }
    }

    // MARK: 1. Adventure Mode (融合冒险模式 25 关：白天/黑夜/泳池/浓雾/屋顶)
    public static let adventureLevels: [LevelSpec] = {
        var list: [LevelSpec] = []

        let dayTitles: [(String, String, Int, Int, Int, [String], [String], String)] = [
            ("1-1", "初识叠种·豌豆向日葵", 250, 8, 1,
             ["peashooter", "sunflower", "wall_nut", "potato_mine", "cherry_bomb", "iron_bucket"],
             ["normal_zombie", "flag_zombie", "pea_zombie"],
             "掌握草坪实时叠种：向日葵 + 豌豆射手 ➔ 豌豆向日葵"),
            ("1-2", "赤红爆裂·樱桃射手与阳光炸弹", 250, 10, 1,
             ["peashooter", "sunflower", "cherry_bomb", "wall_nut", "potato_mine", "iron_bucket"],
             ["normal_zombie", "conehead_zombie", "pea_zombie", "cherry_shooter_zombie"],
             "解锁樱桃射手与阳光炸弹配方"),
            ("1-3", "坚壁回春·樱桃坚果与向日葵坚果", 275, 11, 2,
             ["peashooter", "sunflower", "cherry_bomb", "wall_nut", "potato_mine", "iron_bucket"],
             ["conehead_zombie", "pole_vaulter", "buckethead_zombie", "cherry_shooter_zombie"],
             "樱桃坚果吸收敌方樱桃弹反回血，击碎铁桶掉落铁桶配件"),
            ("1-4", "噬甲狂鲨·大嘴坚果与土豆坚果", 300, 12, 2,
             ["peashooter", "sunflower", "cherry_bomb", "wall_nut", "potato_mine", "chomper", "iron_bucket"],
             ["conehead_zombie", "buckethead_zombie", "newspaper_zombie", "wallnut_bucket_zombie"],
             "解锁大嘴坚果、土豆坚果与樱桃大嘴花"),
            ("1-5", "白昼总攻·四管樱桃机枪", 350, 14, 2,
             ["peashooter", "sunflower", "cherry_bomb", "wall_nut", "potato_mine", "chomper", "snow_pea", "iron_bucket", "football_helmet"],
             ["buckethead_zombie", "pole_vaulter", "cherry_shooter_zombie", "wallnut_bucket_zombie", "gatling_newspaper_zombie"],
             "进军黑夜墓碑章节")
        ]
        for (code, title, sun, waves, flags, deck, zpool, note) in dayTitles {
            list.append(LevelSpec(id: "adv_\(code)", mode: .adventure, code: code, title: title, scene: .day,
                                  initialSun: sun, totalWaves: waves, flags: flags, recommendedLoadout: deck, zombiePool: zpool, rewardNote: note))
        }

        let nightTitles: [(String, String, Int, Int, Int, Int, [String], [String], String)] = [
            ("2-1", "夜幕菌群·三叠栈小喷菇", 150, 10, 1, 4,
             ["puff_shroom", "sun_shroom", "sunflower", "peashooter", "wall_nut", "potato_mine", "ice_shroom"],
             ["normal_zombie", "conehead_zombie", "newspaper_zombie", "pea_zombie"],
             "体验同格 3 叠栈小喷菇与阳光土豆雷"),
            ("2-2", "极寒穿盾·寒冰大喷菇破铁门", 175, 11, 2, 5,
             ["puff_shroom", "sun_shroom", "fume_shroom", "ice_shroom", "wall_nut", "cherry_bomb", "iron_bucket"],
             ["conehead_zombie", "screen_door_zombie", "buckethead_zombie", "cherry_shooter_zombie"],
             "解锁寒冰大喷菇与铁桶大喷菇"),
            ("2-3", "迷幻策反·魅惑坚果与帝王菇", 200, 12, 2, 5,
             ["puff_shroom", "sun_shroom", "fume_shroom", "hypno_shroom", "wall_nut", "ice_shroom", "football_helmet"],
             ["screen_door_zombie", "football_zombie", "dancing_zombie", "wallnut_bucket_zombie"],
             "解锁魅惑坚果、魅惑大喷菇与魅惑帝王菇"),
            ("2-4", "冰火交融·双喷融化反应", 225, 14, 2, 6,
             ["sun_shroom", "fume_shroom", "ice_shroom", "jalapeno", "tall_nut", "hypno_shroom", "iron_bucket"],
             ["screen_door_zombie", "football_zombie", "gatling_newspaper_zombie", "wallnut_bucket_zombie"],
             "体验冰火双向融化与热冲击高额爆伤"),
            ("2-5", "暗夜核威·钢铁毁灭菇决战", 275, 15, 3, 6,
             ["sun_shroom", "puff_shroom", "fume_shroom", "ice_shroom", "doom_shroom", "tall_nut", "iron_bucket", "football_helmet"],
             ["football_zombie", "dancing_zombie", "football_tallnut_zombie", "gargantuar"],
             "进军六行泳池章节")
        ]
        for (code, title, sun, waves, flags, graves, deck, zpool, note) in nightTitles {
            list.append(LevelSpec(id: "adv_\(code)", mode: .adventure, code: code, title: title, scene: .night,
                                  initialSun: sun, totalWaves: waves, flags: flags, graveCount: graves, recommendedLoadout: deck, zombiePool: zpool, rewardNote: note))
        }

        let poolTitles: [(String, String, Int, Int, Int, [String], [String], String)] = [
            ("3-1", "碧波荷台·水上叠种初体验", 225, 11, 2,
             ["sunflower", "lily_pad", "peashooter", "cherry_bomb", "wall_nut", "sea_shroom", "tangle_kelp", "squash"],
             ["normal_zombie", "conehead_zombie", "snorkel_zombie", "pea_zombie"],
             "睡莲荷叶承载任意陆生融合植物"),
            ("3-2", "深海猎杀·海藻香蒲制霸泳池", 250, 12, 2,
             ["sunflower", "lily_pad", "cattail", "tangle_kelp", "ice_shroom", "tall_nut", "peashooter", "cherry_bomb"],
             ["buckethead_zombie", "snorkel_zombie", "dolphin_rider", "cherry_shooter_zombie"],
             "解锁海藻香蒲与寒冰香蒲"),
            ("3-3", "苍蓝神火·烈焰火炬三线阵", 275, 14, 2,
             ["sunflower", "lily_pad", "threepeater", "torchwood", "jalapeno", "cherry_bomb", "cattail", "tangle_kelp"],
             ["dolphin_rider", "zomboni", "wallnut_bucket_zombie"],
             "解锁烈焰火炬与樱桃火炬"),
            ("3-4", "扎胎铁阵·冰火地刺王", 300, 15, 3,
             ["sunflower", "lily_pad", "spikeweed", "ice_shroom", "jalapeno", "cattail", "tangle_kelp", "tall_nut"],
             ["zomboni", "dolphin_rider", "football_zombie", "cherry_shooter_zombie"],
             "解锁寒冰与烈焰地刺王"),
            ("3-5", "泳池总攻·水陆钢铁狂潮", 350, 16, 3,
             ["sunflower", "lily_pad", "cattail", "tangle_kelp", "peashooter", "cherry_bomb", "tall_nut", "spikeweed"],
             ["zomboni", "dolphin_rider", "football_tallnut_zombie", "gargantuar"],
             "进军浓雾泳池章节")
        ]
        for (code, title, sun, waves, flags, deck, zpool, note) in poolTitles {
            list.append(LevelSpec(id: "adv_\(code)", mode: .adventure, code: code, title: title, scene: .pool,
                                  initialSun: sun, totalWaves: waves, flags: flags, recommendedLoadout: deck, zombiePool: zpool, rewardNote: note))
        }

        let fogTitles: [(String, String, Int, Int, Int, Int, [String], [String], String)] = [
            ("4-1", "迷雾孤灯·路灯花破暗", 200, 10, 2, 5,
             ["sun_shroom", "lily_pad", "plantern", "sea_shroom", "fume_shroom", "ice_shroom", "wall_nut", "pumpkin"],
             ["conehead_zombie", "snorkel_zombie", "balloon_zombie"],
             "解锁激光南瓜配方"),
            ("4-2", "防空天网·仙人掌与三叶草", 225, 12, 2, 5,
             ["sun_shroom", "lily_pad", "plantern", "cactus", "blover", "cattail", "pumpkin", "iron_bucket"],
             ["balloon_zombie", "dolphin_rider", "pogo_zombie", "buckethead_zombie"],
             "解锁钢铁南瓜"),
            ("4-3", "星光璀璨·磁力与路灯杨桃", 250, 14, 2, 4,
             ["sun_shroom", "lily_pad", "starfruit", "magnet_shroom", "plantern", "pumpkin", "tall_nut", "blover"],
             ["pogo_zombie", "balloon_zombie", "football_zombie", "wallnut_bucket_zombie"],
             "解锁磁力杨桃与路灯杨桃"),
            ("4-4", "轨道浮游炮·激光南瓜防线", 275, 15, 3, 4,
             ["sun_shroom", "lily_pad", "starfruit", "magnet_shroom", "plantern", "pumpkin", "iron_bucket", "cattail"],
             ["balloon_zombie", "pogo_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie"],
             "解锁全套浓雾融合"),
            ("4-5", "雾海巨影·黑夜水陆决战", 325, 16, 3, 4,
             ["sun_shroom", "lily_pad", "starfruit", "magnet_shroom", "plantern", "pumpkin", "fume_shroom", "doom_shroom"],
             ["balloon_zombie", "dolphin_rider", "football_tallnut_zombie", "gargantuar"],
             "进军屋顶决战章节")
        ]
        for (code, title, sun, waves, flags, fogCol, deck, zpool, note) in fogTitles {
            list.append(LevelSpec(id: "adv_\(code)", mode: .adventure, code: code, title: title, scene: .fog,
                                  initialSun: sun, totalWaves: waves, flags: flags, fogStartCol: fogCol, recommendedLoadout: deck, zombiePool: zpool, rewardNote: note))
        }

        let roofPots: [PresetCellPlacement] = (0..<5).flatMap { r in
            (0..<4).map { c in PresetCellPlacement(row: r, col: c, carrierId: "flower_pot") }
        }
        let roofTitles: [(String, String, Int, Int, Int, [String], [String], String)] = [
            ("5-1", "屋顶花盆·太阳神卷心菜", 250, 10, 2,
             ["flower_pot", "sunflower", "cabbage_pult", "marigold", "wall_nut", "cherry_bomb", "umbrella_leaf", "kernel_pult"],
             ["conehead_zombie", "pole_vaulter", "balloon_zombie"],
             "解锁太阳神卷心菜"),
            ("5-2", "黄金天幕·保护伞反制投石", 275, 12, 2,
             ["flower_pot", "sunflower", "cabbage_pult", "marigold", "umbrella_leaf", "kernel_pult", "tall_nut", "jalapeno"],
             ["buckethead_zombie", "catapult_zombie", "pogo_zombie"],
             "解锁黄金保护伞"),
            ("5-3", "冰火重瓜·西瓜投手进化", 300, 14, 3,
             ["flower_pot", "sunflower", "melon_pult", "ice_shroom", "jalapeno", "umbrella_leaf", "tall_nut", "kernel_pult"],
             ["catapult_zombie", "football_zombie", "gatling_newspaper_zombie"],
             "解锁寒冰西瓜与烈焰西瓜"),
            ("5-4", "洲际重炮·冰核玉米加农炮", 350, 16, 3,
             ["flower_pot", "sunflower", "kernel_pult", "ice_shroom", "doom_shroom", "melon_pult", "tall_nut", "jalapeno"],
             ["catapult_zombie", "football_tallnut_zombie", "gargantuar"],
             "解锁寒冰与毁灭加农炮"),
            ("5-5", "屋顶巅峰·全究极开放迎战黑曜巨人", 600, 18, 3,
             ["flower_pot", "sunflower", "tall_nut", "ice_shroom", "jalapeno", "chomper", "cherry_bomb", "kernel_pult", "doom_shroom"],
             ["catapult_zombie", "gatling_newspaper_zombie", "gargantuar", "obsidian_gargantuar"],
             "通关冒险模式，全面开启究极旅行！")
        ]
        for (idx, (code, title, sun, waves, flags, deck, zpool, note)) in roofTitles.enumerated() {
            list.append(LevelSpec(id: "adv_\(code)", mode: .adventure, code: code, title: title, scene: .roof,
                                  initialSun: sun, totalWaves: waves, flags: flags, allowUltimatesByDefault: idx == 4,
                                  presetPlants: roofPots, recommendedLoadout: deck, zombiePool: zpool, rewardNote: note))
        }
        return list
    }()

    // MARK: 2. Ultimate Odyssey Mode (究极旅行模式 12 关 + 词条三选一)
    public static let odysseyLevels: [LevelSpec] = [
        LevelSpec(id: "ody_1", mode: .odyssey, code: "T-1", title: "旅行启程·究极樱桃战神试炼", scene: .day,
                  initialSun: 800, totalWaves: 10, flags: 2, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "wall_nut", "chomper", "cherry_bomb", "peashooter", "garlic", "tall_nut", "ice_shroom", "jalapeno"],
                  zombiePool: ["buckethead_zombie", "cherry_shooter_zombie", "wallnut_bucket_zombie", "gargantuar"],
                  rewardNote: "过关抽取究极专属词条"),
        LevelSpec(id: "ody_2", mode: .odyssey, code: "T-2", title: "不朽神盾·黑曜石高坚果铸造", scene: .day,
                  initialSun: 900, totalWaves: 12, flags: 2, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "tall_nut", "ice_shroom", "jalapeno", "potato_mine", "peashooter", "cherry_bomb", "spikeweed", "doom_shroom"],
                  zombiePool: ["zomboni", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar"],
                  rewardNote: "实测黑曜石 32000/96000 血防碾压联防"),
        LevelSpec(id: "ody_3", mode: .odyssey, code: "T-3", title: "赤红弹幕海·究极樱桃机枪", scene: .day,
                  initialSun: 1000, totalWaves: 14, flags: 3, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "peashooter", "cherry_bomb", "torchwood", "jalapeno", "tall_nut", "ice_shroom", "pumpkin", "iron_bucket"],
                  zombiePool: ["cherry_shooter_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "解锁双倍弹幕词条爽感轰炸"),
        LevelSpec(id: "ody_4", mode: .odyssey, code: "T-4", title: "极寒枪林·究极寒冰与太阳神机枪", scene: .night,
                  initialSun: 900, totalWaves: 12, flags: 2, graveCount: 5, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "puff_shroom", "peashooter", "ice_shroom", "fume_shroom", "doom_shroom", "tall_nut", "jalapeno"],
                  zombiePool: ["screen_door_zombie", "football_tallnut_zombie", "dancing_zombie", "gargantuar"],
                  rewardNote: "同格三叠究极寒冰/太阳神机枪"),
        LevelSpec(id: "ody_5", mode: .odyssey, code: "T-5", title: "深渊旋涡·究极湮灭大喷菇与毁灭机枪", scene: .night,
                  initialSun: 1000, totalWaves: 14, flags: 3, graveCount: 6, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sun_shroom", "fume_shroom", "ice_shroom", "doom_shroom", "peashooter", "tall_nut", "jalapeno", "hypno_shroom"],
                  zombiePool: ["gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "核能与极寒双重清屏"),
        LevelSpec(id: "ody_6", mode: .odyssey, code: "T-6", title: "大地獠牙·玄钢地刺王碎车阵", scene: .pool,
                  initialSun: 1000, totalWaves: 14, flags: 3, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "lily_pad", "spikeweed", "ice_shroom", "jalapeno", "cattail", "tangle_kelp", "tall_nut", "iron_bucket"],
                  zombiePool: ["zomboni", "catapult_zombie", "dolphin_rider", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "玄钢地刺王无限秒杀冰车与投石车"),
        LevelSpec(id: "ody_7", mode: .odyssey, code: "T-7", title: "核冬威慑·究极加农炮轰平泳池", scene: .pool,
                  initialSun: 1200, totalWaves: 15, flags: 3, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "lily_pad", "kernel_pult", "ice_shroom", "doom_shroom", "cattail", "tangle_kelp", "tall_nut", "jalapeno"],
                  zombiePool: ["dolphin_rider", "zomboni", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "体验双联装冰核湮灭洲际弹"),
        LevelSpec(id: "ody_8", mode: .odyssey, code: "T-8", title: "翡翠圣域·究极绿宝石与红宝石伞", scene: .pool,
                  initialSun: 1100, totalWaves: 15, flags: 3, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "lily_pad", "umbrella_leaf", "marigold", "blover", "cherry_bomb", "peashooter", "tall_nut", "ice_shroom"],
                  zombiePool: ["catapult_zombie", "balloon_zombie", "gatling_newspaper_zombie", "obsidian_gargantuar"],
                  rewardNote: "翡翠折射增伤与宝石流星雨"),
        LevelSpec(id: "ody_9", mode: .odyssey, code: "T-9", title: "群星磁轨·究极杨桃大帝破浓雾", scene: .fog,
                  initialSun: 1100, totalWaves: 15, flags: 3, fogStartCol: 4, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sun_shroom", "lily_pad", "starfruit", "magnet_shroom", "plantern", "pumpkin", "iron_bucket", "cattail", "tangle_kelp"],
                  zombiePool: ["balloon_zombie", "pogo_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "体验激光机甲南瓜与星陨大帝"),
        LevelSpec(id: "ody_10", mode: .odyssey, code: "T-10", title: "日月同辉·究极月神卷心菜屋顶圣战", scene: .roof,
                  initialSun: 1200, totalWaves: 16, flags: 3, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  presetPlants: (0..<5).flatMap { r in (0..<5).map { c in PresetCellPlacement(row: r, col: c, carrierId: "flower_pot") } },
                  recommendedLoadout: ["flower_pot", "cabbage_pult", "sunflower", "marigold", "plantern", "umbrella_leaf", "blover", "tall_nut", "ice_shroom"],
                  zombiePool: ["catapult_zombie", "balloon_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "全屏月华圣疗守护屋顶"),
        LevelSpec(id: "ody_11", mode: .odyssey, code: "T-11", title: "深渊前夜·双排黑曜石迎战巨人军团", scene: .pool,
                  initialSun: 1800, totalWaves: 18, flags: 4, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["lily_pad", "tall_nut", "ice_shroom", "jalapeno", "chomper", "cherry_bomb", "peashooter", "kernel_pult", "doom_shroom"],
                  zombiePool: ["zomboni", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "高密度巨人海压力检定"),
        LevelSpec(id: "ody_12", mode: .odyssey, code: "T-12", title: "诸神黄昏·全究极神阵决战黑曜红眼海", scene: .pool,
                  initialSun: 2600, totalWaves: 20, flags: 4, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["lily_pad", "tall_nut", "ice_shroom", "jalapeno", "chomper", "cherry_bomb", "peashooter", "kernel_pult", "doom_shroom"],
                  zombiePool: ["gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "究极旅行最高荣耀桂冠！")
    ]

    // MARK: 3. Puzzle & I, Zombie Fusion Challenges (10 关：6 残局融合解谜 + 4 我是僵尸·融合版)
    public static let puzzleLevels: [LevelSpec] = [
        LevelSpec(id: "puz_1", mode: .puzzle, subMode: .fusionRiddle, code: "P-1", title: "融合残局·以毒攻毒樱桃盾", scene: .day,
                  initialSun: 450, totalWaves: 4, flags: 1, allowUltimatesByDefault: true,
                  presetPlants: [
                      PresetCellPlacement(row: 0, col: 4, mainPlantId: "wall_nut"),
                      PresetCellPlacement(row: 1, col: 4, mainPlantId: "wall_nut"),
                      PresetCellPlacement(row: 2, col: 4, mainPlantId: "wall_nut"),
                      PresetCellPlacement(row: 3, col: 4, mainPlantId: "wall_nut"),
                      PresetCellPlacement(row: 4, col: 4, mainPlantId: "wall_nut"),
                      PresetCellPlacement(row: 1, col: 1, mainPlantId: "peashooter"),
                      PresetCellPlacement(row: 2, col: 1, mainPlantId: "peashooter"),
                      PresetCellPlacement(row: 3, col: 1, mainPlantId: "peashooter")
                  ],
                  recommendedLoadout: ["cherry_bomb", "peashooter", "wall_nut"],
                  zombiePool: ["cherry_shooter_zombie", "gatling_newspaper_zombie"],
                  rewardNote: "破局提示：将樱桃炸弹叠种到坚果墙上变成樱桃坚果，吸收敌方樱桃弹回血！"),
        LevelSpec(id: "puz_2", mode: .puzzle, subMode: .fusionRiddle, code: "P-2", title: "融合残局·手套挪移铸黑曜", scene: .day,
                  initialSun: 425, totalWaves: 5, flags: 1, allowUltimatesByDefault: true,
                  presetPlants: [
                      PresetCellPlacement(row: 2, col: 5, mainPlantId: "tall_nut"),
                      PresetCellPlacement(row: 2, col: 6, mainPlantId: "tall_nut"),
                      PresetCellPlacement(row: 2, col: 1, mainPlantId: "super_cherry_shooter"),
                      PresetCellPlacement(row: 1, col: 1, mainPlantId: "cherry_gatling")
                  ],
                  recommendedLoadout: ["ice_shroom", "jalapeno", "spikeweed"],
                  zombiePool: ["zomboni", "obsidian_gargantuar"],
                  rewardNote: "破局提示：分别合成寒冰高坚果与烈焰高坚果，再用【融合手套】拖到同格合一铸造黑曜石高坚果！"),
        LevelSpec(id: "puz_3", mode: .puzzle, subMode: .fusionRiddle, code: "P-3", title: "融合残局·战神吞天破重围", scene: .day,
                  initialSun: 500, totalWaves: 5, flags: 1, allowUltimatesByDefault: true,
                  presetPlants: [
                      PresetCellPlacement(row: 1, col: 4, mainPlantId: "chomp_nut"),
                      PresetCellPlacement(row: 2, col: 4, mainPlantId: "chompzilla"),
                      PresetCellPlacement(row: 3, col: 4, mainPlantId: "chomp_nut")
                  ],
                  recommendedLoadout: ["chomper", "cherry_bomb", "garlic"],
                  zombiePool: ["football_tallnut_zombie", "gargantuar"],
                  rewardNote: "破局提示：合成樱桃大嘴花并用融合手套叠入大嘴巨兽，唤醒究极樱桃战神！"),
        LevelSpec(id: "puz_4", mode: .puzzle, subMode: .fusionRiddle, code: "P-4", title: "融合残局·玄钢碎车封锁线", scene: .day,
                  initialSun: 600, totalWaves: 6, flags: 1, allowUltimatesByDefault: true,
                  presetPlants: [
                      PresetCellPlacement(row: 0, col: 5, mainPlantId: "spikerock"),
                      PresetCellPlacement(row: 1, col: 5, mainPlantId: "spikerock"),
                      PresetCellPlacement(row: 2, col: 5, mainPlantId: "spikerock"),
                      PresetCellPlacement(row: 3, col: 5, mainPlantId: "spikerock"),
                      PresetCellPlacement(row: 4, col: 5, mainPlantId: "spikerock")
                  ],
                  recommendedLoadout: ["ice_shroom", "jalapeno", "iron_bucket", "doom_shroom"],
                  zombiePool: ["zomboni", "catapult_zombie"],
                  rewardNote: "破局提示：用冰火或钢铁+毁灭菇锻造玄钢地刺王，粉碎连环冰车海！"),
        LevelSpec(id: "puz_5", mode: .puzzle, subMode: .fusionRiddle, code: "P-5", title: "融合残局·水路海藻香蒲猎杀", scene: .pool,
                  initialSun: 550, totalWaves: 6, flags: 1, allowUltimatesByDefault: true,
                  presetPlants: [
                      PresetCellPlacement(row: 2, col: 2, mainPlantId: "cattail"),
                      PresetCellPlacement(row: 3, col: 2, mainPlantId: "cattail"),
                      PresetCellPlacement(row: 1, col: 4, mainPlantId: "glacier_tall_nut"),
                      PresetCellPlacement(row: 4, col: 4, mainPlantId: "flame_tall_nut")
                  ],
                  recommendedLoadout: ["tangle_kelp", "ice_shroom", "jalapeno"],
                  zombiePool: ["snorkel_zombie", "dolphin_rider", "balloon_zombie", "football_tallnut_zombie"],
                  rewardNote: "破局提示：将缠绕海藻叠种在香蒲上合成海藻香蒲秒杀水路强敌！"),
        LevelSpec(id: "puz_6", mode: .puzzle, subMode: .fusionRiddle, code: "P-6", title: "融合残局·核冬双炮镇群魔", scene: .pool,
                  initialSun: 700, totalWaves: 6, flags: 1, allowUltimatesByDefault: true,
                  presetPlants: [
                      PresetCellPlacement(row: 1, col: 1, mainPlantId: "cob_cannon"),
                      PresetCellPlacement(row: 4, col: 1, mainPlantId: "cob_cannon"),
                      PresetCellPlacement(row: 2, col: 5, carrierId: "lily_pad", mainPlantId: "ultimate_obsidian_tall_nut"),
                      PresetCellPlacement(row: 3, col: 5, carrierId: "lily_pad", mainPlantId: "ultimate_obsidian_tall_nut")
                  ],
                  recommendedLoadout: ["ice_shroom", "doom_shroom", "cherry_bomb"],
                  zombiePool: ["gargantuar", "obsidian_gargantuar", "gatling_newspaper_zombie"],
                  rewardNote: "破局提示：合成寒冰加农炮与毁灭加农炮再合一为究极加农炮！"),

        // 4 I, Zombie Fusion Stages
        LevelSpec(id: "iz_1", mode: .puzzle, subMode: .iZombie, code: "IZ-1", title: "我是僵尸·初探融合防线", scene: .day,
                  initialSun: 450, totalWaves: 1, flags: 1,
                  presetPlants: [
                      PresetCellPlacement(row: 0, col: 1, mainPlantId: "pea_sunflower"),
                      PresetCellPlacement(row: 0, col: 3, mainPlantId: "sunflower"),
                      PresetCellPlacement(row: 1, col: 1, mainPlantId: "cherry_shooter"),
                      PresetCellPlacement(row: 1, col: 3, mainPlantId: "sun_nut"),
                      PresetCellPlacement(row: 2, col: 1, mainPlantId: "sunflower"),
                      PresetCellPlacement(row: 2, col: 2, mainPlantId: "potato_nut"),
                      PresetCellPlacement(row: 3, col: 1, mainPlantId: "pea_sunflower"),
                      PresetCellPlacement(row: 3, col: 3, mainPlantId: "wall_nut"),
                      PresetCellPlacement(row: 4, col: 1, mainPlantId: "sunflower"),
                      PresetCellPlacement(row: 4, col: 2, mainPlantId: "sunflower")
                  ],
                  recommendedLoadout: ["normal_zombie", "buckethead_zombie", "pole_vaulter", "football_zombie", "pea_zombie"],
                  zombiePool: [],
                  rewardNote: "我是僵尸规则：点击右侧红线后草坪投放僵尸，啃食向日葵赚取阳光，吃掉最左端全部 5 颗脑子获胜！"),
        LevelSpec(id: "iz_2", mode: .puzzle, subMode: .iZombie, code: "IZ-2", title: "我是僵尸·切勿对射樱桃盾", scene: .day,
                  initialSun: 600, totalWaves: 1, flags: 1,
                  presetPlants: [
                      PresetCellPlacement(row: 0, col: 1, mainPlantId: "twin_sunflower"),
                      PresetCellPlacement(row: 0, col: 3, mainPlantId: "cherry_nut"),
                      PresetCellPlacement(row: 1, col: 1, mainPlantId: "ice_fume_shroom"),
                      PresetCellPlacement(row: 1, col: 3, mainPlantId: "sun_nut"),
                      PresetCellPlacement(row: 2, col: 1, mainPlantId: "twin_sunflower"),
                      PresetCellPlacement(row: 2, col: 3, mainPlantId: "hypno_nut"),
                      PresetCellPlacement(row: 3, col: 1, mainPlantId: "cherry_shooter"),
                      PresetCellPlacement(row: 3, col: 3, mainPlantId: "sunflower"),
                      PresetCellPlacement(row: 4, col: 1, mainPlantId: "twin_sunflower"),
                      PresetCellPlacement(row: 4, col: 3, mainPlantId: "spikerock")
                  ],
                  recommendedLoadout: ["conehead_zombie", "football_zombie", "balloon_zombie", "cherry_shooter_zombie", "wallnut_bucket_zombie"],
                  zombiePool: [],
                  rewardNote: "战术提示：气球僵尸可无视地刺王与魅惑坚果直取后排双子向日葵！"),
        LevelSpec(id: "iz_3", mode: .puzzle, subMode: .iZombie, code: "IZ-3", title: "我是僵尸·大蒜绕过黑曜石", scene: .day,
                  initialSun: 850, totalWaves: 1, flags: 1,
                  presetPlants: [
                      PresetCellPlacement(row: 0, col: 1, mainPlantId: "twin_sunflower"),
                      PresetCellPlacement(row: 0, col: 3, mainPlantId: "garlic"),
                      PresetCellPlacement(row: 1, col: 1, mainPlantId: "super_cherry_shooter"),
                      PresetCellPlacement(row: 1, col: 3, mainPlantId: "ultimate_obsidian_tall_nut"),
                      PresetCellPlacement(row: 2, col: 1, mainPlantId: "twin_sunflower"),
                      PresetCellPlacement(row: 2, col: 2, mainPlantId: "helios_cabbage"),
                      PresetCellPlacement(row: 3, col: 1, mainPlantId: "cherry_gatling"),
                      PresetCellPlacement(row: 3, col: 3, mainPlantId: "ultimate_obsidian_tall_nut"),
                      PresetCellPlacement(row: 4, col: 1, mainPlantId: "twin_sunflower"),
                      PresetCellPlacement(row: 4, col: 3, mainPlantId: "garlic")
                  ],
                  recommendedLoadout: ["football_tallnut_zombie", "gatling_newspaper_zombie", "balloon_zombie", "gargantuar", "obsidian_gargantuar"],
                  zombiePool: [],
                  rewardNote: "战术提示：巧妙分配空军与黑曜石巨人冲垮阳光产线，夺取全部 5 颗脑子！"),
        LevelSpec(id: "iz_4", mode: .puzzle, subMode: .iZombie, code: "IZ-4", title: "我是僵尸·融合尸皇总决战", scene: .night,
                  initialSun: 1200, totalWaves: 1, flags: 1,
                  presetPlants: [
                      PresetCellPlacement(row: 0, col: 1, mainPlantId: "twin_sunflower"),
                      PresetCellPlacement(row: 0, col: 3, mainPlantId: "chompzilla"),
                      PresetCellPlacement(row: 1, col: 1, mainPlantId: "flame_fume_shroom"),
                      PresetCellPlacement(row: 1, col: 3, mainPlantId: "sun_nut"),
                      PresetCellPlacement(row: 2, col: 1, mainPlantId: "twin_sunflower"),
                      PresetCellPlacement(row: 2, col: 3, mainPlantId: "glacier_tall_nut"),
                      PresetCellPlacement(row: 3, col: 1, mainPlantId: "doom_fume_shroom"),
                      PresetCellPlacement(row: 3, col: 3, mainPlantId: "sun_nut"),
                      PresetCellPlacement(row: 4, col: 1, mainPlantId: "twin_sunflower"),
                      PresetCellPlacement(row: 4, col: 3, mainPlantId: "cherry_nut")
                  ],
                  recommendedLoadout: ["pea_zombie", "cherry_shooter_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie", "obsidian_gargantuar"],
                  zombiePool: [],
                  rewardNote: "指挥全明星融合僵尸军团碾平黑夜植物阵地！")
    ]

    // MARK: 4. Survival Mode (十旗融合挑战 & 无尽融合生存)
    public static let survivalLevels: [LevelSpec] = [
        LevelSpec(id: "surv_10flags_day", mode: .survival, code: "S-1", title: "白昼十旗·融合持久战", scene: .day,
                  initialSun: 500, totalWaves: 30, flags: 10, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "peashooter", "cherry_bomb", "tall_nut", "ice_shroom", "jalapeno", "chomper", "spikeweed", "doom_shroom"],
                  zombiePool: ["buckethead_zombie", "cherry_shooter_zombie", "wallnut_bucket_zombie", "zomboni", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "坚守十面大旗，自由构筑地面究极阵线！"),
        LevelSpec(id: "surv_10flags_pool", mode: .survival, code: "S-2", title: "泳池十旗·水陆究极防线", scene: .pool,
                  initialSun: 600, totalWaves: 30, flags: 10, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "lily_pad", "cattail", "tangle_kelp", "tall_nut", "ice_shroom", "jalapeno", "kernel_pult", "doom_shroom"],
                  zombiePool: ["snorkel_zombie", "dolphin_rider", "balloon_zombie", "zomboni", "catapult_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "水陆六行十旗大战，每数波可抽取强化词条！"),
        LevelSpec(id: "surv_endless_pool", mode: .survival, subMode: .endlessSurvival, code: "S-∞", title: "泳池无尽·无限融合生存冲榜", scene: .pool,
                  initialSun: 1000, totalWaves: 999, flags: 999, allowUltimatesByDefault: true, offersOdysseyBuffDraft: true,
                  recommendedLoadout: ["sunflower", "lily_pad", "tall_nut", "ice_shroom", "jalapeno", "chomper", "cherry_bomb", "kernel_pult", "doom_shroom"],
                  zombiePool: ["dolphin_rider", "balloon_zombie", "zomboni", "catapult_zombie", "cherry_shooter_zombie", "gatling_newspaper_zombie", "football_tallnut_zombie", "gargantuar", "obsidian_gargantuar"],
                  rewardNote: "无限旗数动态递增尸潮，记录最高突破旗数至本地荣誉榜！")
    ]
}
