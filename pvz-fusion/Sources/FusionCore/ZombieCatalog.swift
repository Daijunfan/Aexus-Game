import Foundation

public enum ZombieCatalog {
    public static let allZombies: [ZombieSpec] = [
        ZombieSpec(id: "normal_zombie", name: "普通僵尸", englishName: "Zombie", baseHP: 270, speedTilesPerSec: 0.24, biteDPS: 100, iZombieSunCost: 50,
                   summary: "成群出没的基础花园僵尸。"),
        ZombieSpec(id: "flag_zombie", name: "旗帜僵尸", englishName: "Flag Zombie", baseHP: 270, speedTilesPerSec: 0.30, biteDPS: 100, iZombieSunCost: 50,
                   summary: "高举脑子红旗引领大波尸潮冲锋。"),
        ZombieSpec(id: "conehead_zombie", name: "路障僵尸", englishName: "Conehead Zombie", baseHP: 270, armorHP: 370, speedTilesPerSec: 0.24, biteDPS: 100, iZombieSunCost: 75,
                   summary: "头顶橙色塑料路障，耐久度翻倍。"),
        ZombieSpec(id: "pole_vaulter", name: "撑杆跳僵尸", englishName: "Pole Vaulting Zombie", baseHP: 500, speedTilesPerSec: 0.42, biteDPS: 100, iZombieSunCost: 75, canVault: true,
                   summary: "高速助跑撑杆跃过第一株低矮植物（被高坚果与黑曜石拦截）。"),
        ZombieSpec(id: "buckethead_zombie", name: "铁桶僵尸", englishName: "Buckethead Zombie", baseHP: 270, armorHP: 1100, speedTilesPerSec: 0.24, biteDPS: 100, iZombieSunCost: 125, armorDrop: .ironBucket,
                   summary: "头戴精钢铁桶重甲，破甲或阵亡掉落【铁桶配件】供植物叠种融合！"),
        ZombieSpec(id: "newspaper_zombie", name: "读报僵尸", englishName: "Newspaper Zombie", baseHP: 270, armorHP: 250, speedTilesPerSec: 0.24, biteDPS: 140, iZombieSunCost: 100,
                   summary: "报纸被打碎后陷入暴怒加速狂奔。"),
        ZombieSpec(id: "screen_door_zombie", name: "铁栅门僵尸", englishName: "Screen Door Zombie", baseHP: 270, armorHP: 1100, speedTilesPerSec: 0.24, biteDPS: 100, iZombieSunCost: 100, armorDrop: .ironBucket,
                   summary: "铁栅门阻挡正面平射豌豆，惧怕大喷菇穿透、抛投植物与磁力菇吸铁。"),
        ZombieSpec(id: "football_zombie", name: "橄榄球僵尸", englishName: "Football Zombie", baseHP: 270, armorHP: 1400, speedTilesPerSec: 0.44, biteDPS: 140, iZombieSunCost: 175, armorDrop: .footballHelmet,
                   summary: "极速冲刺的重甲健将，破甲或击败掉落【橄榄球头盔】供植物叠种融合！"),
        ZombieSpec(id: "dancing_zombie", name: "舞王僵尸", englishName: "Dancing Zombie", baseHP: 500, speedTilesPerSec: 0.28, biteDPS: 100, iZombieSunCost: 150,
                   summary: "迈着太空步率领尸潮推进的舞台焦点。"),
        ZombieSpec(id: "snorkel_zombie", name: "潜水僵尸", englishName: "Snorkel Zombie", baseHP: 360, speedTilesPerSec: 0.26, biteDPS: 110, iZombieSunCost: 100, isAquatic: true,
                   summary: "泳池水路潜行突进，惧怕缠绕海藻与海藻香蒲秒杀。"),
        ZombieSpec(id: "zomboni", name: "冰车僵尸", englishName: "Zomboni", baseHP: 1350, speedTilesPerSec: 0.22, biteDPS: 1800, iZombieSunCost: 175, isVehicle: true,
                   summary: "直接碾压普通植物，惧怕地刺系扎胎与黑曜石防碾压巨盾。"),
        ZombieSpec(id: "dolphin_rider", name: "海豚骑士僵尸", englishName: "Dolphin Rider Zombie", baseHP: 500, speedTilesPerSec: 0.45, biteDPS: 110, iZombieSunCost: 125, isAquatic: true, canVault: true,
                   summary: "骑乘海豚跃过水路第一道防线，被高坚果与黑曜石高坚果拦截。"),
        ZombieSpec(id: "balloon_zombie", name: "气球僵尸", englishName: "Balloon Zombie", baseHP: 320, speedTilesPerSec: 0.34, biteDPS: 100, iZombieSunCost: 150, isFlying: true,
                   summary: "悬浮空中无视地面植物与地面辐射，需三叶草、香蒲、杨桃或究极高墙拦截。"),
        ZombieSpec(id: "pogo_zombie", name: "跳跳僵尸", englishName: "Pogo Zombie", baseHP: 500, armorHP: 300, speedTilesPerSec: 0.36, biteDPS: 110, iZombieSunCost: 150, canVault: true, armorDrop: .ironBucket,
                   summary: "弹跳越过低矮防线，被高坚果拦截或被磁力菇夺走弹跳杆。"),
        ZombieSpec(id: "catapult_zombie", name: "投石车僵尸", englishName: "Catapult Zombie", baseHP: 850, speedTilesPerSec: 0.20, biteDPS: 1600, iZombieSunCost: 175, isVehicle: true, rangedDamage: 75, rangedInterval: 2.4,
                   summary: "远距离抛射篮球轰击植物并碾压防线，被保护伞弹开与地刺王扎爆。"),
        ZombieSpec(id: "gargantuar", name: "白眼巨人僵尸", englishName: "Gargantuar", baseHP: 3000, speedTilesPerSec: 0.19, biteDPS: 1800, iZombieSunCost: 300, isGiant: true,
                   summary: "3000 HP 重锤巨怪，挥锤碾压普通植物，半血向后排投掷小鬼僵尸！"),
        ZombieSpec(id: "imp", name: "小鬼僵尸", englishName: "Imp", baseHP: 200, speedTilesPerSec: 0.42, biteDPS: 90, iZombieSunCost: 50,
                   summary: "被巨人投掷突袭后排防线的敏捷小鬼。"),
        // 6 Iconic PvZ Fusion Zombies
        ZombieSpec(id: "pea_zombie", name: "豌豆射手僵尸", englishName: "Peashooter Zombie", baseHP: 360, speedTilesPerSec: 0.24, biteDPS: 100, iZombieSunCost: 100, isFusionZombie: true, rangedDamage: 20, rangedInterval: 1.5, rangedElement: .normal,
                   summary: "【融合僵尸】头顶豌豆射手，边推进边向前排植物发射豌豆子弹！"),
        ZombieSpec(id: "cherry_shooter_zombie", name: "樱桃射手僵尸", englishName: "Cherry-Shooter Zombie", baseHP: 520, speedTilesPerSec: 0.24, biteDPS: 110, iZombieSunCost: 150, isFusionZombie: true, rangedDamage: 60, rangedInterval: 1.6, rangedElement: .cherry,
                   summary: "【融合僵尸】持续发射爆裂樱桃弹（樱桃坚果与樱桃战神可吸收樱桃弹反回血）！"),
        ZombieSpec(id: "wallnut_bucket_zombie", name: "铁桶坚果僵尸", englishName: "Bucket-Nut Zombie", baseHP: 600, armorHP: 2200, speedTilesPerSec: 0.21, biteDPS: 110, iZombieSunCost: 175, isFusionZombie: true, armorDrop: .ironBucket,
                   summary: "【重甲融合僵尸】身披铁桶与坚果墙双重重甲（2800 总耐久），破甲必掉铁桶配件！"),
        ZombieSpec(id: "gatling_newspaper_zombie", name: "樱桃机枪读报僵尸", englishName: "Gatling Cherry Newspaper", baseHP: 680, armorHP: 520, speedTilesPerSec: 0.25, biteDPS: 180, iZombieSunCost: 225, isFusionZombie: true, rangedDamage: 55, rangedInterval: 0.95, rangedElement: .cherry,
                   summary: "【高危融合僵尸】报纸破碎瞬间红温狂飙，高速倾泻樱桃爆裂弹幕！"),
        ZombieSpec(id: "football_tallnut_zombie", name: "黑橄榄球高坚果僵尸", englishName: "Giga Football Tall-nut", baseHP: 1200, armorHP: 3200, speedTilesPerSec: 0.40, biteDPS: 220, iZombieSunCost: 275, isFusionZombie: true, armorDrop: .footballHelmet,
                   summary: "【精英融合僵尸】4400 总耐久极速冲锋重装战神，击败必掉橄榄球头盔配件！"),
        ZombieSpec(id: "obsidian_gargantuar", name: "黑曜石红眼巨人僵尸", englishName: "Obsidian Giga-Gargantuar", baseHP: 9000, armorHP: 3000, speedTilesPerSec: 0.22, biteDPS: 2400, iZombieSunCost: 450, isFusionZombie: true, isGiant: true, singleHitDamageCap: 1200, armorDrop: .footballHelmet,
                   summary: "【终局融合首领】12,000 总耐久黑曜红眼魔神！自带单次承伤减免（非灰烬核爆封顶1200）与半血空投小鬼，唯有究极植物神阵可敌！")
    ]

    public static let byId: [String: ZombieSpec] = {
        var map: [String: ZombieSpec] = [:]
        for z in allZombies { map[z.id] = z }
        return map
    }()

    public static func spec(_ id: String) -> ZombieSpec? {
        byId[id]
    }
}
