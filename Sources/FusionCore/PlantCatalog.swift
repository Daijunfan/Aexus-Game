import Foundation

public enum PlantCatalog {
    public static let allPlants: [PlantSpec] = basePlants + catalystItems + tier1And2Fusions + ultimateFusions

    public static let byId: [String: PlantSpec] = {
        var dict: [String: PlantSpec] = [:]
        for p in allPlants {
            dict[p.id] = p
        }
        return dict
    }()

    public static var fusionAndUltimateCount: Int {
        allPlants.filter { $0.tier == .tier1 || $0.tier == .tier2 || $0.tier == .ultimate }.count
    }

    // MARK: - 37 Base Plants
    public static let basePlants: [PlantSpec] = [
        PlantSpec(
            id: "peashooter", nameCN: "豌豆射手", nameEN: "Peashooter", tier: .base, sunCost: 100, cooldown: 7.5, maxHP: 300,
            attackPattern: .singleStraight, projectile: .pea, damage: 20, attackInterval: 1.4,
            summaryCN: "发射豌豆攻击前方僵尸，可与向日葵、樱桃、坚果、小喷菇、铁桶等自由叠种融合。",
            loreCN: "作为草坪融合体系的万用基石，每一株豌豆射手都梦想进化成毁天灭地的樱桃机枪。"
        ),
        PlantSpec(
            id: "sunflower", nameCN: "向日葵", nameEN: "Sunflower", tier: .base, sunCost: 50, cooldown: 7.5, maxHP: 300,
            sunProduction: 25, sunInterval: 24.0,
            summaryCN: "每24秒生产25点阳光，叠种到攻击或防御植物上可赋予光合产阳光能力。",
            loreCN: "向日葵用温暖的光合基因点亮整片融合草坪。"
        ),
        PlantSpec(
            id: "cherry_bomb", nameCN: "樱桃炸弹", nameEN: "Cherry Bomb", tier: .base, sunCost: 150, cooldown: 35.0, maxHP: 300,
            placement: .instantOrCatalyst, damage: 1800, splashRadiusTiles: 1.5,
            summaryCN: "空地种下直接引爆3×3范围1800灰烬伤害；叠种到射手、坚果、大嘴花上触发樱桃系狂暴进化！",
            loreCN: "爆脾气的樱桃兄弟一旦融入其他植物体内，连僵尸的钢盔都会被炸飞。"
        ),
        PlantSpec(
            id: "wall_nut", nameCN: "坚果墙", nameEN: "Wall-nut", tier: .base, sunCost: 50, cooldown: 22.0, maxHP: 4000,
            summaryCN: "4000生命前排护盾，可双叠进化高坚果，或融入向日葵、樱桃、土豆雷、魅惑菇、铁桶。",
            loreCN: "坚果墙最喜欢和伙伴们叠在一起——越叠越硬！"
        ),
        PlantSpec(
            id: "potato_mine", nameCN: "土豆雷", nameEN: "Potato Mine", tier: .base, sunCost: 25, cooldown: 20.0, maxHP: 300,
            damage: 1800, splashRadiusTiles: 0.8, deathExplosionDamage: 1800,
            summaryCN: "低耗高爆地雷，可融入坚果、向日葵或黑曜石高坚果形成反甲爆破防线。",
            loreCN: "别看它平时埋在土里不吭声，一旦融合进坚果壳里就能连环引爆。"
        ),
        PlantSpec(
            id: "chomper", nameCN: "大嘴花", nameEN: "Chomper", tier: .base, sunCost: 150, cooldown: 7.5, maxHP: 600,
            attackPattern: .chomperMelee, damage: 900, attackInterval: 3.2, rangeTiles: 1.6,
            summaryCN: "近战撕咬吞噬前方僵尸，是通往大嘴坚果、樱桃大嘴花与【究极樱桃战神】的核心底材。",
            loreCN: "胃口极佳的大嘴花连融合僵尸手里的钢盔都想尝两口。"
        ),
        PlantSpec(
            id: "snow_pea", nameCN: "寒冰射手", nameEN: "Snow Pea", tier: .base, sunCost: 175, cooldown: 7.5, maxHP: 300,
            attackPattern: .singleStraight, projectile: .snowPea, damage: 20, attackInterval: 1.4, chillSeconds: 4.0,
            summaryCN: "发射寒冰豌豆造成伤害并减速50%，可融合寒冰机枪射手或寒冰大喷菇。",
            loreCN: "冷静沉着的寒冰射手掌握着极寒融合的初级奥秘。"
        ),
        PlantSpec(
            id: "puff_shroom", nameCN: "小喷菇", nameEN: "Puff-shroom", tier: .base, sunCost: 0, cooldown: 7.5, maxHP: 300,
            attackPattern: .singleStraight, projectile: .fumePurple, damage: 20, attackInterval: 1.4, rangeTiles: 3.5,
            summaryCN: "0阳光消耗短程射手，可叠种机枪射手与寒冰菇直通【究极寒冰机枪】！",
            loreCN: "免费的才是最强的——当小喷菇戴上机枪钢盔，巨人也要退避三舍。"
        ),
        PlantSpec(
            id: "sun_shroom", nameCN: "阳光菇", nameEN: "Sun-shroom", tier: .base, sunCost: 25, cooldown: 7.5, maxHP: 300,
            sunProduction: 25, sunInterval: 22.0,
            summaryCN: "黑夜高性价比产阳光菌类，可与小喷菇、大喷菇、向日葵叠种强化经济。",
            loreCN: "夜色越深，阳光菇体内的荧光能量就越充沛。"
        ),
        PlantSpec(
            id: "fume_shroom", nameCN: "大喷菇", nameEN: "Fume-shroom", tier: .base, sunCost: 75, cooldown: 7.5, maxHP: 300,
            attackPattern: .fumePierce, projectile: .fumePurple, damage: 25, attackInterval: 1.5, rangeTiles: 4.5,
            summaryCN: "喷射穿透铁栅门的4.5格气浪，可与寒冰菇、火爆辣椒、魅惑菇、毁灭菇、铁桶深度融合。",
            loreCN: "穿透一切护盾的气流，一旦注入冰火毁灭之力便无可阻挡。"
        ),
        PlantSpec(
            id: "hypno_shroom", nameCN: "魅惑菇", nameEN: "Hypno-shroom", tier: .base, sunCost: 75, cooldown: 22.0, maxHP: 300,
            hypnotizeOnBite: true,
            summaryCN: "令啃食它的僵尸倒戈反推整行！双叠进化魅惑帝王菇，或融合魅惑坚果与魅惑大喷菇。",
            loreCN: "僵尸不是我们的敌人，只是还没吃下魅惑菇的朋友。"
        ),
        PlantSpec(
            id: "scaredy_shroom", nameCN: "胆小菇", nameEN: "Scaredy-shroom", tier: .base, sunCost: 25, cooldown: 7.5, maxHP: 300,
            attackPattern: .singleStraight, projectile: .fumePurple, damage: 20, attackInterval: 1.35,
            summaryCN: "25阳光超远射程菌类射手，可与向日葵、大喷菇、毁灭菇融合。",
            loreCN: "只要把毁灭菇的力量借给胆小菇，它就再也不怕任何僵尸靠近了。"
        ),
        PlantSpec(
            id: "ice_shroom", nameCN: "寒冰菇", nameEN: "Ice-shroom", tier: .base, sunCost: 75, cooldown: 35.0, maxHP: 300,
            placement: .instantOrCatalyst, damage: 20, chillSeconds: 6.0,
            summaryCN: "空地种下冰封全屏僵尸；叠种高坚果、大喷菇、香蒲、地刺王、加农炮触发极寒进化并全屏冻结！",
            loreCN: "一片冰心在玉壶，瞬间凝结整座庭院的时空。"
        ),
        PlantSpec(
            id: "doom_shroom", nameCN: "毁灭菇", nameEN: "Doom-shroom", tier: .base, sunCost: 125, cooldown: 40.0, maxHP: 300,
            placement: .instantOrCatalyst, damage: 1800, splashRadiusTiles: 2.5,
            summaryCN: "空地引爆5×5毁灭核爆；叠种机枪射手、大喷菇、加农炮、铁桶解锁禁忌毁灭武装！",
            loreCN: "禁忌的暗影核能，唯有最强悍的植物躯体才能驾驭而不留弹坑。"
        ),
        PlantSpec(
            id: "lily_pad", nameCN: "睡莲荷叶", nameEN: "Lily Pad", tier: .base, sunCost: 25, cooldown: 7.5, maxHP: 300,
            placement: .lilyPadCarrier,
            summaryCN: "泳池水路承载底座，可在上方种植陆地植物并继续叠种融合，或进化为香蒲！",
            loreCN: "稳稳托起整座水上融合堡垒的碧绿莲叶。"
        ),
        PlantSpec(
            id: "squash", nameCN: "窝瓜", nameEN: "Squash", tier: .base, sunCost: 50, cooldown: 22.0, maxHP: 400,
            damage: 1800, splashRadiusTiles: 0.7, deathExplosionDamage: 1800,
            summaryCN: "重锤压扁靠近的僵尸群，与火炬树桩融合可打造大名鼎鼎的【窝瓜火炬】！",
            loreCN: "看到僵尸靠近就忍不住跳起来泰山压顶。"
        ),
        PlantSpec(
            id: "threepeater", nameCN: "三线射手", nameEN: "Threepeater", tier: .base, sunCost: 325, cooldown: 7.5, maxHP: 300,
            attackPattern: .threeLane, projectile: .pea, damage: 20, attackInterval: 1.4,
            summaryCN: "同时向本行及上下相邻共三行发射豌豆，配合烈焰火炬可形成三行蓝火弹幕网。",
            loreCN: "三个脑袋总比一个强，尤其当它们一起喷火的时候。"
        ),
        PlantSpec(
            id: "tangle_kelp", nameCN: "缠绕海藻", nameEN: "Tangle Kelp", tier: .base, sunCost: 25, cooldown: 20.0, maxHP: 300,
            placement: .aquaticOnly, attackPattern: .chomperMelee, damage: 1800, attackInterval: 1.0, rangeTiles: 1.2,
            summaryCN: "水路瞬杀水怪，叠种到香蒲上可进化为制霸泳池的【海藻香蒲】！",
            loreCN: "潜伏在碧波之下的藤蔓猎手。"
        ),
        PlantSpec(
            id: "jalapeno", nameCN: "火爆辣椒", nameEN: "Jalapeno", tier: .base, sunCost: 125, cooldown: 35.0, maxHP: 300,
            placement: .instantOrCatalyst, damage: 1800, splashRadiusTiles: 0.6, burnDPS: 60,
            summaryCN: "空地种下焚烧整行1800伤害并清除冰道；叠种高坚果、大喷菇、火炬、香蒲、地刺王触发烈焰进化！",
            loreCN: "怒火中烧的辣椒一登场，连冰车留下的寒霜都要瞬间蒸发。"
        ),
        PlantSpec(
            id: "spikeweed", nameCN: "地刺", nameEN: "Spikeweed", tier: .base, sunCost: 100, cooldown: 7.5, maxHP: 400,
            placement: .groundSpike, attackPattern: .spikeUnderfoot, damage: 25, attackInterval: 0.7, antiCrush: false,
            summaryCN: "免疫普通啃食并持续扎伤踩踏僵尸、扎爆冰车，双叠进化地刺王，直通【玄钢地刺王】！",
            loreCN: "铺在草坪最前线的暗藏锋芒。"
        ),
        PlantSpec(
            id: "torchwood", nameCN: "火炬树桩", nameEN: "Torchwood", tier: .base, sunCost: 175, cooldown: 7.5, maxHP: 450,
            burnDPS: 25,
            summaryCN: "令穿过的豌豆子弹化为2倍伤害火球并驱散微雾，可融合烈焰火炬、樱桃火炬、窝瓜火炬！",
            loreCN: "任何平平无奇的豌豆只要穿过火炬，都会燃起熊熊斗志。"
        ),
        PlantSpec(
            id: "tall_nut", nameCN: "高坚果", nameEN: "Tall-nut", tier: .base, sunCost: 125, cooldown: 28.0, maxHP: 8000,
            blocksVaultAndAir: true,
            summaryCN: "8000生命巨盾，阻挡撑杆、海豚、跳跳与低空气球；融合冰火可铸就【究极黑曜石高坚果】！",
            loreCN: "也可由两株坚果墙直接叠种升阶而成，是黑曜石防线的必经之路。"
        ),
        PlantSpec(
            id: "sea_shroom", nameCN: "海蘑菇", nameEN: "Sea-shroom", tier: .base, sunCost: 0, cooldown: 16.0, maxHP: 300,
            placement: .aquaticOnly, attackPattern: .singleStraight, projectile: .fumePurple, damage: 20, attackInterval: 1.4, rangeTiles: 3.5,
            summaryCN: "0阳光水生射手，可在泳池前期免费构筑水路防线。",
            loreCN: "小喷菇的表弟，终于学会了自由泳。"
        ),
        PlantSpec(
            id: "plantern", nameCN: "路灯花", nameEN: "Plantern", tier: .base, sunCost: 25, cooldown: 18.0, maxHP: 400,
            summaryCN: "照亮周围浓雾区域，可与杨桃、南瓜头、太阳神卷心菜融合解锁星辉与激光科技！",
            loreCN: "一盏明灯刺破迷雾，更蕴含着星辰与月神的共鸣波长。"
        ),
        PlantSpec(
            id: "cactus", nameCN: "仙人掌", nameEN: "Cactus", tier: .base, sunCost: 125, cooldown: 7.5, maxHP: 350,
            attackPattern: .singleStraight, projectile: .homingThorn, damage: 25, attackInterval: 1.4, blocksVaultAndAir: true,
            summaryCN: "发射尖刺并伸长身躯击落空中气球僵尸。",
            loreCN: "外冷内热的防空尖兵。"
        ),
        PlantSpec(
            id: "blover", nameCN: "三叶草", nameEN: "Blover", tier: .base, sunCost: 100, cooldown: 15.0, maxHP: 300,
            placement: .instantOrCatalyst,
            summaryCN: "种下吹飞全屏气球僵尸并驱散浓雾24秒；叠种黄金保护伞可升华为【究极绿宝石伞】！",
            loreCN: "清风拂过草坪，带走迷雾与气球，留下璀璨翡翠。"
        ),
        PlantSpec(
            id: "starfruit", nameCN: "杨桃", nameEN: "Starfruit", tier: .base, sunCost: 125, cooldown: 7.5, maxHP: 300,
            attackPattern: .starFiveWay, projectile: .star, damage: 25, attackInterval: 1.4,
            summaryCN: "向五个方向发射星星子弹，融合磁力菇与路灯花可登顶【究极杨桃大帝】！",
            loreCN: "仰望星空的五角战士，终将召唤天外陨星。"
        ),
        PlantSpec(
            id: "pumpkin", nameCN: "南瓜头", nameEN: "Pumpkin", tier: .base, sunCost: 125, cooldown: 22.0, maxHP: 4000,
            placement: .pumpkinShell,
            summaryCN: "不占主格位套在任意植物外层提供4000护甲，可继续融合钢铁南瓜、激光南瓜与【究极激光机甲南瓜】！",
            loreCN: "最贴心的外骨骼装甲，连究极植物都能稳稳护在怀里。"
        ),
        PlantSpec(
            id: "magnet_shroom", nameCN: "磁力菇", nameEN: "Magnet-shroom", tier: .base, sunCost: 100, cooldown: 12.0, maxHP: 300,
            summaryCN: "吸走周围僵尸的铁桶、橄榄球头盔、铁门与跳跳杆并掉落金属催化物，可融合磁力杨桃与激光南瓜！",
            loreCN: "吸来的铁桶别扔，正好拿去给坚果墙和地刺王锻造装甲！"
        ),
        PlantSpec(
            id: "cabbage_pult", nameCN: "卷心菜投手", nameEN: "Cabbage-pult", tier: .base, sunCost: 100, cooldown: 7.5, maxHP: 300,
            attackPattern: .lobbedSingle, projectile: .cabbage, damage: 40, attackInterval: 2.0,
            summaryCN: "抛物线越过屋顶斜坡与护盾精准打击，融合向日葵与金盏花直通【太阳神/月神卷心菜】！",
            loreCN: "屋顶防线的主力投手，怀揣召唤日月同辉的神话血脉。"
        ),
        PlantSpec(
            id: "kernel_pult", nameCN: "玉米投手", nameEN: "Kernel-pult", tier: .base, sunCost: 100, cooldown: 7.5, maxHP: 300,
            attackPattern: .lobbedSingle, projectile: .butter, damage: 30, attackInterval: 2.0, chillSeconds: 2.2,
            summaryCN: "投掷玉米粒与定身黄油，双叠进化玉米加农炮，再融冰与毁灭铸造【究极加农炮】！",
            loreCN: "只要两株玉米投手叠在一起，单格也能架起威震天下的重型火炮。"
        ),
        PlantSpec(
            id: "melon_pult", nameCN: "西瓜投手", nameEN: "Melon-pult", tier: .base, sunCost: 300, cooldown: 7.5, maxHP: 350,
            attackPattern: .lobbedSingle, projectile: .melon, damage: 80, attackInterval: 2.4, splashRadiusTiles: 1.2,
            summaryCN: "重型范围溅射投手，可与寒冰菇或火爆辣椒融合为寒冰西瓜与烈焰西瓜。",
            loreCN: "沉甸甸的西瓜砸下来，一整群僵尸都要眼冒金星。"
        ),
        PlantSpec(
            id: "garlic", nameCN: "大蒜", nameEN: "Garlic", tier: .base, sunCost: 50, cooldown: 10.0, maxHP: 600,
            summaryCN: "迫使啃食它的僵尸换行，叠种到究极樱桃战神上可切换形态为【究极大蒜战神】！",
            loreCN: "浓郁的蒜香连红眼巨人都得捂着鼻子绕道走。"
        ),
        PlantSpec(
            id: "umbrella_leaf", nameCN: "叶子保护伞", nameEN: "Umbrella Leaf", tier: .base, sunCost: 100, cooldown: 10.0, maxHP: 450,
            prismBounceBonus: 0.25,
            summaryCN: "弹开3×3范围内的蹦极僵尸与投石篮球，融合金盏花与三叶草进化【究极绿宝石伞】！",
            loreCN: "舒展的翠绿伞盖不仅能防空，更能折射出宝石般的神圣光辉。"
        ),
        PlantSpec(
            id: "marigold", nameCN: "金盏花", nameEN: "Marigold", tier: .base, sunCost: 50, cooldown: 18.0, maxHP: 300,
            sunProduction: 25, sunInterval: 25.0,
            summaryCN: "定期产出银币与金币，更是合成黄金卷心菜、黄金保护伞与宝石伞系的关键贵金属底材！",
            loreCN: "点石成金的花瓣，为植物军团注入璀璨财力。"
        ),
        PlantSpec(
            id: "cattail", nameCN: "香蒲", nameEN: "Cattail", tier: .base, sunCost: 225, cooldown: 20.0, maxHP: 400,
            placement: .aquaticOnly, attackPattern: .homingFullMap, projectile: .homingThorn, damage: 25, attackInterval: 1.3,
            blocksVaultAndAir: true,
            summaryCN: "可直接在睡莲荷叶上叠种生成！发射全屏追踪尖刺并优先击落气球，融合海藻进化【海藻香蒲】。",
            loreCN: "汪？喵！水陆空全能追踪的池塘守护神。"
        ),
        PlantSpec(
            id: "flower_pot", nameCN: "花盆", nameEN: "Flower Pot", tier: .base, sunCost: 25, cooldown: 7.5, maxHP: 300,
            placement: .flowerPotCarrier,
            summaryCN: "屋顶斜坡必备栽种底座，承载任意陆地植物进行多阶自由融合。",
            loreCN: "哪怕在倾斜的屋瓦上，也能让究极植物稳如泰山。"
        )
    ]

    // MARK: - 2 Metal Catalyst Items
    public static let catalystItems: [PlantSpec] = [
        PlantSpec(
            id: "iron_bucket", nameCN: "铁桶组件", nameEN: "Iron Bucket", tier: .catalyst, sunCost: 50, cooldown: 10.0, maxHP: 300,
            placement: .instantOrCatalyst,
            summaryCN: "击败铁桶系僵尸掉落或工具栏直接取用！叠种坚果、豌豆、大喷菇、毁灭菇、南瓜头、地刺王锻造钢铁融合系！",
            loreCN: "从铁桶僵尸头上缴获的精钢战利品，戴在植物头上意外地合身。"
        ),
        PlantSpec(
            id: "football_helmet", nameCN: "橄榄球头盔", nameEN: "Football Helmet", tier: .catalyst, sunCost: 75, cooldown: 12.0, maxHP: 300,
            placement: .instantOrCatalyst,
            summaryCN: "击败橄榄球系僵尸掉落或工具栏直接取用！叠种高坚果、铁桶坚果、机枪射手锻造重装橄榄球融合系！",
            loreCN: "高强度碳纤维护面头盔，赋予植物冲锋陷阵的重甲防御。"
        )
    ]

    // MARK: - 41 Tier-1 & Tier-2 Fusion Plants
    public static let tier1And2Fusions: [PlantSpec] = [
        PlantSpec(
            id: "pea_sunflower", nameCN: "豌豆向日葵", nameEN: "Pea-Sunflower", tier: .tier1, sunCost: 150, maxHP: 350,
            attackPattern: .singleStraight, projectile: .pea, damage: 25, attackInterval: 1.35,
            sunProduction: 25, sunInterval: 22.0,
            summaryCN: "【豌豆射手 + 向日葵】攻防经济一体！每22秒产出25阳光，同时持续发射强化豌豆。",
            loreCN: "融合版最具代表性的国民级初恋植物——既能挣钱又能打架！"
        ),
        PlantSpec(
            id: "twin_sunflower", nameCN: "双子向日葵", nameEN: "Twin Sunflower", tier: .tier1, sunCost: 100, maxHP: 350,
            sunProduction: 50, sunInterval: 22.0,
            summaryCN: "【向日葵 + 向日葵】双倍光合引擎，每22秒产出50点阳光。",
            loreCN: "两朵姐妹花并蒂盛开，阳光产量翻倍飙升。"
        ),
        PlantSpec(
            id: "repeater", nameCN: "双发射手", nameEN: "Repeater", tier: .tier1, sunCost: 200, maxHP: 350,
            attackPattern: .doubleStraight, projectile: .pea, damage: 22, attackInterval: 1.35,
            summaryCN: "【豌豆射手 + 豌豆射手】每次连射2枚豌豆，继续叠种豌豆射手可直升机枪射手！",
            loreCN: "双倍火力压制，是迈向四管机枪的中坚阶梯。"
        ),
        PlantSpec(
            id: "gatling_pea", nameCN: "机枪射手", nameEN: "Gatling Pea", tier: .tier2, sunCost: 400, maxHP: 450,
            attackPattern: .quadGatling, projectile: .pea, damage: 24, attackInterval: 1.30,
            summaryCN: "【双发射手 + 双发射手 / 豌豆射手】每次齐射4枚高速豌豆，可继续融合樱桃、寒冰、橄榄球、毁灭菇！",
            loreCN: "钢盔一戴，四管齐鸣，万物皆可机枪化！"
        ),
        PlantSpec(
            id: "cherry_shooter", nameCN: "樱桃射手", nameEN: "Cherry-Shooter", tier: .tier1, sunCost: 250, maxHP: 380,
            attackPattern: .singleStraight, projectile: .cherryBullet, damage: 65, attackInterval: 1.5, splashRadiusTiles: 0.6,
            summaryCN: "【豌豆射手 + 樱桃炸弹】发射高伤爆裂樱桃弹并带小范围溅射，叠种瞬间附带樱桃爆破冲击！",
            loreCN: "吞下一整颗樱桃炸弹后，豌豆射手浑身红得发烫。"
        ),
        PlantSpec(
            id: "super_cherry_shooter", nameCN: "超级樱桃射手", nameEN: "Cherry-Bomber", tier: .tier2, sunCost: 400, maxHP: 450,
            attackPattern: .singleStraight, projectile: .cherryBombOrb, damage: 300, attackInterval: 2.6, splashRadiusTiles: 1.5,
            summaryCN: "【樱桃射手 + 樱桃炸弹】每2.6秒发射一枚300伤害3×3大范围高爆樱桃重弹，免疫敌方樱桃弹！",
            loreCN: "再吞一颗樱桃！每一发平A都是一颗浓缩樱桃炸弹。"
        ),
        PlantSpec(
            id: "cherry_gatling", nameCN: "樱桃机枪射手", nameEN: "Gatling Cherry", tier: .tier2, sunCost: 550, maxHP: 500,
            attackPattern: .quadGatling, projectile: .cherryBullet, damage: 70, attackInterval: 1.35, splashRadiusTiles: 0.6,
            summaryCN: "【机枪射手 + 樱桃炸弹 / 樱桃射手 + 双发射手】四连发赤红樱桃爆弹，与超级樱桃射手合体即成究极！",
            loreCN: "绯红机枪咆哮之时，整条草坪都铺满了樱桃弹壳。"
        ),
        PlantSpec(
            id: "sun_nut", nameCN: "向日葵坚果", nameEN: "Solar-Nut", tier: .tier1, sunCost: 100, maxHP: 4200,
            sunProduction: 25, sunInterval: 20.0,
            summaryCN: "【向日葵 + 坚果墙】4200生命产阳光肉盾，每次受击额外迸发阳光，阵亡时爆出100阳光补贴！",
            loreCN: "僵尸每咬它一口，都在帮你的阳光银行打工。"
        ),
        PlantSpec(
            id: "cherry_nut", nameCN: "樱桃坚果", nameEN: "Cherry-Nut", tier: .tier1, sunCost: 200, maxHP: 4500,
            thornsDamage: 35, deathExplosionDamage: 1800,
            summaryCN: "【坚果墙 + 樱桃炸弹】4500生命防爆盾，完全免疫敌方樱桃子弹并吸收樱桃爆炸回血，碎裂时触发1800伤3×3爆炸！",
            loreCN: "专克樱桃射手僵尸与樱桃读报僵尸的赤红壁垒。"
        ),
        PlantSpec(
            id: "potato_nut", nameCN: "土豆坚果", nameEN: "Potato Mine-Nut", tier: .tier1, sunCost: 75, maxHP: 4200,
            thornsDamage: 85, deathExplosionDamage: 1800,
            summaryCN: "【坚果墙 + 土豆雷】每损失800生命自动触发一次500伤局部内爆，被啃碎时引爆1800伤土豆雷！",
            loreCN: "表面上是老实巴交的坚果，内核塞满了高能雷管。"
        ),
        PlantSpec(
            id: "ice_nut", nameCN: "寒冰坚果", nameEN: "Frost-Nut", tier: .tier1, sunCost: 125, maxHP: 4500,
            thornsDamage: 25, chillSeconds: 4.5,
            summaryCN: "【坚果墙 + 寒冰菇 / 寒冰射手】啃食者瞬间陷入冰霜减速，破碎时冻结周围僵尸4.5秒。",
            loreCN: "咬一口冰掉半嘴牙，僵尸牙医最讨厌的植物没有之一。"
        ),
        PlantSpec(
            id: "chomp_nut", nameCN: "大嘴坚果", nameEN: "Chomp-Nut", tier: .tier1, sunCost: 200, maxHP: 4500,
            attackPattern: .chomperMelee, damage: 450, attackInterval: 2.2, rangeTiles: 1.5, lifestealRatio: 0.35,
            summaryCN: "【坚果墙 + 大嘴花】4500高防近战狂鲨，无需漫长咀嚼，持续撕咬前方僵尸并吸血回生！",
            loreCN: "以前是僵尸啃坚果，现在轮到坚果反过来啃僵尸了！"
        ),
        PlantSpec(
            id: "hypno_nut", nameCN: "魅惑坚果", nameEN: "Hypno-Nut", tier: .tier1, sunCost: 125, maxHP: 4000,
            hypnotizeOnBite: true,
            summaryCN: "【坚果墙 + 魅惑菇】每承受一定啃食伤害即策反面前僵尸倒戈相向，阵亡时额外召唤铁桶魅惑卫兵！",
            loreCN: "散发着迷幻甜香的紫色坚果，让冲锋的橄榄球僵尸瞬间调头揍队友。"
        ),
        PlantSpec(
            id: "sun_bomb", nameCN: "阳光炸弹", nameEN: "Solar Cherry-Bomb", tier: .tier1, sunCost: 200, cooldown: 25.0, maxHP: 300,
            placement: .instantOrCatalyst, damage: 1800, splashRadiusTiles: 1.6, sunProduction: 150,
            summaryCN: "【樱桃炸弹 + 向日葵】触发3×3范围1800灰烬爆破，每炸中一只僵尸额外迸发50~150璀璨阳光！",
            loreCN: "核聚变级别的暴力经济学：炸得越狠，阳光越富！"
        ),
        PlantSpec(
            id: "sun_mine", nameCN: "阳光土豆雷", nameEN: "Solar Potato-Mine", tier: .tier1, sunCost: 75, maxHP: 350,
            damage: 1800, splashRadiusTiles: 1.0, sunProduction: 75, sunInterval: 22.0, deathExplosionDamage: 1800,
            summaryCN: "【土豆雷 + 向日葵】平时稳产阳光，僵尸踩踏时引爆1800伤害并额外喷涌100点阳光！",
            loreCN: "黑夜与前期开荒理财神器。"
        ),
        PlantSpec(
            id: "ice_fume_shroom", nameCN: "寒冰大喷菇", nameEN: "Cryo Fume-shroom", tier: .tier1, sunCost: 150, maxHP: 380,
            attackPattern: .fumePierce, projectile: .fumeIce, damage: 38, attackInterval: 1.45, rangeTiles: 5.0, chillSeconds: 4.5,
            summaryCN: "【大喷菇 + 寒冰菇 / 寒冰射手】喷射5格极寒穿透冰雾，群体减速并叠满冰冻控场！",
            loreCN: "一口极地寒息喷出，整排铁栅门僵尸连人带门冻成冰雕。"
        ),
        PlantSpec(
            id: "flame_fume_shroom", nameCN: "烈焰大喷菇", nameEN: "Pyro Fume-shroom", tier: .tier1, sunCost: 200, maxHP: 380,
            attackPattern: .fumePierce, projectile: .fumeFire, damage: 55, attackInterval: 1.4, rangeTiles: 5.0, burnDPS: 45,
            summaryCN: "【大喷菇 + 火爆辣椒 / 火炬树桩】喷射5格高温龙息穿透火柱，附带持续灼烧并融化冰车冰道！",
            loreCN: "化身小型喷火龙的大喷菇，专治各种重甲与冰车。"
        ),
        PlantSpec(
            id: "hypno_fume_shroom", nameCN: "魅惑大喷菇", nameEN: "Hypno Fume-shroom", tier: .tier1, sunCost: 150, maxHP: 380,
            attackPattern: .fumePierce, projectile: .fumeHypno, damage: 30, attackInterval: 1.6, rangeTiles: 4.8, hypnotizeOnBite: true,
            summaryCN: "【大喷菇 + 魅惑菇】喷射迷幻穿透孢子雾，攻击低血量非巨人僵尸时概率直接策反倒戈！",
            loreCN: "当催眠气体穿透整排尸潮，僵尸大军内部开始自相残杀。"
        ),
        PlantSpec(
            id: "doom_fume_shroom", nameCN: "毁灭大喷菇", nameEN: "Doom Fume-shroom", tier: .tier2, sunCost: 200, maxHP: 450,
            attackPattern: .fumePierce, projectile: .fumeDoom, damage: 95, attackInterval: 1.6, rangeTiles: 5.5, splashRadiusTiles: 0.8,
            summaryCN: "【大喷菇 + 毁灭菇】喷射暗影核能穿透冲击波，每第5次攻击额外触发无弹坑小型毁灭震爆！",
            loreCN: "将毁灭菇的狂暴核能驯化为源源不断的暗黑吐息。"
        ),
        PlantSpec(
            id: "bucket_nut", nameCN: "铁桶坚果", nameEN: "Bucket-Nut", tier: .tier1, sunCost: 100, maxHP: 8000,
            thornsDamage: 15,
            summaryCN: "【坚果墙 + 铁桶组件】8000生命精钢装甲坚果，自带30%物理减伤，可继续叠种橄榄球头盔！",
            loreCN: "头顶铁桶的坚果墙硬得像块铁砧。"
        ),
        PlantSpec(
            id: "bucket_pea", nameCN: "铁桶豌豆", nameEN: "Iron Peashooter", tier: .tier1, sunCost: 150, maxHP: 900,
            attackPattern: .singleStraight, projectile: .ironBall, damage: 55, attackInterval: 1.45,
            summaryCN: "【豌豆射手 + 铁桶组件】发射沉重破甲钢珠，对护甲造成双倍粉碎伤害并附带微击退！",
            loreCN: "把豌豆换成实心钢球后，路障和铁桶一砸一个坑。"
        ),
        PlantSpec(
            id: "bucket_fume", nameCN: "铁桶大喷菇", nameEN: "Bucket Fume-shroom", tier: .tier1, sunCost: 125, maxHP: 1200,
            attackPattern: .fumePierce, projectile: .fumePurple, damage: 48, attackInterval: 1.4, rangeTiles: 4.8,
            summaryCN: "【大喷菇 + 铁桶组件】1200高血量重装喷菇，喷射夹杂金属破片的高伤穿透气流。",
            loreCN: "前排近战抗压与穿透输出兼备的钢铁菌卫。"
        ),
        PlantSpec(
            id: "iron_doom_shroom", nameCN: "钢铁毁灭菇", nameEN: "Iron Doom-shroom", tier: .tier2, sunCost: 175, maxHP: 1600,
            attackPattern: .singleStraight, projectile: .miniDoom, damage: 240, attackInterval: 2.4, splashRadiusTiles: 1.2, deathExplosionDamage: 2200,
            summaryCN: "【毁灭菇 + 铁桶组件】铁桶束缚住核爆核心使其常驻作战，周期发射微型核弹，阵亡引爆2200伤全屏冲击！",
            loreCN: "精钢反应堆外壳让毁灭菇从一次性炸弹变成了持续核炮台。"
        ),
        PlantSpec(
            id: "steel_pumpkin", nameCN: "钢铁南瓜", nameEN: "Steel Pumpkin", tier: .tier1, sunCost: 175, maxHP: 8500,
            placement: .pumpkinShell, thornsDamage: 30, antiCrush: false,
            summaryCN: "【南瓜头 + 铁桶组件】8500生命铆钉精钢外骨骼护罩，并反弹近战啃食伤害！",
            loreCN: "给心爱的输出植物套上一层厚实的钢板装甲。"
        ),
        PlantSpec(
            id: "football_tall_nut", nameCN: "橄榄球高坚果", nameEN: "Football Tall-nut", tier: .tier2, sunCost: 200, maxHP: 16000,
            thornsDamage: 75, antiCrush: true, blocksVaultAndAir: true,
            summaryCN: "【高坚果 / 铁桶坚果 + 橄榄球头盔】16000生命重装防撞巨盾，反弹冲撞并抵御冰车碾压！",
            loreCN: "全副武装的红黑头盔巨卫，连橄榄球僵尸撞上去都要倒飞出去。"
        ),
        PlantSpec(
            id: "football_gatling", nameCN: "橄榄球机枪", nameEN: "Mega Football Gatling", tier: .tier2, sunCost: 475, maxHP: 2200,
            attackPattern: .quadGatling, projectile: .footballDart, damage: 52, attackInterval: 1.15,
            summaryCN: "【机枪射手 + 橄榄球头盔】2200高血量重甲速射炮台，高速倾泻黑钢破甲尖梭！",
            loreCN: "攻守兼备的黑红风暴，把整条战线扫成筛子。"
        ),
        PlantSpec(
            id: "kelp_cattail", nameCN: "海藻香蒲", nameEN: "Kelp Cattail", tier: .tier2, sunCost: 250, maxHP: 600,
            placement: .aquaticOnly, attackPattern: .homingFullMap, projectile: .kelpThorn, damage: 48, attackInterval: 1.15,
            blocksVaultAndAir: true,
            summaryCN: "【香蒲 + 缠绕海藻】全屏追踪深海藤刺！命中陆地僵尸造成缠绕定身，命中水路僵尸低血量直接拽入水底秒杀！",
            loreCN: "泳池最强控杀霸主，水怪与气球僵尸的共同噩梦。"
        ),
        PlantSpec(
            id: "ice_cattail", nameCN: "寒冰香蒲", nameEN: "Ice Cattail", tier: .tier2, sunCost: 300, maxHP: 500,
            placement: .aquaticOnly, attackPattern: .homingFullMap, projectile: .icicleSpear, damage: 38, attackInterval: 1.2,
            blocksVaultAndAir: true, chillSeconds: 4.0,
            summaryCN: "【香蒲 + 寒冰菇】发射全屏追踪冰棱刺，精准冻结全图高威胁目标与气球僵尸。",
            loreCN: "哪怕躲在第六行的浓雾角落，也逃不过寒冰香蒲的制导冰刺。"
        ),
        PlantSpec(
            id: "fire_cattail", nameCN: "烈焰香蒲", nameEN: "Fire Cattail", tier: .tier2, sunCost: 350, maxHP: 500,
            placement: .aquaticOnly, attackPattern: .homingFullMap, projectile: .firePea, damage: 52, attackInterval: 1.2,
            blocksVaultAndAir: true, burnDPS: 40,
            summaryCN: "【香蒲 + 火爆辣椒】全屏追踪烈焰火刺，引燃目标并造成范围溅射灼烧！",
            loreCN: "谁说种在水里的植物不能玩火？"
        ),
        PlantSpec(
            id: "glacier_tall_nut", nameCN: "寒冰高坚果", nameEN: "Glacier Tall-nut", tier: .tier2, sunCost: 200, maxHP: 12000,
            thornsDamage: 45, blocksVaultAndAir: true, chillSeconds: 5.0,
            summaryCN: "【高坚果 + 寒冰菇】12000生命极寒巨壁，融合瞬间全屏冰封，与烈焰高坚果叠种即成【究极黑曜石高坚果】！",
            loreCN: "万年玄冰铸就的高耸城墙，静候烈焰淬炼成黑曜神石。"
        ),
        PlantSpec(
            id: "flame_tall_nut", nameCN: "烈焰高坚果", nameEN: "Flame Tall-nut", tier: .tier2, sunCost: 250, maxHP: 12000,
            thornsDamage: 90, blocksVaultAndAir: true, burnDPS: 65,
            summaryCN: "【高坚果 + 火爆辣椒】12000生命熔岩巨壁，融合瞬间烈火清行，与寒冰高坚果叠种即成【究极黑曜石高坚果】！",
            loreCN: "熊熊燃烧的熔岩护盾，冰与火交融之刻便是黑曜降临之时！"
        ),
        PlantSpec(
            id: "cherry_chomper", nameCN: "樱桃大嘴花", nameEN: "Cherry Chomper", tier: .tier1, sunCost: 300, maxHP: 1200,
            attackPattern: .chomperMelee, damage: 1200, attackInterval: 2.6, rangeTiles: 1.8, splashRadiusTiles: 1.5,
            summaryCN: "【大嘴花 + 樱桃炸弹】每次撕咬吞噬僵尸立即向前方喷吐一颗1800伤3×3高爆樱桃弹！直通【究极樱桃战神】！",
            loreCN: "吃完僵尸顺便吐颗樱桃核——只不过这颗核会大爆炸。"
        ),
        PlantSpec(
            id: "sun_chomper", nameCN: "阳光大嘴花", nameEN: "Sun Chomper", tier: .tier1, sunCost: 200, maxHP: 800,
            attackPattern: .chomperMelee, damage: 950, attackInterval: 3.0, rangeTiles: 1.6, sunProduction: 75, sunInterval: 18.0,
            summaryCN: "【大嘴花 + 向日葵】每次吞食僵尸立即消化转化出75~100点充沛阳光！",
            loreCN: "高效的生物质能转化炉，吃得越多阳光越旺。"
        ),
        PlantSpec(
            id: "chompzilla", nameCN: "大嘴巨兽", nameEN: "Chompzilla", tier: .tier2, sunCost: 350, maxHP: 6000,
            attackPattern: .chomperMelee, damage: 900, attackInterval: 1.8, rangeTiles: 2.0, lifestealRatio: 0.45, antiCrush: true,
            summaryCN: "【大嘴坚果 + 大嘴花】6000生命重装吞噬巨兽，与樱桃大嘴花叠种即刻觉醒【究极樱桃战神】！",
            loreCN: "体型暴涨的深渊巨口，距离战神封号只差一颗爆裂樱桃。"
        ),
        PlantSpec(
            id: "snow_gatling", nameCN: "寒冰机枪射手", nameEN: "Snow Gatling", tier: .tier2, sunCost: 500, maxHP: 480,
            attackPattern: .quadGatling, projectile: .snowPea, damage: 28, attackInterval: 1.25, chillSeconds: 4.5,
            summaryCN: "【机枪射手 + 寒冰射手 / 寒冰菇】四连发急冻冰豆，叠种小喷菇即可升阶【究极寒冰机枪】！",
            loreCN: "密集如暴风雪般的四管急冻弹幕。"
        ),
        PlantSpec(
            id: "blazing_torchwood", nameCN: "烈焰火炬", nameEN: "Blazing Torchwood", tier: .tier1, sunCost: 300, maxHP: 800,
            burnDPS: 60,
            summaryCN: "【火炬树桩 + 火爆辣椒】苍蓝等离子神火！穿过它的豌豆子弹伤害飙升至3倍并附带破甲溅射！",
            loreCN: "炉火纯青的最高境界，连黑曜石护甲都能烧穿。"
        ),
        PlantSpec(
            id: "cherry_torchwood", nameCN: "樱桃火炬", nameEN: "Cherry Torchwood", tier: .tier1, sunCost: 325, maxHP: 900,
            burnDPS: 45, deathExplosionDamage: 1800,
            summaryCN: "【火炬树桩 + 樱桃炸弹】将穿过的子弹充能为高爆樱桃火球，命中触发范围爆破！",
            loreCN: "火借樱桃势，每一颗普通豌豆都变成了微型榴弹。"
        ),
        PlantSpec(
            id: "squash_torchwood", nameCN: "窝瓜火炬", nameEN: "Inferno Squorch", tier: .tier2, sunCost: 350, maxHP: 2400,
            attackPattern: .chomperMelee, damage: 900, attackInterval: 3.0, rangeTiles: 2.2, burnDPS: 55,
            summaryCN: "【火炬树桩 / 烈焰火炬 + 窝瓜】过火强化子弹的同时，每过火数枚子弹即在前方召唤天降烈焰窝瓜砸击！",
            loreCN: "融合版传奇名梗『窝炬』本尊——只要后排射得够快，天上就会下起窝瓜雨！"
        ),
        PlantSpec(
            id: "empress_hypno", nameCN: "魅惑帝王菇", nameEN: "Empress Hypno-shroom", tier: .tier2, sunCost: 150, maxHP: 800,
            attackPattern: .hypnoSummoner, attackInterval: 14.0, hypnotizeOnBite: true,
            summaryCN: "【魅惑菇 + 魅惑菇】无需牺牲自身！每14秒自动在前方召唤一只己方魅惑铁桶/橄榄球卫兵反推尸潮！",
            loreCN: "头戴水晶王冠的菌族女皇，挥手间千军万马倒戈臣服。"
        ),
        PlantSpec(
            id: "gatling_puff", nameCN: "机枪小喷菇", nameEN: "Gatling Puff-shroom", tier: .tier2, sunCost: 400, maxHP: 400,
            attackPattern: .quadGatling, projectile: .fumePurple, damage: 26, attackInterval: 1.2, rangeTiles: 7.5,
            summaryCN: "【小喷菇 + 机枪射手】娇小体型免疫敌方平射豌豆，四连发高速孢子，叠种寒冰菇即成【究极寒冰机枪】！",
            loreCN: "矮个子有大智慧——僵尸射出的子弹全从它头顶飞过去了。"
        ),
        PlantSpec(
            id: "icicle_puff", nameCN: "寒冰小喷菇", nameEN: "Icicle Puff-shroom", tier: .tier1, sunCost: 75, maxHP: 350,
            attackPattern: .singleStraight, projectile: .icicleSpear, damage: 28, attackInterval: 1.3, rangeTiles: 6.5, chillSeconds: 3.5,
            summaryCN: "【小喷菇 + 寒冰菇】发射穿透冰锥并对冻结目标造成高额暴击，叠种机枪射手升阶【究极寒冰机枪】！",
            loreCN: "凝结寒霜之刺的小喷菇尖兵。"
        ),
        PlantSpec(
            id: "spikerock", nameCN: "地刺王", nameEN: "Spikerock", tier: .tier1, sunCost: 200, maxHP: 1800,
            placement: .groundSpike, attackPattern: .spikeUnderfoot, damage: 45, attackInterval: 0.55, antiCrush: true,
            summaryCN: "【地刺 + 地刺】1800耐久重型晶石地刺，多次扎爆冰车与投石车，可融冰、火、铁桶继续进化！",
            loreCN: "双倍尖刺，连冰车轮胎都能瞬间撕碎。"
        ),
        PlantSpec(
            id: "ice_spikerock", nameCN: "寒冰地刺王", nameEN: "Ice Spikerock", tier: .tier2, sunCost: 275, maxHP: 3200,
            placement: .groundSpike, attackPattern: .spikeUnderfoot, damage: 65, attackInterval: 0.5, antiCrush: true, chillSeconds: 4.5,
            summaryCN: "【地刺王 + 寒冰菇】极寒晶刺持续减速冻结上方全部僵尸，与烈焰地刺王合体铸就【玄钢地刺王】！",
            loreCN: "踩上去的僵尸脚底直接结出三尺寒冰。"
        ),
        PlantSpec(
            id: "flame_spikerock", nameCN: "烈焰地刺王", nameEN: "Flame Spikerock", tier: .tier2, sunCost: 325, maxHP: 3200,
            placement: .groundSpike, attackPattern: .spikeUnderfoot, damage: 85, attackInterval: 0.5, antiCrush: true, burnDPS: 55,
            summaryCN: "【地刺王 + 火爆辣椒】赤红熔岩地刺高频灼烧破甲，与寒冰地刺王合体铸就【玄钢地刺王】！",
            loreCN: "大地的裂隙中喷涌出炙热火刃。"
        ),
        PlantSpec(
            id: "steel_spikerock", nameCN: "钢铁地刺王", nameEN: "Steel Spikerock", tier: .tier2, sunCost: 250, maxHP: 4500,
            placement: .groundSpike, attackPattern: .spikeUnderfoot, damage: 75, attackInterval: 0.48, antiCrush: true,
            summaryCN: "【地刺王 + 铁桶组件】精钢锯齿地刺，超高耐久且对装甲载具造成毁灭切割，可与毁灭菇升阶【玄钢地刺王】！",
            loreCN: "把铁桶锻造成高速旋转的地面钢锯。"
        ),
        PlantSpec(
            id: "solar_cabbage", nameCN: "阳光卷心菜", nameEN: "Solar Cabbage", tier: .tier1, sunCost: 150, maxHP: 380,
            attackPattern: .lobbedSingle, projectile: .solarCabbage, damage: 55, attackInterval: 1.85,
            sunProduction: 25, sunInterval: 22.0,
            summaryCN: "【卷心菜投手 + 向日葵】自产阳光并投掷光能卷心菜，与黄金卷心菜融合升阶【太阳神卷心菜】！",
            loreCN: "沐浴着晨曦生长的黄金叶球。"
        ),
        PlantSpec(
            id: "gold_cabbage", nameCN: "黄金卷心菜", nameEN: "Gold Cabbage", tier: .tier1, sunCost: 150, maxHP: 380,
            attackPattern: .lobbedSingle, projectile: .solarCabbage, damage: 70, attackInterval: 1.8,
            summaryCN: "【卷心菜投手 + 金盏花】投掷纯金重型叶球，击中僵尸概率掉落金币与阳光！",
            loreCN: "用真金白银砸晕僵尸的奢华投手。"
        ),
        PlantSpec(
            id: "helios_cabbage", nameCN: "太阳神卷心菜", nameEN: "Helios Cabbage", tier: .tier2, sunCost: 300, maxHP: 600,
            attackPattern: .lobbedSolarVolley, projectile: .solarCabbage, damage: 135, attackInterval: 1.7, splashRadiusTiles: 1.0,
            sunProduction: 50, sunInterval: 18.0,
            summaryCN: "【阳光卷心菜 + 黄金卷心菜】头顶召唤微型耀阳持续产光，连投高爆太阳叶球！叠种路灯花登顶【究极月神卷心菜】！",
            loreCN: "小太阳冉冉升起，连黑夜与浓雾都亮如白昼。"
        ),
        PlantSpec(
            id: "gold_leaf", nameCN: "黄金保护伞", nameEN: "Gold Umbrella Leaf", tier: .tier1, sunCost: 150, maxHP: 900,
            sunProduction: 25, sunInterval: 24.0, prismBounceBonus: 0.6,
            summaryCN: "【叶子保护伞 + 金盏花】弹开空投威胁并增幅路过友方子弹60%伤害，叠种三叶草/樱桃进化宝石伞究极体！",
            loreCN: "金光璀璨的护佑华盖，距离传说中的绿宝石与红宝石仅一步之遥。"
        ),
        PlantSpec(
            id: "magnet_starfruit", nameCN: "磁力杨桃", nameEN: "Magnet Starfruit", tier: .tier1, sunCost: 225, maxHP: 450,
            attackPattern: .starFiveWay, projectile: .plasmaStar, damage: 48, attackInterval: 1.3,
            summaryCN: "【杨桃 + 磁力菇】自动剥夺周围僵尸金属防具，五向发射追踪磁暴星弹！与路灯杨桃合体即成【究极杨桃大帝】！",
            loreCN: "引力场让每一颗星星都会自动拐弯追着铁桶僵尸打。"
        ),
        PlantSpec(
            id: "lumos_starfruit", nameCN: "路灯杨桃", nameEN: "Lumos Starfruit", tier: .tier1, sunCost: 150, maxHP: 450,
            attackPattern: .starFiveWay, projectile: .star, damage: 42, attackInterval: 1.25,
            summaryCN: "【杨桃 + 路灯花】照亮5×5浓雾并五向高速连射星光弹，与磁力杨桃合体即成【究极杨桃大帝】！",
            loreCN: "驱散迷雾的璀璨启明星。"
        ),
        PlantSpec(
            id: "winter_melon", nameCN: "寒冰西瓜", nameEN: "Winter Melon", tier: .tier2, sunCost: 375, maxHP: 450,
            attackPattern: .lobbedSingle, projectile: .winterMelon, damage: 110, attackInterval: 2.3, splashRadiusTiles: 1.5, chillSeconds: 5.0,
            summaryCN: "【西瓜投手 + 寒冰菇】重型范围冰霜溅射投手，大面积群体减速控场。",
            loreCN: "冰镇大西瓜，清凉一整排尸潮。"
        ),
        PlantSpec(
            id: "fire_melon", nameCN: "烈焰西瓜", nameEN: "Pyro Melon-pult", tier: .tier2, sunCost: 425, maxHP: 450,
            attackPattern: .lobbedSingle, projectile: .fireMelon, damage: 145, attackInterval: 2.2, splashRadiusTiles: 1.5, burnDPS: 65,
            summaryCN: "【西瓜投手 + 火爆辣椒】投掷爆裂火球西瓜，落地引燃3×3区域高额灼烧伤害！",
            loreCN: "从天而降的火焰陨石西瓜。"
        ),
        PlantSpec(
            id: "cob_cannon", nameCN: "玉米加农炮", nameEN: "Cob Cannon", tier: .tier1, sunCost: 200, maxHP: 1000,
            attackPattern: .cobArtillery, projectile: .cobNuke, damage: 1800, attackInterval: 11.0, splashRadiusTiles: 1.8,
            summaryCN: "【玉米投手 + 玉米投手】单格浓缩重型玉米火炮！每11秒自动索敌发射1800伤3×3玉米导弹，可融冰与毁灭！",
            loreCN: "融合版单格改良炮架，省下一半草坪空间还能继续往上叠究极！"
        ),
        PlantSpec(
            id: "cryo_cob_cannon", nameCN: "寒冰加农炮", nameEN: "Cryo-Cob Cannon", tier: .tier2, sunCost: 275, maxHP: 1400,
            attackPattern: .cobArtillery, projectile: .cobNuke, damage: 2000, attackInterval: 10.0, splashRadiusTiles: 2.2, chillSeconds: 6.0,
            summaryCN: "【玉米加农炮 + 寒冰菇】发射极寒重炮弹造成2000范围伤害并冻结5×5区域，与毁灭加农炮合体成【究极加农炮】！",
            loreCN: "炮弹落地之处，万物凝结成霜。"
        ),
        PlantSpec(
            id: "doom_cob_cannon", nameCN: "毁灭加农炮", nameEN: "Doom-Cob Cannon", tier: .tier2, sunCost: 325, maxHP: 1400,
            attackPattern: .cobArtillery, projectile: .doomNuke, damage: 2600, attackInterval: 10.5, splashRadiusTiles: 2.4,
            summaryCN: "【玉米加农炮 + 毁灭菇】发射无弹坑暗影核炮弹造成2600毁灭轰炸，与寒冰加农炮合体成【究极加农炮】！",
            loreCN: "不留弹坑的远程核威慑重炮。"
        ),
        PlantSpec(
            id: "laser_pumpkin", nameCN: "激光南瓜", nameEN: "Laser Pumpkin", tier: .tier2, sunCost: 225, maxHP: 6000,
            placement: .pumpkinShell, attackPattern: .singleStraight, projectile: .plasmaStar, damage: 65, attackInterval: 1.1,
            summaryCN: "【南瓜头 + 路灯花 / 磁力菇】6000护甲外罩并悬浮全自动脉冲激光无人机，与钢铁南瓜合体升阶【究极激光机甲南瓜】！",
            loreCN: "不仅能护住里面的植物，头顶的浮游炮还能自己打全场！"
        )
    ]

    // MARK: - 16 Tier-3 Ultimate Fusion Plants
    public static let ultimateFusions: [PlantSpec] = [
        PlantSpec(
            id: "ultimate_cherrizilla", nameCN: "究极樱桃战神", nameEN: "Cherrizilla", tier: .ultimate, sunCost: 650, maxHP: 16000,
            attackPattern: .chomperMelee, damage: 1100, attackInterval: 1.4, rangeTiles: 2.3, splashRadiusTiles: 1.5,
            thornsDamage: 120, lifestealRatio: 0.55, antiCrush: true, blocksVaultAndAir: true,
            deathExplosionDamage: 3600, undyingSeconds: 5.0, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_CHERRIZILLA_FEAST", "ULT_CHERRIZILLA_BLAST"],
            summaryCN: "【大嘴巨兽/大嘴坚果 + 樱桃大嘴花】16000HP陆地战神！范围撕咬1100爆炸高伤+55%高额吸血回血+免疫碾压+吸收樱桃爆炸回血+致命伤5秒锁血狂暴！",
            loreCN: "身披赤红黑曜战甲的融合版人气之王，站在最前排把红眼巨人当点心生吞活剥！"
        ),
        PlantSpec(
            id: "ultimate_garzilla", nameCN: "究极大蒜战神", nameEN: "Garzilla", tier: .ultimate, sunCost: 700, maxHP: 16000,
            attackPattern: .chomperMelee, damage: 1000, attackInterval: 1.4, rangeTiles: 2.3, splashRadiusTiles: 1.5,
            thornsDamage: 150, lifestealRatio: 0.40, antiCrush: true, blocksVaultAndAir: true,
            undyingSeconds: 5.0, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_CHERRIZILLA_FEAST", "ULT_CHERRIZILLA_BLAST"],
            summaryCN: "【究极樱桃战神 + 大蒜（可与樱桃炸弹双向切换）】剧毒金牙战神！撕咬附带全行剧毒腐蚀并强制驱赶贴脸僵尸换行！",
            loreCN: "镶着大金牙的毒系战神，一口蒜爆毒雾熏翻整条尸潮。"
        ),
        PlantSpec(
            id: "ultimate_obsidian_tall_nut", nameCN: "究极黑曜石高坚果", nameEN: "Obsidian Tall-nut", tier: .ultimate, sunCost: 625, maxHP: 32000,
            damageCap: 500, thornsDamage: 260, antiCrush: true, blocksVaultAndAir: true,
            chillSeconds: 3.0, burnDPS: 60, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_OBSIDIAN_IMMORTAL", "ULT_OBSIDIAN_GUARD"],
            summaryCN: "【寒冰高坚果 + 烈焰高坚果】32000HP（词条96000HP）叹息之墙！单次受击上限500+冰火反伤260+100%免疫一切巨人/冰车碾压+全场黑曜石分摊回血！",
            loreCN: "冰与火极境交融锻造出的不朽黑曜神石，哪怕十只红眼巨人同时挥锤也休想撼动分毫！"
        ),
        PlantSpec(
            id: "ultimate_obsidian_mine_nut", nameCN: "黑曜石地雷坚果", nameEN: "Obsidian Mine-nut", tier: .ultimate, sunCost: 650, maxHP: 32000,
            damageCap: 500, thornsDamage: 420, antiCrush: true, deathExplosionDamage: 3600, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_OBSIDIAN_IMMORTAL", "ULT_OBSIDIAN_GUARD"],
            summaryCN: "【究极黑曜石高坚果 + 土豆雷】32000HP反甲爆破神盾！继承黑曜石减伤上限与免碾压，每受击累计即连环引爆高伤黑曜地雷！",
            loreCN: "连钻石镐都挖不动的黑曜石地雷堡垒。"
        ),
        PlantSpec(
            id: "ultimate_emerald_leaf", nameCN: "究极绿宝石伞", nameEN: "Emerald Leaf", tier: .ultimate, sunCost: 425, maxHP: 3600,
            attackPattern: .homingFullMap, projectile: .plasmaStar, damage: 220, attackInterval: 3.0, splashRadiusTiles: 1.4,
            sunProduction: 50, sunInterval: 16.0, antiCrush: true, prismBounceBonus: 1.5, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_EMERALD_PRISM", "ULT_EMERALD_STARFALL"],
            summaryCN: "【黄金保护伞 + 三叶草】翠玉神伞！弹开3×3空投威胁，令路过友方弹幕折射伤害翻2.5倍，并周期召唤全屏翡翠星落轰炸产钻产光！",
            loreCN: "晶莹剔透的传世翡翠华盖，攻防辅三位一体的弹幕倍增核心。"
        ),
        PlantSpec(
            id: "ultimate_ruby_leaf", nameCN: "究极红宝石伞", nameEN: "Ruby Leaf", tier: .ultimate, sunCost: 450, maxHP: 3600,
            attackPattern: .homingFullMap, projectile: .cherryBombOrb, damage: 340, attackInterval: 2.8, splashRadiusTiles: 1.6,
            antiCrush: true, burnDPS: 80, prismBounceBonus: 1.8, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_EMERALD_PRISM", "ULT_EMERALD_STARFALL"],
            summaryCN: "【究极绿宝石伞 / 黄金保护伞 + 樱桃炸弹】赤炎红宝石伞！赋予过境弹幕180%烈焰爆破增幅，并自动释放全屏红莲宝石陨石雨！",
            loreCN: "燃烧着红莲业火的宝石神伞，与绿宝石伞可随时双向切换。"
        ),
        PlantSpec(
            id: "ultimate_coblivion_cannon", nameCN: "究极加农炮", nameEN: "Cob-livion Cannon", tier: .ultimate, sunCost: 600, maxHP: 4000,
            attackPattern: .cobArtillery, projectile: .cobNuke, damage: 3600, attackInterval: 7.5, splashRadiusTiles: 2.6,
            antiCrush: true, chillSeconds: 7.0, burnDPS: 140, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_COBLIVION_SALVO", "ULT_COBLIVION_FALLOUT"],
            summaryCN: "【寒冰加农炮 + 毁灭加农炮】湮灭冰核巨炮！每7.5秒自动发射5×5范围3600真实灰烬伤冰核导弹，全屏冻结并留下持续核冬辐射区（无弹坑）！",
            loreCN: "口径即是正义——一炮下去，整片黑曜石巨人海瞬间化作冰晶尘埃。"
        ),
        PlantSpec(
            id: "ultimate_cherry_gatling", nameCN: "究极樱桃机枪", nameEN: "Gatling Cherry-bomb", tier: .ultimate, sunCost: 950, maxHP: 1800,
            attackPattern: .quadGatling, projectile: .cherryBombOrb, damage: 320, attackInterval: 1.35, splashRadiusTiles: 1.5,
            requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_CHERRY_BARRAGE", "ULT_CHERRY_CLUSTER"],
            summaryCN: "【超级樱桃射手 + 樱桃机枪射手】毁天灭地！每1.35秒四连发320伤3×3全尺寸高爆樱桃炸弹，配合火炬瞬间铺满整片火海！",
            loreCN: "融合版火力天花板代名词——别人射豌豆，它按机枪射速狂喷樱桃核弹！"
        ),
        PlantSpec(
            id: "ultimate_icicle_gatling", nameCN: "究极寒冰机枪", nameEN: "Gatling Icicle-shroom", tier: .ultimate, sunCost: 575, maxHP: 1200,
            attackPattern: .hexaBarrage, projectile: .icicleSpear, damage: 65, attackInterval: 1.15,
            chillSeconds: 5.5, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_ICICLE_PIERCE", "ULT_SOLAR_FLARE"],
            summaryCN: "【机枪小喷菇 + 寒冰菇 / 寒冰机枪射手 + 小喷菇】六连发穿透极寒冰枪！矮身免疫敌方平射弹，对冻结目标造成4倍（词条12倍）暴击！",
            loreCN: "昔日喊着参军的小喷菇老兵，如今用穿透全场的暴风冰枪封锁整片战线。"
        ),
        PlantSpec(
            id: "ultimate_solar_gatling", nameCN: "究极太阳神机枪", nameEN: "Gatling Solaricle-shroom", tier: .ultimate, sunCost: 650, maxHP: 1500,
            attackPattern: .hexaBarrage, projectile: .solarLance, damage: 95, attackInterval: 1.10,
            sunProduction: 50, sunInterval: 14.0, chillSeconds: 4.0, burnDPS: 75, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_ICICLE_PIERCE", "ULT_SOLAR_FLARE"],
            summaryCN: "【究极寒冰机枪 + 向日葵 / 太阳神卷心菜】六连发贯穿曜日冰火神枪！冰火双重增伤，每次命中额外凝聚阳光并召唤耀斑轰击！",
            loreCN: "极寒与烈阳在枪膛中完美坍缩，射出刺穿永夜的黄金圣枪。"
        ),
        PlantSpec(
            id: "ultimate_spikesidian", nameCN: "玄钢地刺王", nameEN: "Spikesidian", tier: .ultimate, sunCost: 600, maxHP: 18000,
            placement: .groundSpike, attackPattern: .spikeUnderfoot, damage: 210, attackInterval: 0.40,
            damageCap: 200, antiCrush: true, chillSeconds: 4.0, burnDPS: 70, requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_SPIKESIDIAN_BLEED", "ULT_SPIKESIDIAN_WAVE"],
            summaryCN: "【寒冰地刺王 + 烈焰地刺王 / 钢铁地刺王 + 毁灭菇】18000HP不坏玄钢黑曜地刺！无视护甲高频切割+无限秒杀一切载具不掉刺+减速破甲定身巨人！",
            loreCN: "黑曜玄钢锻造的地面绞肉机，冰车和巨人踩上去的瞬间就已宣判死刑。"
        ),
        PlantSpec(
            id: "ultimate_doom_gatling", nameCN: "究极毁灭机枪", nameEN: "Gatling Doom", tier: .ultimate, sunCost: 600, maxHP: 1500,
            attackPattern: .quadGatling, projectile: .miniDoom, damage: 280, attackInterval: 1.45, splashRadiusTiles: 1.2,
            requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_DOOM_NUKE4"],
            summaryCN: "【机枪射手 + 毁灭菇】四连发280伤微型毁灭弹，每第4轮齐射额外轰出一发1800伤5×5巨型毁灭核弹！",
            loreCN: "传说中被列为违禁武器的暗黑机枪，所过之处寸草不留（除了己方植物）。"
        ),
        PlantSpec(
            id: "ultimate_oblivion_shroom", nameCN: "究极湮灭大喷菇", nameEN: "Oblivion-shroom", tier: .ultimate, sunCost: 550, maxHP: 1800,
            attackPattern: .fumePierce, projectile: .fumeDoom, damage: 180, attackInterval: 1.15, rangeTiles: 9.0,
            chillSeconds: 5.0, hypnotizeOnBite: true, requiresOdysseyUnlock: true,
            exclusiveModifierIds: [],
            summaryCN: "【寒冰大喷菇 + 毁灭大喷菇】全行9格无限穿透极寒湮灭吐息！低血量目标直接策反化为己方寒冰坚果卫兵并触发450伤冰爆！",
            loreCN: "凝视深渊的僵尸，终将被深渊同化为守护草坪的冰霜哨兵。"
        ),
        PlantSpec(
            id: "ultimate_magnetar", nameCN: "究极杨桃大帝", nameEN: "Magnetar Starfruit", tier: .ultimate, sunCost: 575, maxHP: 1800,
            attackPattern: .starFiveWay, projectile: .plasmaStar, damage: 140, attackInterval: 1.05, splashRadiusTiles: 0.8,
            requiresOdysseyUnlock: true,
            exclusiveModifierIds: ["ULT_MAGNETAR_METEOR"],
            summaryCN: "【磁力杨桃 + 路灯杨桃】全图驱雾吸铁，五向极速发射追踪磁暴星弹，每10秒召唤天外磁星陨石轰击全场造成1800巨额伤害！",
            loreCN: "执掌群星引力的星河大帝，挥手间陨星如雨倾泻。"
        ),
        PlantSpec(
            id: "ultimate_selene_cabbage", nameCN: "究极月神卷心菜", nameEN: "Selene Solar Cabbage", tier: .ultimate, sunCost: 525, maxHP: 1600,
            attackPattern: .lobbedSolarVolley, projectile: .solarCabbage, damage: 260, attackInterval: 1.4, splashRadiusTiles: 1.4,
            sunProduction: 75, sunInterval: 15.0, requiresOdysseyUnlock: true,
            exclusiveModifierIds: [],
            summaryCN: "【太阳神卷心菜 + 路灯花】日月同辉！连射5枚星月光球轰炸全行，召唤明月持续为全草坪所有植物每秒群体回血！",
            loreCN: "明月升起之时，整片草坪的植物都在月华沐浴下生生不息。"
        ),
        PlantSpec(
            id: "ultimate_mecha_pumpkin", nameCN: "究极激光机甲南瓜", nameEN: "Mechanized Laser Pumpkin", tier: .ultimate, sunCost: 500, maxHP: 18000,
            placement: .pumpkinShell, attackPattern: .doubleStraight, projectile: .plasmaStar, damage: 130, attackInterval: 0.85,
            damageCap: 400, thornsDamage: 140, antiCrush: true, requiresOdysseyUnlock: true,
            exclusiveModifierIds: [],
            summaryCN: "【激光南瓜 + 钢铁南瓜】18000HP反碾压钛金黑曜外骨骼装甲！悬浮双联装轨道激光浮游炮全自动歼敌，不占主植物格位！",
            loreCN: "给黑曜石高坚果或究极樱桃机枪再套上一台机甲南瓜，这才是真正的移动要塞！"
        )
    ]
}
