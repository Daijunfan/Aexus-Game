import Foundation

public enum PlantRole: String, Codable, Sendable {
    case sunProducer
    case straightShooter
    case lobber
    case areaMelee
    case defensiveWall
    case instantExplosive
    case groundTrap
    case manualCannon
    case supportUtility
}

public struct PlantSpec: Sendable, Equatable {
    public let id: PlantID
    public let chineseName: String
    public let englishName: String
    public let unlockEra: EraID
    public let role: PlantRole
    public let sunCost: Int
    public let cooldown: Double
    public let baseHP: Double
    public let baseDamage: Double
    public let attackInterval: Double
    public let isLowProfile: Bool       // Seagulls fly over, Barrel Rollers ignore spikes
    public let isManualTap: Bool        // Coconut Cannon, Magnifying Grass, Fire Gourd
    public let plantFoodSummary: String
    public let tier5UltimateTrait: String

    public func scaledHP(tier: Int) -> Double {
        let clamped = max(1, min(5, tier))
        let mult = 1.0 + Double(clamped - 1) * 0.28
        return baseHP * mult
    }

    public func scaledDamage(tier: Int) -> Double {
        let clamped = max(1, min(5, tier))
        let mult = 1.0 + Double(clamped - 1) * 0.30
        return baseDamage * mult
    }

    public func scaledCooldown(tier: Int, noCooldown: Bool) -> Double {
        if noCooldown { return 0.0 }
        let clamped = max(1, min(5, tier))
        return cooldown * max(0.65, 1.0 - Double(clamped - 1) * 0.07)
    }

    /// PvZ 2 signature Tier 4 passive: planting has a high probability of automatically triggering Plant Food ultimate!
    public func autoPlantFoodChanceOnPlant(tier: Int) -> Double {
        switch tier {
        case 4: return 0.35
        case 5: return 0.55
        default: return 0.0
        }
    }

    public static func shardCostForNextTier(currentTier: Int) -> Int {
        switch currentTier {
        case 1: return 10
        case 2: return 20
        case 3: return 35
        case 4: return 50
        default: return 0
        }
    }

    public static func coinCostForNextTier(currentTier: Int) -> Int {
        switch currentTier {
        case 1: return 1000
        case 2: return 2500
        case 3: return 5000
        case 4: return 10000
        default: return 0
        }
    }
}

public enum PlantCatalog {
    public static let all: [PlantSpec] = [
        // Classic & Starter
        PlantSpec(
            id: .sunflower, chineseName: "向日葵", englishName: "Sunflower", unlockEra: .ancientEgypt,
            role: .sunProducer, sunCost: 50, cooldown: 5.0, baseHP: 300, baseDamage: 0, attackInterval: 11.0,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "瞬间喷涌 150 点阳光（5阶额外爆出大金阳与金币）",
            tier5UltimateTrait: "5阶每次产阳额外附带 75 点黄金大阳光"
        ),
        PlantSpec(
            id: .twinSunflower, chineseName: "双子向日葵", englishName: "Twin Sunflower", unlockEra: .ancientEgypt,
            role: .sunProducer, sunCost: 125, cooldown: 8.5, baseHP: 320, baseDamage: 0, attackInterval: 11.5,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "双头齐绽瞬间狂暴喷射 250 点阳光",
            tier5UltimateTrait: "5阶每次稳定产出三枚高纯度金色阳光"
        ),
        PlantSpec(
            id: .peashooter, chineseName: "豌豆射手", englishName: "Peashooter", unlockEra: .ancientEgypt,
            role: .straightShooter, sunCost: 100, cooldown: 5.0, baseHP: 300, baseDamage: 24, attackInterval: 1.35,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "化身重机枪手向前狂扫 60 发高射速豌豆弹幕",
            tier5UltimateTrait: "5阶普攻进化为超级巨型爆裂等离子豆"
        ),
        PlantSpec(
            id: .repeater, chineseName: "双发射手", englishName: "Repeater", unlockEra: .ancientEgypt,
            role: .straightShooter, sunCost: 200, cooldown: 5.0, baseHP: 300, baseDamage: 24, attackInterval: 1.35,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "狂扫 90 发机枪豌豆并在尾声发射一颗巨型重炮豌豆",
            tier5UltimateTrait: "5阶连射附带火焰豆与冰霜豆双属性伤害"
        ),
        PlantSpec(
            id: .snowPea, chineseName: "寒冰射手", englishName: "Snow Pea", unlockEra: .ancientEgypt,
            role: .straightShooter, sunCost: 150, cooldown: 5.0, baseHP: 300, baseDamage: 24, attackInterval: 1.35,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "铺设全行冰霜减速地毯并连射 60 发极寒冰豆熄灭一切火把",
            tier5UltimateTrait: "5阶普攻高概率发射冰锥直接冻结整格僵尸"
        ),
        PlantSpec(
            id: .wallNut, chineseName: "坚果墙", englishName: "Wall-nut", unlockEra: .ancientEgypt,
            role: .defensiveWall, sunCost: 50, cooldown: 16.0, baseHP: 4000, baseDamage: 0, attackInterval: 0,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "披挂铆钉重型铁甲，额外获得 +8000 护甲并可抵御巨人与机甲一击",
            tier5UltimateTrait: "5阶受啃食时反弹尖刺冲击波震退面前僵尸"
        ),
        PlantSpec(
            id: .tallNut, chineseName: "高坚果", englishName: "Tall-nut", unlockEra: .wildWest,
            role: .defensiveWall, sunCost: 125, cooldown: 18.0, baseHP: 8000, baseDamage: 0, attackInterval: 0,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "铸造泰坦合金巨盾，额外获得 +12000 护甲并阻拦一切飞跃与飞索",
            tier5UltimateTrait: "5阶生命低于半血自动触发一次护甲重铸"
        ),
        PlantSpec(
            id: .potatoMine, chineseName: "土豆地雷", englishName: "Potato Mine", unlockEra: .ancientEgypt,
            role: .groundTrap, sunCost: 25, cooldown: 16.0, baseHP: 300, baseDamage: 1800, attackInterval: 10.0,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "立即破土武装并向场中空投 2 颗已就绪武装土豆雷",
            tier5UltimateTrait: "5阶种下瞬间破土无需等待，爆炸范围扩大至 3×3"
        ),
        PlantSpec(
            id: .cabbagePult, chineseName: "卷心菜投手", englishName: "Cabbage-pult", unlockEra: .ancientEgypt,
            role: .lobber, sunCost: 100, cooldown: 5.0, baseHP: 300, baseDamage: 42, attackInterval: 2.7,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "向全屏每一个僵尸与墓碑精准抛射巨型重磅卷心菜轰炸",
            tier5UltimateTrait: "5阶投掷黄金巨型卷心菜造成弹跳溅射"
        ),
        // Ancient Egypt
        PlantSpec(
            id: .bloomerang, chineseName: "回旋镖射手", englishName: "Bloomerang", unlockEra: .ancientEgypt,
            role: .straightShooter, sunCost: 175, cooldown: 5.0, baseHP: 300, baseDamage: 22, attackInterval: 2.3,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "向上下左右十字四方向狂飙 40 枚穿透回旋飞镖横扫全场",
            tier5UltimateTrait: "5阶发射锋利圆盘飞轮，往返各穿透 6 个目标且无视小丑反弹"
        ),
        PlantSpec(
            id: .icebergLettuce, chineseName: "冰冻生菜", englishName: "Iceberg Lettuce", unlockEra: .ancientEgypt,
            role: .groundTrap, sunCost: 0, cooldown: 16.0, baseHP: 300, baseDamage: 0, attackInterval: 0,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "极寒寒潮席卷全屏，冰封场上所有僵尸并熄灭全部火把！",
            tier5UltimateTrait: "5阶踩踏触发 3×3 范围冰封并附带寒冰碎裂伤害"
        ),
        PlantSpec(
            id: .graveBuster, chineseName: "噬碑藤", englishName: "Grave Buster", unlockEra: .ancientEgypt,
            role: .supportUtility, sunCost: 0, cooldown: 10.0, baseHP: 350, baseDamage: 0, attackInterval: 3.5,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "瞬间吞噬当前及相邻墓碑并爆出阳光宝藏",
            tier5UltimateTrait: "5阶吞噬完毕后原地引爆藤蔓炸伤周围僵尸"
        ),
        PlantSpec(
            id: .bonkChoy, chineseName: "菜问", englishName: "Bonk Choy", unlockEra: .ancientEgypt,
            role: .areaMelee, sunCost: 150, cooldown: 5.0, baseHP: 420, baseDamage: 18, attackInterval: 0.35,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "以 3×3 极速残影升龙连拳狂轰周围全部敌人造成毁灭重创",
            tier5UltimateTrait: "5阶双向出拳每第 4 拳打出碎骨上勾拳击退僵尸"
        ),
        // Pirate Seas
        PlantSpec(
            id: .kernelPult, chineseName: "玉米投手", englishName: "Kernel-pult", unlockEra: .pirateSeas,
            role: .lobber, sunCost: 100, cooldown: 5.0, baseHP: 300, baseDamage: 24, attackInterval: 2.7,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "向全屏所有敌人倾泻滚烫黄油雨，定身眩晕并秒杀全部海鸥僵尸！",
            tier5UltimateTrait: "5阶大幅提升黄油定身率（60%），黄油爆炸造成范围溅射"
        ),
        PlantSpec(
            id: .snapdragon, chineseName: "火龙草", englishName: "Snapdragon", unlockEra: .pirateSeas,
            role: .areaMelee, sunCost: 150, cooldown: 5.0, baseHP: 380, baseDamage: 34, attackInterval: 1.7,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "腾空跃起向身前 3×3 区域喷吐毁天灭地龙息火海（无视护盾与小丑）",
            tier5UltimateTrait: "5阶进化紫蓝冥火龙息，伤害翻倍并灼烧地面"
        ),
        PlantSpec(
            id: .spikeweed, chineseName: "地刺", englishName: "Spikeweed", unlockEra: .pirateSeas,
            role: .groundTrap, sunCost: 100, cooldown: 5.0, baseHP: 300, baseDamage: 14, attackInterval: 0.55,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "全行地面凸起滚动锯齿地刺，将整行僵尸强行拖拽聚拢至身前绞杀（扎爆滚桶与钢琴）",
            tier5UltimateTrait: "5阶附加流血减速并能承受 2 次巨人重砸"
        ),
        PlantSpec(
            id: .spikerock, chineseName: "钢地刺", englishName: "Spikerock", unlockEra: .pirateSeas,
            role: .groundTrap, sunCost: 250, cooldown: 8.0, baseHP: 900, baseDamage: 28, attackInterval: 0.5,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "全行金刚钻刺轮狂卷，拉回整行敌人并造成巨额撕裂伤害",
            tier5UltimateTrait: "5阶自动修复受损尖刺，瞬间扎碎任何滚桶、钢琴与机甲履带"
        ),
        PlantSpec(
            id: .springBean, chineseName: "弹簧豆", englishName: "Spring Bean", unlockEra: .pirateSeas,
            role: .groundTrap, sunCost: 50, cooldown: 14.0, baseHP: 320, baseDamage: 0, attackInterval: 6.5,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "重踏甲板震飞全屏所有僵尸向后弹跳（海盗港湾无甲板海域全部落水秒杀！）",
            tier5UltimateTrait: "5阶弹飞距离翻倍且仅需 1.5 秒短暂打盹即可连续弹射"
        ),
        PlantSpec(
            id: .coconutCannon, chineseName: "椰子加农炮", englishName: "Coconut Cannon", unlockEra: .pirateSeas,
            role: .manualCannon, sunCost: 400, cooldown: 8.0, baseHP: 450, baseDamage: 900, attackInterval: 9.0,
            isLowProfile: false, isManualTap: true,
            plantFoodSummary: "发射一颗超巨型重装椰子炮弹，将整行所有僵尸一路推至最右侧引爆巨额范围伤害",
            tier5UltimateTrait: "5阶装填时间减半，点击或自动侦测密集敌群连发子母椰炮"
        ),
        PlantSpec(
            id: .threepeater, chineseName: "三线射手", englishName: "Threepeater", unlockEra: .pirateSeas,
            role: .straightShooter, sunCost: 300, cooldown: 5.0, baseHP: 320, baseDamage: 24, attackInterval: 1.35,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "三头狂扇形扫射覆盖全屏广角的密集豌豆风暴",
            tier5UltimateTrait: "5阶每轮齐射各行连发 2 颗强化穿透豌豆"
        ),
        PlantSpec(
            id: .cherryBomb, chineseName: "樱桃炸弹", englishName: "Cherry Bomb", unlockEra: .pirateSeas,
            role: .instantExplosive, sunCost: 150, cooldown: 28.0, baseHP: 300, baseDamage: 2000, attackInterval: 0.45,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "引爆 3×3 毁灭爆轰并分裂额外樱桃小炸弹二次轰炸",
            tier5UltimateTrait: "5阶爆炸后额外在周围散落 4 颗高爆小樱桃"
        ),
        // Wild West
        PlantSpec(
            id: .splitPea, chineseName: "双向射手", englishName: "Split Pea", unlockEra: .wildWest,
            role: .straightShooter, sunCost: 125, cooldown: 5.0, baseHP: 300, baseDamage: 24, attackInterval: 1.35,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "前后双头同时爆发机枪弹幕，后方额外轰出巨型豌豆秒杀绕后淘金僵尸",
            tier5UltimateTrait: "5阶前后双向均升级为三连发高速重弹"
        ),
        PlantSpec(
            id: .chiliBean, chineseName: "巴豆", englishName: "Chili Bean", unlockEra: .wildWest,
            role: .groundTrap, sunCost: 50, cooldown: 16.0, baseHP: 260, baseDamage: 2200, attackInterval: 0,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "向场上空投分身出 3 颗额外巴豆封锁多条战线",
            tier5UltimateTrait: "5阶被啃食瞬间毒气爆发，直接毒晕并重创身后整行僵尸"
        ),
        PlantSpec(
            id: .lightningReed, chineseName: "闪电芦苇", englishName: "Lightning Reed", unlockEra: .wildWest,
            role: .straightShooter, sunCost: 125, cooldown: 5.0, baseHP: 300, baseDamage: 16, attackInterval: 1.4,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "召唤一片持续游走的雷暴乌云，精准追击电焦全屏僵尸（天克僵尸鸡与小丑！）",
            tier5UltimateTrait: "5阶连锁闪电跳弹上限增至 8 个目标并附带麻痹定身"
        ),
        PlantSpec(
            id: .melonPult, chineseName: "西瓜投手", englishName: "Melon-pult", unlockEra: .wildWest,
            role: .lobber, sunCost: 325, cooldown: 6.0, baseHP: 320, baseDamage: 85, attackInterval: 2.8,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "化身重型迫击炮向全屏轰炸 24 颗高爆巨型西瓜雨",
            tier5UltimateTrait: "5阶投掷爆裂黄金甜瓜，3×3 溅射伤害翻倍"
        ),
        PlantSpec(
            id: .winterMelon, chineseName: "冰西瓜", englishName: "Winter Melon", unlockEra: .wildWest,
            role: .lobber, sunCost: 500, cooldown: 7.5, baseHP: 350, baseDamage: 90, attackInterval: 2.8,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "全屏倾泻极寒冰西瓜暴雪，重创并群体减速熄灭全场火源！",
            tier5UltimateTrait: "5阶落点直接冻结中心目标并形成极寒减速领域"
        ),
        PlantSpec(
            id: .jalapeno, chineseName: "火爆辣椒", englishName: "Jalapeno", unlockEra: .wildWest,
            role: .instantExplosive, sunCost: 125, cooldown: 28.0, baseHP: 300, baseDamage: 1900, attackInterval: 0.45,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "焚尽整行与纵向十字交叉烈焰",
            tier5UltimateTrait: "5阶同时引燃上下相邻三整行烈焰火海"
        ),
        PlantSpec(
            id: .torchwood, chineseName: "火炬树桩", englishName: "Torchwood", unlockEra: .wildWest,
            role: .defensiveWall, sunCost: 175, cooldown: 6.0, baseHP: 1400, baseDamage: 0, attackInterval: 0,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "树冠燃起永久幽蓝等离子圣火，经过的所有豌豆全部进化为 3 倍伤害紫蓝火球！",
            tier5UltimateTrait: "5阶天生自带幽蓝圣火且近战灼烧面前啃食的僵尸"
        ),
        // Kongfu World
        PlantSpec(
            id: .resistantRadish, chineseName: "白萝卜", englishName: "Resistant Radish", unlockEra: .kongfuWorld,
            role: .defensiveWall, sunCost: 100, cooldown: 12.0, baseHP: 3400, baseDamage: 0, attackInterval: 0,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "练成金钟罩铁布衫满血恢复并张开护体罡气，彻底免疫气功吸扯与黑洞",
            tier5UltimateTrait: "5阶定海神针庇护整行植物免疫移位并反弹近战伤害"
        ),
        PlantSpec(
            id: .fireGourd, chineseName: "火葫芦", englishName: "Fire Gourd", unlockEra: .kongfuWorld,
            role: .manualCannon, sunCost: 200, cooldown: 7.5, baseHP: 360, baseDamage: 480, attackInterval: 7.5,
            isLowProfile: false, isManualTap: true,
            plantFoodSummary: "拔开葫芦塞喷射贯通整行的三昧真火巨龙焚烧一切敌人与兵器架",
            tier5UltimateTrait: "5阶蓄火极快，点击或自动侦测身前 5 格持续喷吐真火"
        ),
        PlantSpec(
            id: .heavenlyPeach, chineseName: "仙桃", englishName: "Heavenly Peach", unlockEra: .kongfuWorld,
            role: .supportUtility, sunCost: 125, cooldown: 10.0, baseHP: 340, baseDamage: 0, attackInterval: 3.2,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "绽放瑶池金光瞬间回满 3×3 友方植物生命并赋予金光护盾",
            tier5UltimateTrait: "5阶治疗范围扩展至 5×5 并净化绵羊变形状态"
        ),
        PlantSpec(
            id: .bambooShoot, chineseName: "竹笋", englishName: "Bamboo Shoot", unlockEra: .kongfuWorld,
            role: .areaMelee, sunCost: 175, cooldown: 6.5, baseHP: 320, baseDamage: 32, attackInterval: 1.5,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "地底竹林破土突刺将整行僵尸顶飞击退并扎碎护甲",
            tier5UltimateTrait: "5阶破土尖刺往返穿刺 4 格并无视啃食"
        ),
        // Far Future
        PlantSpec(
            id: .laserBean, chineseName: "激光豆", englishName: "Laser Bean", unlockEra: .farFuture,
            role: .straightShooter, sunCost: 200, cooldown: 5.0, baseHP: 300, baseDamage: 42, attackInterval: 2.5,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "双眼凝聚毁灭死光，喷射贯穿整行一切护盾与巨人的超粗蓝白等离子激光炮（达 2600 伤害）",
            tier5UltimateTrait: "5阶普攻进化彩虹裂变激光，无视电磁盾与小丑反弹并留下灼热电离轨迹"
        ),
        PlantSpec(
            id: .citron, chineseName: "充能柚子", englishName: "Citron", unlockEra: .farFuture,
            role: .straightShooter, sunCost: 350, cooldown: 6.0, baseHP: 340, baseDamage: 800, attackInterval: 6.8,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "发射一颗超巨型雷霆电浆球一路撞飞整行所有普通与机甲僵尸，仅遇巨人引爆巨伤",
            tier5UltimateTrait: "5阶充能速度加快 45%，普攻等离子球附带连锁电磁爆炸"
        ),
        PlantSpec(
            id: .emPeach, chineseName: "脉冲黄桃", englishName: "E.M.Peach", unlockEra: .farFuture,
            role: .instantExplosive, sunCost: 25, cooldown: 18.0, baseHP: 260, baseDamage: 80, attackInterval: 0.35,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "释放全屏超强电磁脉冲，长时间瘫痪所有机甲僵尸、电磁护盾与明日僵尸博士！",
            tier5UltimateTrait: "5阶脉冲范围覆盖全屏并对机械单位额外造成过载短路巨额伤害"
        ),
        PlantSpec(
            id: .infiNut, chineseName: "全息坚果", englishName: "Infi-nut", unlockEra: .farFuture,
            role: .defensiveWall, sunCost: 75, cooldown: 12.0, baseHP: 2000, baseDamage: 0, attackInterval: 0,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "在所在列架设纵贯全部 5 行的 10000HP 蔚蓝全息能量屏障，阻挡一切推进与飞索！",
            tier5UltimateTrait: "5阶被啃空后仅需 4 秒即可从全息投影仪满血重生"
        ),
        PlantSpec(
            id: .powerLily, chineseName: "能量花", englishName: "Power Lily", unlockEra: .farFuture,
            role: .supportUtility, sunCost: 175, cooldown: 32.0, baseHP: 260, baseDamage: 0, attackInterval: 0.6,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "绽放奇异绿光立即凭空凝结产出一颗珍贵的能量豆（Plant Food）！",
            tier5UltimateTrait: "5阶每次绽放有 50% 概率直接连爆 2 颗能量豆并返还 50 阳光"
        ),
        PlantSpec(
            id: .tileTurnip, chineseName: "瓷砖萝卜", englishName: "Tile Turnip", unlockEra: .farFuture,
            role: .supportUtility, sunCost: 150, cooldown: 10.0, baseHP: 260, baseDamage: 0, attackInterval: 0.3,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "在脚下永久烙印一块绿色 α 联动能量瓷砖，实现全屏同色大招同步齐射！",
            tier5UltimateTrait: "5阶固定低阳光消耗并在周围随机额外点亮一块联动能量瓷砖"
        ),
        PlantSpec(
            id: .magnifyingGrass, chineseName: "棱镜草", englishName: "Magnifying Grass", unlockEra: .farFuture,
            role: .manualCannon, sunCost: 50, cooldown: 5.0, baseHP: 300, baseDamage: 560, attackInterval: 1.0,
            isLowProfile: false, isManualTap: true,
            plantFoodSummary: "汇聚全场向日葵光能，持续扫射毁天灭地的七彩棱镜聚焦光束！",
            tier5UltimateTrait: "5阶点击仅耗 25 阳光即可瞬发折射三目标的高能彩虹光束"
        ),
        // Dark Ages & Volcanic Special
        PlantSpec(
            id: .sunBean, chineseName: "阳光豆", englishName: "Sun Bean", unlockEra: .darkAges,
            role: .groundTrap, sunCost: 50, cooldown: 14.0, baseHP: 260, baseDamage: 0, attackInterval: 0,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "啃食它的僵尸瞬间从体内爆裂化为灰烬并喷涌 300 点璀璨阳光！",
            tier5UltimateTrait: "5阶感染僵尸后每承受伤害爆出双倍阳光，最高回馈 500 阳光"
        ),
        PlantSpec(
            id: .puffShroom, chineseName: "小喷菇", englishName: "Puff-shroom", unlockEra: .darkAges,
            role: .straightShooter, sunCost: 0, cooldown: 5.0, baseHP: 200, baseDamage: 20, attackInterval: 1.3,
            isLowProfile: true, isManualTap: false,
            plantFoodSummary: "共鸣全场所有小喷菇瞬间刷新寿命并集体狂喷 30 发孢子弹幕！",
            tier5UltimateTrait: "5阶取消寿命衰减永久存活，孢子射程延伸至整行"
        ),
        PlantSpec(
            id: .lavaGuava, chineseName: "岩浆番石榴", englishName: "Lava Guava", unlockEra: .darkAges,
            role: .instantExplosive, sunCost: 75, cooldown: 14.0, baseHP: 300, baseDamage: 950, attackInterval: 0.5,
            isLowProfile: false, isManualTap: false,
            plantFoodSummary: "撕裂大地制造贯通前方的沸腾熔岩裂谷，持续焚烧整行所有僵尸与冰块",
            tier5UltimateTrait: "5阶火山喷发覆盖 3×3 并留下长达 16 秒的高伤沸腾岩浆池"
        )
    ]

    public static let byID: [PlantID: PlantSpec] = {
        Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    }()

    public static func spec(for id: PlantID) -> PlantSpec {
        byID[id]!
    }
}
