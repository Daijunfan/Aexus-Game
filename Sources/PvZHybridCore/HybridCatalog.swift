import Foundation

public enum HybridCatalog {
    public static let allPlants: [HybridPlantSpec] = [
        // 1
        HybridPlantSpec(
            id: .peaSunflower,
            nameZh: "豌豆向日葵",
            nameEn: "Pea-Sunflower",
            parentsZh: "豌豆射手 × 向日葵",
            tier: .white,
            sunCost: 100,
            cooldownSeconds: 7.5,
            maxHP: 300,
            attackDamage: 20,
            attackInterval: 1.4,
            sunProdAmount: 25,
            sunProdInterval: 24.0,
            dualTraitSummary: "每24秒产出25阳光，同时每1.4秒向本行僵尸发射20伤害豌豆。",
            almanacLore: "“打工和防身两不误！”豌豆向日葵是戴夫后院杂交实验室的一号功臣，一株顶两株，开局铺场神器。"
        ),
        // 2
        HybridPlantSpec(
            id: .sunBean,
            nameZh: "阳光豆",
            nameEn: "Sun Bean",
            parentsZh: "咖啡豆 × 阳光菇",
            tier: .white,
            slotLayer: .floating,
            sunCost: 50,
            cooldownSeconds: 7.5,
            maxHP: 200,
            sunProdAmount: 15,
            sunProdInterval: 22.0,
            amphibious: true,
            dualTraitSummary: "独立第4悬浮层（与底座+主植物+南瓜掌完美四层同格且免啃咬）！初始产15小阳光，90秒长大后产25标准阳光。",
            almanacLore: "飘在半空中的小太阳豆既不占南瓜壳也不怕僵尸下嘴，只要给它90秒长大，整片草坪都会洒满免费阳光。"
        ),
        // 3
        HybridPlantSpec(
            id: .torchNut,
            nameZh: "火炬坚果",
            nameEn: "Torch-nut",
            parentsZh: "火炬树桩 × 坚果墙",
            tier: .white,
            sunCost: 100,
            cooldownSeconds: 25.0,
            maxHP: 4000,
            attackDamage: 45,
            attackInterval: 1.0,
            dualTraitSummary: "4000血防线 + 点燃穿过的豌豆化作双倍溅射火球 + 每秒灼烧啃咬僵尸45点生命。",
            almanacLore: "谁敢咬火炬坚果一口，嘴里立刻冒出孜然味儿；路过的豌豆更是纷纷表示体验了免费火系附魔。"
        ),
        // 4
        HybridPlantSpec(
            id: .sunPotatoMine,
            nameZh: "阳光土豆雷",
            nameEn: "Sun Potato Mine",
            parentsZh: "土豆雷 × 向日葵",
            tier: .white,
            sunCost: 0,
            cooldownSeconds: 15.0,
            maxHP: 300,
            attackDamage: 1800,
            attackInterval: 0,
            sunProdAmount: 50,
            sunProdInterval: 0,
            dualTraitSummary: "0阳光白嫖种植！10秒破土武装，引爆造成1800灰烬范围伤害并瞬间爆出50阳光。",
            almanacLore: "不仅不要钱，炸完僵尸还倒贴两朵大阳光——杂交版经济学奇迹的奠基者。"
        ),
        // 5
        HybridPlantSpec(
            id: .iceCattail,
            nameZh: "寒冰香蒲",
            nameEn: "Ice Cattail",
            parentsZh: "香蒲 × 寒冰射手",
            tier: .gold,
            sunCost: 225,
            cooldownSeconds: 15.0,
            maxHP: 400,
            attackDamage: 28,
            attackInterval: 1.25,
            amphibious: true,
            shopCoinPrice: 3000,
            dualTraitSummary: "水陆两栖免睡莲！全屏自动索敌最危险僵尸，双连发追踪冰刺造成伤害+50%冰霜减速并破气球。",
            almanacLore: "戴着冰晶猫耳帽的寒冰香蒲拒绝只泡在水里，草坪与屋顶同样是它全图精准点名的猎场。"
        ),
        // 6
        HybridPlantSpec(
            id: .hypnoDoomShroom,
            nameZh: "魅惑毁灭菇",
            nameEn: "Hypno Doom-shroom",
            parentsZh: "魅惑菇 × 毁灭菇",
            tier: .gold,
            sunCost: 250,
            cooldownSeconds: 38.0,
            maxHP: 300,
            attackDamage: 1200,
            attackInterval: 0,
            shopCoinPrice: 3500,
            dualTraitSummary: "日夜瞬发免唤醒（平地留25秒弹坑）！引爆5×5迷幻核爆造成1200重伤，并将幸存非Boss僵尸集体魅惑反水！",
            almanacLore: "粉紫色的蘑菇云升起那一刻，没被炸飞的僵尸全都彻底忘记了自己为什么来吃脑子。"
        ),
        // 7
        HybridPlantSpec(
            id: .garlicChomper,
            nameZh: "大蒜花",
            nameEn: "Garlic Chomper",
            parentsZh: "大蒜 × 大嘴花",
            tier: .white,
            sunCost: 100,
            cooldownSeconds: 7.5,
            maxHP: 650,
            attackDamage: 900,
            attackInterval: 9.0,
            dualTraitSummary: "9秒极速咀嚼一口秒杀普通/路障/铁桶僵尸；咀嚼期间或遇巨人啃咬时强制令僵尸熏臭换行并中毒减速！",
            almanacLore: "一口一个小朋友，嚼不动的大块头闻一口蒜味也得捂着鼻子乖乖滚去隔壁赛道。"
        ),
        // 8
        HybridPlantSpec(
            id: .dualCactus,
            nameZh: "双发仙人掌",
            nameEn: "Dual Cactus",
            parentsZh: "双发射手 × 仙人掌",
            tier: .white,
            sunCost: 125,
            cooldownSeconds: 7.5,
            maxHP: 350,
            attackDamage: 26,
            attackInterval: 1.35,
            dualTraitSummary: "每次连射2枚高爆穿透尖刺，每枚可穿透3名僵尸并瞬间击落空中气球僵尸。",
            almanacLore: "换上双联装刺针发射管后，再密集的铁门阵和气球编队都成了串糖葫芦。"
        ),
        // 9
        HybridPlantSpec(
            id: .winterMelonFume,
            nameZh: "寒冰西瓜喷菇",
            nameEn: "Winter-Melon Fume-shroom",
            parentsZh: "冰西瓜投手 × 大喷菇",
            tier: .white,
            sunCost: 275,
            cooldownSeconds: 10.0,
            maxHP: 400,
            attackDamage: 45,
            attackInterval: 1.6,
            dualTraitSummary: "日夜无休！喷射5格穿透极寒冰雾（无视铁门前盾）并同步抛砸1颗寒冰西瓜溅射群体减速50%。",
            almanacLore: "近有穿盾冰雾洗礼，远有重型冰瓜砸头，铁桶铁门复合僵尸最痛恨的噩梦组合。"
        ),
        // 10
        HybridPlantSpec(
            id: .burgerShooter,
            nameZh: "汉堡王射手",
            nameEn: "Burger King Shooter",
            parentsZh: "向日葵 × 坚果 × 冰火西瓜杨桃仙人掌八合一",
            tier: .gold,
            sunCost: 150,
            cooldownSeconds: 15.0,
            maxHP: 1600,
            attackDamage: 32,
            attackInterval: 1.45,
            sunProdAmount: 25,
            sunProdInterval: 22.0,
            shopCoinPrice: 4500,
            dualTraitSummary: "150阳光全能战神！1600厚血+产阳光银币+每次狂射9枚随机混合弹幕（火球/冰瓜/黄油/星镖/冰刺）！",
            almanacLore: "双层牛肉、芝士、生菜、番茄外加八种重型植物基因——潜艇伟伟迷杂交宇宙当之无愧的性价比之神！"
        ),
        // 11
        HybridPlantSpec(
            id: .squashNut,
            nameZh: "窝瓜坚果",
            nameEn: "Squash Wall-nut",
            parentsZh: "窝瓜 × 坚果墙",
            tier: .white,
            sunCost: 125,
            cooldownSeconds: 22.0,
            maxHP: 4000,
            attackDamage: 1800,
            attackInterval: 0,
            dualTraitSummary: "4000生命坚固阻挡，血量低于30%或遭车辆/巨人重击时瞬间化作暴怒窝瓜腾空压扁本格全部僵尸！",
            almanacLore: "平时老老实实挨啃，一旦触及底线立刻跳起来给你泰山压顶——千万别把老实坚果逼急了。"
        ),
        // 12
        HybridPlantSpec(
            id: .frostTallNut,
            nameZh: "高冰果",
            nameEn: "Tall-Ice-nut",
            parentsZh: "高坚果 × 寒冰菇 × 机枪冰豆",
            tier: .gold,
            sunCost: 275,
            cooldownSeconds: 28.0,
            maxHP: 8000,
            attackDamage: 20,
            attackInterval: 1.5,
            blocksVaultAndPogo: true,
            shopCoinPrice: 3200,
            dualTraitSummary: "8000血硬抗8次巨人重锤/冰车碾压！有敌时每1.5秒连射6枚寒冰豆，阵亡瞬间冰封全屏僵尸！",
            almanacLore: "矗立如冰川巨墙的高冰果不仅能扛八锤不倒，张嘴就是六连发寒冰弹幕，倒下还要拉全屏陪葬冰封。"
        ),
        // 13
        HybridPlantSpec(
            id: .goldMagnetNut,
            nameZh: "吸金磁坚果",
            nameEn: "Gold-Magnet Nut",
            parentsZh: "吸金磁 × 磁力菇 × 坚果墙",
            tier: .white,
            sunCost: 125,
            cooldownSeconds: 22.0,
            maxHP: 4000,
            attackDamage: 180,
            attackInterval: 6.0,
            dualTraitSummary: "4000血肉盾 + 自动吸取全场钱币钻石 + 每6秒剥夺最多3件金属防具（铁门/铁桶/矿工镐/跳跳杆）化作高伤金币弹幕！",
            almanacLore: "收钱、缴械、挨揍三位一体，铁桶僵尸走到它面前秒变秃头。"
        ),
        // 14
        HybridPlantSpec(
            id: .goldenMelonPult,
            nameZh: "黄金西瓜投手",
            nameEn: "Golden Melon-pult",
            parentsZh: "西瓜投手 × 黄金聚宝盆",
            tier: .gold,
            sunCost: 325,
            cooldownSeconds: 15.0,
            maxHP: 800,
            attackDamage: 95,
            attackInterval: 2.3,
            shopCoinPrice: 3800,
            dualTraitSummary: "每次连抛2颗纯金重瓜！命中随机触发【冰瓜减速 / 狂爆100阳光 / 瞬间碎甲 / 魅惑策反 / 掉落金币】多重神效！",
            almanacLore: "双发纯金大西瓜砸下去，不是爆一地阳光金币就是直接把铁桶砸碎，欧皇之选！"
        ),
        // 15
        HybridPlantSpec(
            id: .hologramProjector,
            nameZh: "全息卡牌投影",
            nameEn: "Holo-Seed Projector",
            parentsZh: "未来全息棱镜 × 模仿者",
            tier: .diamond,
            sunCost: 150,
            cooldownSeconds: 25.0,
            maxHP: 1000,
            unchewableGround: true,
            shopDiamondPrice: 8,
            dualTraitSummary: "虚影免啃咬免碾压！每在场1株使非钻卡植物阳光消耗立减25（可叠加），并每8秒为3×3友军充能回血！",
            almanacLore: "僵尸根本咬不到一团全息光影！多摆几台投影仪，金卡重武全部白菜价。"
        ),
        // 16
        HybridPlantSpec(
            id: .caishenMarigold,
            nameZh: "财神金盏花",
            nameEn: "Caishen Marigold",
            parentsZh: "财神爷金盏花 × 吸金磁射手",
            tier: .diamond,
            sunCost: 275,
            cooldownSeconds: 22.0,
            maxHP: 1000,
            attackDamage: 140,
            attackInterval: 2.8,
            shopDiamondPrice: 10,
            dualTraitSummary: "头戴乌纱财神帽！每2.8秒整行倾泻银币/金币/钻石高伤弹幕（60%银币群/30%金元宝/10%千伤蓝钻）并自动入账钱包！",
            almanacLore: "身穿大红财神官服的金盏花，发出的每一波钱币雨都是实打实的吨位级钞能力。"
        ),
        // 17
        HybridPlantSpec(
            id: .doomCobCannon,
            nameZh: "毁灭加农炮",
            nameEn: "Doom Cob Cannon",
            parentsZh: "玉米加农炮 × 毁灭菇",
            tier: .gold,
            sunCost: 500,
            cooldownSeconds: 32.0,
            maxHP: 2200,
            attackDamage: 1800,
            attackInterval: 13.5,
            shopCoinPrice: 6000,
            dualTraitSummary: "1×2双格重炮直种无需双玉米！前后双格共享受击箱、单株计费，自动或手动制导发射5×5洲际核弹且不留弹坑！",
            almanacLore: "省去两株玉米投手的繁琐铺垫，直接双格落位装填无污染毁灭核弹头——无尽模式镇场核武。"
        ),
        // 18
        HybridPlantSpec(
            id: .mysteryGiftBox,
            nameZh: "礼盒机",
            nameEn: "Mystery Gift Box",
            parentsZh: "潘多拉礼盒 × 百变芽",
            tier: .white,
            sunCost: 100,
            cooldownSeconds: 11.0,
            maxHP: 350,
            amphibious: true,
            dualTraitSummary: "种下0.8秒彩带爆开，原地随机变身成任意一款杂交植物（含汉堡王、毁灭加农炮、财神金盏花等金钻神卡）！",
            almanacLore: "只要100阳光就能搏一发500阳光的毁灭加农炮！搏一搏，单车变摩托！"
        ),
        // 19
        HybridPlantSpec(
            id: .sunScaredyShroom,
            nameZh: "阳光胆小菇",
            nameEn: "Sun Scaredy-shroom",
            parentsZh: "胆小菇 × 阳光菇",
            tier: .white,
            sunCost: 75,
            cooldownSeconds: 7.5,
            maxHP: 350,
            attackDamage: 22,
            attackInterval: 1.35,
            sunProdAmount: 25,
            sunProdInterval: 24.0,
            dualTraitSummary: "白天不睡觉！远程连射金色孢子并每24秒产25阳光；僵尸贴脸缩头时获得80%高额免伤！",
            almanacLore: "虽然害羞缩头，但缩在伞盖底下偷偷搓阳光外加硬扛铁桶僵尸啃咬的本事一流。"
        ),
        // 20
        HybridPlantSpec(
            id: .potPuffShroom,
            nameZh: "小盆菇",
            nameEn: "Pot Puff-shroom",
            parentsZh: "花盆 × 小喷菇",
            tier: .white,
            slotLayer: .base,
            sunCost: 0,
            cooldownSeconds: 7.5,
            maxHP: 300,
            attackDamage: 20,
            attackInterval: 1.4,
            dualTraitSummary: "0阳光免费屋顶底座！直接种在屋顶或草坪承载任意主力植物，自身还能不断喷射紫色孢子助战！",
            almanacLore: "屋顶关卡救世主：既省了花盆的25阳光，还白送一门永不眠的近防小钢炮。"
        ),
        // 21
        HybridPlantSpec(
            id: .peaLilyPad,
            nameZh: "豌豆睡莲",
            nameEn: "Pea Lily Pad",
            parentsZh: "睡莲 × 豌豆射手",
            tier: .white,
            slotLayer: .base,
            sunCost: 25,
            cooldownSeconds: 7.5,
            maxHP: 350,
            attackDamage: 20,
            attackInterval: 1.45,
            aquaticOnly: true,
            dualTraitSummary: "水路专属承载莲叶！头顶可继续种任意植物，底座自身每1.45秒自动发射豌豆痛击水路僵尸。",
            almanacLore: "泳池铺满豌豆睡莲那一刻，还没放主力射手，水鬼们就已经被打成了筛子。"
        ),
        // 22
        HybridPlantSpec(
            id: .sunPumpkinCactus,
            nameZh: "阳光南瓜掌",
            nameEn: "Sun Pumpkin Cactus",
            parentsZh: "南瓜头 × 双子向日葵 × 双发仙人掌",
            tier: .white,
            slotLayer: .pumpkin,
            sunCost: 225,
            cooldownSeconds: 22.0,
            maxHP: 4000,
            attackDamage: 26,
            attackInterval: 1.5,
            sunProdAmount: 50,
            sunProdInterval: 25.0,
            dualTraitSummary: "三合一神壳！4000血外层护甲 + 每25秒产50阳光 + 持续向前发射2枚穿透仙人掌尖刺！",
            almanacLore: "既当保镖又发双份工资还自带双管穿透刺，后排核心植物最渴望的五星级移动堡垒。"
        ),
        // 23
        HybridPlantSpec(
            id: .solarTwinSunflower,
            nameZh: "阳光向日葵",
            nameEn: "Solar Twin Sunflower",
            parentsZh: "双子向日葵 × 阳光菇",
            tier: .white,
            sunCost: 100,
            cooldownSeconds: 7.5,
            maxHP: 320,
            sunProdAmount: 40,
            sunProdInterval: 22.0,
            dualTraitSummary: "初始每22秒产出40阳光，存活45秒后耀斑觉醒，每20秒狂爆75点巨型黄金阳光！",
            almanacLore: "两颗小太阳手拉手长大，中期阳光直接溢出屏幕的超级发电站。"
        ),
        // 24
        HybridPlantSpec(
            id: .redEyeShroom,
            nameZh: "红眼菇",
            nameEn: "Red-Eye Hypno-shroom",
            parentsZh: "魅惑菇 × 红眼伽刚特尔基因",
            tier: .white,
            sunCost: 125,
            cooldownSeconds: 24.0,
            maxHP: 300,
            attackDamage: 1500,
            attackInterval: 0,
            dualTraitSummary: "任何啃下红眼菇的僵尸瞬间基因狂暴，直接变异成1只3500血己方红眼巨人向右横扫整条战线！",
            almanacLore: "路障僵尸咬了一口，下一秒提着电线杆把身后的冰车巨人锤飞了出去。"
        ),
        // 25
        HybridPlantSpec(
            id: .butterGloomShroom,
            nameZh: "黄油忧郁菇",
            nameEn: "Butter Gloom-shroom",
            parentsZh: "忧郁菇 × 玉米投手",
            tier: .white,
            sunCost: 225,
            cooldownSeconds: 14.0,
            maxHP: 550,
            attackDamage: 56,
            attackInterval: 1.5,
            dualTraitSummary: "无需唤醒直接种植！对周围3×3八方向连续四段喷射穿透重炮，每次30%概率糊上黄油定身3秒！",
            almanacLore: "泳池前排摆两朵黄油忧郁菇，路过的僵尸头上全是香喷喷的定身黄油块。"
        ),
        // 26
        HybridPlantSpec(
            id: .graveMineBuster,
            nameZh: "墓碑埋雷者",
            nameEn: "Grave Mine Buster",
            parentsZh: "墓碑吞噬者 × 阳光土豆雷",
            tier: .white,
            sunCost: 50,
            cooldownSeconds: 7.5,
            maxHP: 350,
            attackDamage: 1800,
            attackInterval: 0,
            sunProdAmount: 50,
            sunProdInterval: 0,
            dualTraitSummary: "种在墓碑上秒吞墓碑爆出50阳光+银币，并原地留下一颗立刻武装的1800伤高爆地雷（平地也可直种）！",
            almanacLore: "黑夜关卡的拆迁办主任，拆完违建墓碑顺手埋颗雷，服务极其周到。"
        ),
        // 27
        HybridPlantSpec(
            id: .frostBlover,
            nameZh: "寒冰三叶草",
            nameEn: "Frost Blover",
            parentsZh: "三叶草 × 寒冰菇",
            tier: .white,
            sunCost: 100,
            cooldownSeconds: 18.0,
            maxHP: 300,
            attackDamage: 80,
            attackInterval: 0,
            dualTraitSummary: "瞬发清场！吹飞全屏气球僵尸、驱散全场浓雾30秒，同时席卷暴风雪造成80全屏冰伤+冻结减速8秒！",
            almanacLore: "风扇一转就是西伯利亚寒流，迷雾和气球连夜买站票逃离后院。"
        ),
        // 28
        HybridPlantSpec(
            id: .solarPlantern,
            nameZh: "阳光灯笼草",
            nameEn: "Solar Plantern",
            parentsZh: "路灯花 × 向日葵",
            tier: .white,
            sunCost: 50,
            cooldownSeconds: 7.5,
            maxHP: 400,
            sunProdAmount: 25,
            sunProdInterval: 24.0,
            dualTraitSummary: "照亮周围5×5迷雾视野 + 每24秒产25阳光 + 赋予周围3×3植物20%攻击提速暖阳增益！",
            almanacLore: "迷雾夜里的金色小太阳灯，不仅照亮偷摸潜行的僵尸，还让队友干劲翻倍。"
        ),
        // 29
        HybridPlantSpec(
            id: .spikerockStarfruit,
            nameZh: "地刺杨桃",
            nameEn: "Spikerock Starfruit",
            parentsZh: "地刺 × 杨桃",
            tier: .white,
            sunCost: 175,
            cooldownSeconds: 7.5,
            maxHP: 300,
            attackDamage: 28,
            attackInterval: 1.35,
            unchewableGround: true,
            dualTraitSummary: "地底免啃咬！一键扎爆1辆冰车/投石车轮胎或承受1次巨人重砸，同时每1.35秒向五角星5个方向齐射穿透星镖！",
            almanacLore: "趴在地上让普通僵尸无处下嘴，五路星镖交叉火力更是把全屏编织成死亡弹幕网。"
        ),
        // 30
        HybridPlantSpec(
            id: .torchJalapenoBean,
            nameZh: "火炬辣椒豆",
            nameEn: "Torch Jalapeno Bean",
            parentsZh: "火爆辣椒 × 火炬树桩 × 咖啡豆",
            tier: .white,
            sunCost: 125,
            cooldownSeconds: 22.0,
            maxHP: 300,
            attackDamage: 1800,
            attackInterval: 0,
            dualTraitSummary: "种下瞬间烧穿整行造成1800灰烬伤害、彻底蒸发整行冰道，并留下持续7秒的高温烈焰地毯！",
            almanacLore: "冰车巨人刚铺好的溜冰场，火炬辣椒豆一脚油门直接改造成了火焰山铁板烧。"
        ),
        // 31
        HybridPlantSpec(
            id: .tacoPult,
            nameZh: "玉米卷投手",
            nameEn: "Crazy Taco-pult",
            parentsZh: "疯狂戴夫玉米卷 × 玉米西瓜投手",
            tier: .white,
            sunCost: 200,
            cooldownSeconds: 7.5,
            maxHP: 380,
            attackDamage: 68,
            attackInterval: 2.0,
            dualTraitSummary: "无视屋顶斜坡抛投旋转玉米卷，每发必定附带【定身黄油 / 辣酱范围爆燃 / 双倍芝士暴击】之一！",
            almanacLore: "戴夫忍痛捐出祖传秘制玉米卷配方，屋顶斜坡上的僵尸第一次尝到了被美食支配的恐惧。"
        ),
        // 32
        HybridPlantSpec(
            id: .gatlingTorchPea,
            nameZh: "机枪火炬豌豆",
            nameEn: "Gatling Torch Pea",
            parentsZh: "机枪射手 × 火炬树桩",
            tier: .gold,
            sunCost: 325,
            cooldownSeconds: 14.0,
            maxHP: 450,
            attackDamage: 55,
            attackInterval: 1.35,
            shopCoinPrice: 4000,
            dualTraitSummary: "头顶烈焰钢盔膛线，无需额外火炬，每1.35秒四连发紫红等离子火球（单发55穿甲溅射）！",
            almanacLore: "自带内燃增压枪管的四管加特林，单挑巨人僵尸只需几轮狂暴紫火齐射。"
        ),
        // 33
        HybridPlantSpec(
            id: .seaNutTorpedo,
            nameZh: "海坚果水雷",
            nameEn: "Sea-nut Torpedo",
            parentsZh: "缠绕水草 × 高坚果 × 海蘑菇",
            tier: .white,
            sunCost: 75,
            cooldownSeconds: 14.0,
            maxHP: 4800,
            attackDamage: 32,
            attackInterval: 1.3,
            aquaticOnly: true,
            blocksVaultAndPogo: true,
            dualTraitSummary: "水路直种4800血深海壁垒，拦截海豚跳跃、发射水泡孢子，首次被高危水怪贴近直接发射鱼雷秒杀目标！",
            almanacLore: "海豚骑士信心满满起跳，结果一头撞上海坚果深水鱼雷直接原地升天。"
        ),
        // 34
        HybridPlantSpec(
            id: .cryoSpikerock,
            nameZh: "冰晶地刺王",
            nameEn: "Cryo Spikerock",
            parentsZh: "地刺王 × 寒冰射手",
            tier: .white,
            sunCost: 150,
            cooldownSeconds: 12.0,
            maxHP: 900,
            attackDamage: 48,
            attackInterval: 0.75,
            unchewableGround: true,
            dualTraitSummary: "免啃咬9层冰晶地刺装甲！可硬抗9次冰车爆胎或巨人重锤，高频穿甲扎脚并持续施加50%冰霜减速。",
            almanacLore: "铺在火炬坚果或高冰果前面一格，任何敢停下来啃墙的僵尸脚底板都会结满冰碴子。"
        ),
        // 35
        HybridPlantSpec(
            id: .cherryRepeater,
            nameZh: "爆裂樱桃射手",
            nameEn: "Cherry Bomb Repeater",
            parentsZh: "樱桃炸弹 × 双发射手",
            tier: .gold,
            sunCost: 300,
            cooldownSeconds: 14.0,
            maxHP: 400,
            attackDamage: 85,
            attackInterval: 1.7,
            shopCoinPrice: 3600,
            dualTraitSummary: "每次连射2颗浓缩樱桃高爆弹，命中瞬间引发3×3十字范围爆破（单发85范围轰炸伤害）！",
            almanacLore: "把一次性樱桃炸弹改造成无限续航连发榴弹炮，密集尸潮的绝对清道夫。"
        ),
        // 36
        HybridPlantSpec(
            id: .hypnoPeashooter,
            nameZh: "魅惑射手",
            nameEn: "Hypno Peashooter",
            parentsZh: "魅惑菇 × 豌豆射手",
            tier: .white,
            sunCost: 175,
            cooldownSeconds: 10.0,
            maxHP: 320,
            attackDamage: 26,
            attackInterval: 1.45,
            dualTraitSummary: "发射迷幻粉紫催眠弹，每发命中拥有22%概率直接策反非Boss僵尸满血掉头为你作战！",
            almanacLore: "种一排魅惑射手，僵尸大军走着走着就变成了僵尸内战大型斗蛐蛐现场。"
        ),
        // 37
        HybridPlantSpec(
            id: .jalapenoNut,
            nameZh: "辣椒坚果",
            nameEn: "Jalapeno Wall-nut",
            parentsZh: "火爆辣椒 × 坚果墙",
            tier: .white,
            sunCost: 125,
            cooldownSeconds: 22.0,
            maxHP: 3800,
            attackDamage: 1800,
            attackInterval: 0,
            dualTraitSummary: "浑身滚烫反伤啃咬者，被啃破或碾碎瞬间引爆火爆辣椒烈焰，1800伤害焚尽整行僵尸与冰道！",
            almanacLore: "吃最辣的坚果，挨最狠的烧烤——亡语清场从不让人失望。"
        ),
        // 38
        HybridPlantSpec(
            id: .supremeVipNut,
            nameZh: "至尊VIP坚果",
            nameEn: "Supreme VIP Nut",
            parentsZh: "黄金坚果 × 双子向日葵 × 皇室护卫",
            tier: .diamond,
            sunCost: 150,
            cooldownSeconds: 20.0,
            maxHP: 6500,
            attackDamage: 120,
            attackInterval: 4.0,
            sunProdAmount: 50,
            sunProdInterval: 20.0,
            blocksVaultAndPogo: true,
            shopDiamondPrice: 12,
            dualTraitSummary: "戴皇冠墨镜的6500血不死金墙！每秒自愈90HP + 每20秒产50阳光与金币 + 每4秒释放皇室金光震退前方僵尸！",
            almanacLore: "充了戴夫至尊年费会员的黄金坚果，不仅打不动，还会一边回血一边往外撒阳光金币。"
        ),
        // 39
        HybridPlantSpec(
            id: .goldenMysteryBox,
            nameZh: "豪华金礼盒",
            nameEn: "Golden Mystery Box",
            parentsZh: "黄金盲盒 × 金卡基因库",
            tier: .gold,
            sunCost: 150,
            cooldownSeconds: 16.0,
            maxHP: 400,
            amphibious: true,
            shopCoinPrice: 2800,
            dualTraitSummary: "必出高阶主力或金卡/钻卡神级杂交植物（汉堡王/毁灭加农炮/高冰果/寒冰香蒲高权重），开盒立返25阳光！",
            almanacLore: "拒绝低星非酋体验！金色丝带解开的瞬间，必定是一张足以逆转战局的王牌。"
        ),
        // 40
        HybridPlantSpec(
            id: .diamondSunflower,
            nameZh: "钻石向日葵",
            nameEn: "Diamond Prism Sunflower",
            parentsZh: "钻石棱镜 × 阳光向日葵 × 激光豆",
            tier: .diamond,
            sunCost: 150,
            cooldownSeconds: 20.0,
            maxHP: 450,
            attackDamage: 70,
            attackInterval: 2.5,
            sunProdAmount: 50,
            sunProdInterval: 20.0,
            shopDiamondPrice: 10,
            dualTraitSummary: "每20秒同时产出50阳光+金币（20%概率直接产出璀璨蓝钻），并折射棱镜激光穿透本行全部僵尸！",
            almanacLore: "通体由蓝钻切割而成的至臻向日葵，阳光、黄金、钻石与穿透激光四重丰收。"
        )
    ]

    public static let allZombies: [HybridZombieSpec] = [
        // 1
        HybridZombieSpec(
            id: .hybridBrowncoat,
            nameZh: "杂交领带先锋",
            nameEn: "Hybrid Browncoat",
            hybridFormulaZh: "普通僵尸 × 狂热基因",
            baseHP: 270,
            speedCellsPerSec: 0.24,
            dpsBite: 100,
            threatWeight: 1,
            traitSummary: "杂交尸潮先锋步兵，移速略快于原版，成群结队试探防线。",
            almanacLore: "换上红色条纹领带的先遣僵尸，虽然单兵好欺负，但永远不要低估杂交尸潮的数量。"
        ),
        // 2
        HybridZombieSpec(
            id: .coneheadPeaZombie,
            nameZh: "路障豌豆僵尸",
            nameEn: "Conehead Pea Zombie",
            hybridFormulaZh: "路障僵尸 × 豌豆射手",
            baseHP: 270,
            helmetArmorHP: 370,
            speedCellsPerSec: 0.23,
            dpsBite: 100,
            threatWeight: 2,
            traitSummary: "头戴370血路障盔，长着豌豆射手脑袋，边走边每2.2秒向我方植物发射敌方豌豆！",
            almanacLore: "植物僵尸与路障防具的初次联姻，远距离就能把没套盾的向日葵点成残血。"
        ),
        // 3
        HybridZombieSpec(
            id: .bucketScreenDoorZombie,
            nameZh: "铁桶门板复合僵尸",
            nameEn: "Bucket Screen-Door Zombie",
            hybridFormulaZh: "铁桶僵尸 × 铁栅门僵尸",
            baseHP: 270,
            helmetArmorHP: 1100,
            shieldArmorHP: 1100,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.22,
            dpsBite: 110,
            threatWeight: 4,
            traitSummary: "前举1100血铁栅门吸收平射子弹，头顶1100血钢桶抵御高空投手，总计2470有效生命！",
            almanacLore: "以前铁栅门怕投手、铁桶怕火力，现在他把两件装备全焊在了身上——唯有穿透、灰烬或吸金磁坚果可破！"
        ),
        // 4
        HybridZombieSpec(
            id: .flagFrenzyZombie,
            nameZh: "摇旗狂暴先锋",
            nameEn: "Flag Frenzy Zombie",
            hybridFormulaZh: "旗帜僵尸 × 辣椒加速",
            baseHP: 350,
            helmetArmorHP: 200,
            speedCellsPerSec: 0.34,
            dpsBite: 120,
            threatWeight: 2,
            traitSummary: "每大波尸潮领军旗手，鼓舞本行全体僵尸移速提升25%！",
            almanacLore: "高举印有脑子与礼盒徽记的破烂红旗，他一出场就意味着真正的杂交狂潮来了。"
        ),
        // 5
        HybridZombieSpec(
            id: .poleVaultingNutZombie,
            nameZh: "撑杆坚果僵尸",
            nameEn: "Pole-Vaulting Nut Zombie",
            hybridFormulaZh: "撑杆跳僵尸 × 坚果头套",
            baseHP: 500,
            helmetArmorHP: 650,
            speedCellsPerSec: 0.42,
            dpsBite: 110,
            threatWeight: 3,
            traitSummary: "顶着650血坚果头盔高速助跑，撑杆跃过第一株低矮植物直扑后排（高冰果/VIP坚果可拦截）！",
            almanacLore: "戴上坚果壳练习田径后，普通豌豆很难在他起跳前拦下这位跨栏冠军。"
        ),
        // 6
        HybridZombieSpec(
            id: .newspaperGatlingZombie,
            nameZh: "读报机枪僵尸",
            nameEn: "Newspaper Gatling Zombie",
            hybridFormulaZh: "读报僵尸 × 机枪射手",
            baseHP: 450,
            shieldArmorHP: 400,
            speedCellsPerSec: 0.20,
            dpsBite: 180,
            threatWeight: 4,
            traitSummary: "报纸完好时慢步前行；报纸被打碎瞬间红温暴走，移速翻倍并疯狂连射机枪豌豆扫射防线！",
            almanacLore: "千万别在他还没填完报纸上的杂交数独时打碎他的报纸——红温大爷端起四管机枪谁也挡不住！"
        ),
        // 7
        HybridZombieSpec(
            id: .frostFootballZombie,
            nameZh: "寒冰橄榄球僵尸",
            nameEn: "Frost Football Zombie",
            hybridFormulaZh: "橄榄球僵尸 × 寒冰铁甲",
            baseHP: 350,
            helmetArmorHP: 1600,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.44,
            dpsBite: 140,
            chillImmune: true,
            threatWeight: 5,
            traitSummary: "1600血寒冰合金战盔+极速冲锋，完全免疫冰冻减速，啃咬植物时使其结霜攻速减半！",
            almanacLore: "身披极地特种防寒球衣的全明星四分卫，寒冰射手打在他身上就像在给他搓澡降温。"
        ),
        // 8
        HybridZombieSpec(
            id: .flameDiscoZombie,
            nameZh: "火焰迪斯科僵尸",
            nameEn: "Flame Disco Zombie",
            hybridFormulaZh: "舞王僵尸 × 火炬烈焰",
            baseHP: 600,
            helmetArmorHP: 400,
            speedCellsPerSec: 0.25,
            dpsBite: 110,
            chillImmune: true,
            threatWeight: 5,
            traitSummary: "脚踏烈焰灯球太空步推进，每8秒在上下前后四格召唤火焰伴舞僵尸并融化周围寒冰效果！",
            almanacLore: "爆炸头里藏着永不熄灭的迪斯科火球，只要舞王还在场上，热辣伴舞团就源源不断。"
        ),
        // 9
        HybridZombieSpec(
            id: .flameBackupDancer,
            nameZh: "火焰伴舞僵尸",
            nameEn: "Flame Backup Dancer",
            hybridFormulaZh: "伴舞僵尸 × 小型火爆辣椒",
            baseHP: 320,
            speedCellsPerSec: 0.26,
            dpsBite: 100,
            chillImmune: true,
            threatWeight: 2,
            traitSummary: "由火焰迪斯科召唤登场，浑身烈火免疫减速，死亡瞬间发生烈焰自爆灼伤本格植物（180伤害）！",
            almanacLore: "哪怕倒下也要拉垫背的热情舞者，无套盾脆皮植物贴脸击杀他时可得小心烫手。"
        ),
        // 10
        HybridZombieSpec(
            id: .duckyBucketDiver,
            nameZh: "鸭子铁桶水兵",
            nameEn: "Ducky Bucket Diver",
            hybridFormulaZh: "鸭子救生圈 × 潜水铁桶僵尸",
            baseHP: 320,
            helmetArmorHP: 1100,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.26,
            dpsBite: 110,
            aquaticOnly: true,
            threatWeight: 3,
            traitSummary: "水路重装突击兵，半潜水中减少平射受击判定并顶着1100血防锈铁桶推进！",
            almanacLore: "套着小黄鸭泳圈却戴着重型防弹钢桶，后院泳池里最硬核的两栖蛙人。"
        ),
        // 11
        HybridZombieSpec(
            id: .armoredDolphinRider,
            nameZh: "铁桶海豚骑士",
            nameEn: "Armored Dolphin Rider",
            hybridFormulaZh: "海豚骑士僵尸 × 铁桶重甲",
            baseHP: 500,
            helmetArmorHP: 900,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.48,
            dpsBite: 120,
            aquaticOnly: true,
            threatWeight: 4,
            traitSummary: "骑乘机械装甲僵尸海豚极速冲刺，跃过第一株水路植物直取后排（海坚果水雷/高冰果可拦截）！",
            almanacLore: "连胯下的海豚都焊上了护额钢板，专为撕裂泳池防线而生。"
        ),
        // 12
        HybridZombieSpec(
            id: .peaZomboni,
            nameZh: "豌豆冰车僵尸",
            nameEn: "Pea Turret Zomboni",
            hybridFormulaZh: "雪橇冰车僵尸 × 双发机枪炮塔",
            baseHP: 1350,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.22,
            dpsBite: 2000,
            isVehicle: true,
            chillImmune: true,
            threatWeight: 6,
            traitSummary: "免疫冰缓！沿途铺设寒冰滑道、直接碾碎非地刺植物，车顶双联豌豆机炮每1.6秒远程轰击我方植物！",
            almanacLore: "开着造雪机还嫌不够过瘾，又在引擎盖上架了一挺双联豌豆机关炮——地刺杨桃与火炬辣椒豆的头号目标。"
        ),
        // 13
        HybridZombieSpec(
            id: .frostBobsledSquad,
            nameZh: "雪橇冰霜队",
            nameEn: "Frost Bobsled Squad",
            hybridFormulaZh: "四人雪橇小队 × 寒冰护盾",
            baseHP: 650,
            helmetArmorHP: 450,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.38,
            dpsBite: 220,
            isVehicle: true,
            chillImmune: true,
            threatWeight: 5,
            traitSummary: "四人组团乘装甲雪橇高速滑入战场，雪橇载具破碎瞬间4名独立冰霜队员集体跳车散开围攻！",
            almanacLore: "紧跟在豌豆冰车与冰车巨人身后的冬奥会夺冠热门，打爆雪橇只是开始，四个冰霜壮汉齐啃才是硬仗。"
        ),
        // 14
        HybridZombieSpec(
            id: .blindBoxZombie,
            nameZh: "盲盒僵尸",
            nameEn: "Mystery Blind-Box Zombie",
            hybridFormulaZh: "玩偶匣小丑僵尸 × 未知惊喜盲盒",
            baseHP: 520,
            helmetArmorHP: 350,
            speedCellsPerSec: 0.30,
            dpsBite: 110,
            threatWeight: 5,
            traitSummary: "头顶巨型问号盲盒推进！本体倒下瞬间礼盒炸裂，随机开出1~2只未知僵尸（最高可开出冰车或武装巨人）！",
            almanacLore: "杂交版最具节目效果的惊喜制造机：你永远不知道打爆这只盲盒后跳出来的是普通领带还是红眼大爹！"
        ),
        // 15
        HybridZombieSpec(
            id: .balloonBomberZombie,
            nameZh: "气球轰炸僵尸",
            nameEn: "Balloon Bomber Zombie",
            hybridFormulaZh: "气球僵尸 × 空投炸弹兵",
            baseHP: 380,
            helmetArmorHP: 200,
            speedCellsPerSec: 0.32,
            dpsBite: 100,
            isFlying: true,
            threatWeight: 4,
            traitSummary: "乘防弹红气球无视地面防线悬空飞行，每3.5秒向正下方植物投掷空投小炸弹（仙人掌/香蒲/三叶草可击落）！",
            almanacLore: "没有防空植物就敢打浓雾和屋顶？气球轰炸兵会教你什么叫制空权。"
        ),
        // 16
        HybridZombieSpec(
            id: .armoredDiggerZombie,
            nameZh: "铁盔矿工小鬼",
            nameEn: "Armored Digger Zombie",
            hybridFormulaZh: "矿工僵尸 × 铁桶小鬼",
            baseHP: 420,
            helmetArmorHP: 700,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.34,
            dpsBite: 120,
            threatWeight: 4,
            traitSummary: "潜入地下高速挖穿整条草坪，从第1列破土而出反向偷袭后排生产植物（地刺杨桃/寒冰香蒲/忧郁菇克星）！",
            almanacLore: "戴着双层矿工钢盔从后排钻出来那一刻，没有准备的后排向日葵发出了绝望尖叫。"
        ),
        // 17
        HybridZombieSpec(
            id: .pogoShieldZombie,
            nameZh: "跳跳铁门僵尸",
            nameEn: "Pogo Shield Zombie",
            hybridFormulaZh: "跳跳僵尸 × 铁栅门",
            baseHP: 500,
            shieldArmorHP: 800,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.38,
            dpsBite: 110,
            threatWeight: 4,
            traitSummary: "怀抱800血铁栅门踩着弹簧杆连续跳过普通植物，唯有高冰果、VIP坚果或吸金磁坚果能令其强制下马！",
            almanacLore: "左手铁栅门挡子弹，脚下弹簧杆跳防线，专治各种花里胡哨的低矮阵型。"
        ),
        // 18
        HybridZombieSpec(
            id: .cryoCatapultZombie,
            nameZh: "冰瓜投石车僵尸",
            nameEn: "Cryo-Melon Catapult",
            hybridFormulaZh: "投石车僵尸 × 冰西瓜发射器",
            baseHP: 1100,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.20,
            dpsBite: 1800,
            isVehicle: true,
            chillImmune: true,
            threatWeight: 6,
            traitSummary: "停驻在右侧远端，每2.5秒抛射寒冰西瓜重炮优先轰击我方后排植物并冰封减速，弹尽后碾压推进！",
            almanacLore: "抢走了冰西瓜投手的图纸装在投石车上，专门远程定点爆破你的后排核心。"
        ),
        // 19
        HybridZombieSpec(
            id: .armoredGargantuar,
            nameZh: "武装伽刚特尔",
            nameEn: "Armored Gargantuar",
            hybridFormulaZh: "伽刚特尔 × 重装铁桶战甲",
            baseHP: 3000,
            helmetArmorHP: 1500,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.17,
            dpsBite: 2200,
            threatWeight: 8,
            traitSummary: "3000本体+1500重型钢盔巨无霸！一锤砸扁普通植物，生命过半时向我方后排远投1只装甲小鬼！",
            almanacLore: "好不容易找到了能戴在他巨大脑袋上的特大号铁桶，现在一发灰烬炸弹连他的帽子都掀不掉。"
        ),
        // 20
        HybridZombieSpec(
            id: .zomboniGargantuar,
            nameZh: "冰车巨人",
            nameEn: "Zomboni Gargantuar",
            hybridFormulaZh: "伽刚特尔 × 雪橇造冰车",
            baseHP: 3600,
            helmetArmorHP: 1200,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.20,
            dpsBite: 2500,
            isVehicle: true,
            chillImmune: true,
            threatWeight: 9,
            traitSummary: "杂交版压迫感天花板！推着造雪滚筒边走边铺冰道、免疫冰冻，重锤附带寒冰震荡波冻结3格植物并召唤雪橇队！",
            almanacLore: "当伽刚特尔考取了造雪冰车驾照，整条赛道瞬间化作凛冬地狱。"
        ),
        // 21
        HybridZombieSpec(
            id: .redEyeGargantuar,
            nameZh: "红眼武装伽刚特尔",
            nameEn: "Red-Eye Doom Gargantuar",
            hybridFormulaZh: "红眼伽刚特尔 × 橄榄球黑曜重甲",
            baseHP: 5200,
            helmetArmorHP: 1800,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.24,
            dpsBite: 3000,
            chillImmune: false,
            threatWeight: 10,
            traitSummary: "7000总血量狂暴战神！双目赤红高速突进，重锤引发紫黑冲击波，半血时直接向后排空投2只盲盒僵尸！",
            almanacLore: "泳池无尽模式后期的终极试金石，唯有毁灭加农炮与汉堡王齐射方能正面抗衡。"
        ),
        // 22
        HybridZombieSpec(
            id: .hybridZombossMech,
            nameZh: "杂交僵王博士机甲",
            nameEn: "Dr. Zomboss Hybrid Mech",
            hybridFormulaZh: "埃德加僵王机甲 × 冰火盲盒核心",
            baseHP: 26000,
            helmetArmorHP: 4000,
            hasMetallicArmor: true,
            speedCellsPerSec: 0.0,
            dpsBite: 5000,
            chillImmune: true,
            threatWeight: 25,
            traitSummary: "30000总血量终极Boss！交替俯冲重踏、口吐碾行寒冰巨球（火系可破）与烈焰巨球（冰系可破），并批量空投冰车巨人与盲盒军团！",
            almanacLore: "僵王博士偷学了潜艇伟伟迷的全部杂交论文，给巨型机甲装上了冰火反应堆与全自动盲盒空投舱！"
        )
    ]

    public static let plantByID: [HybridPlantID: HybridPlantSpec] = {
        Dictionary(uniqueKeysWithValues: allPlants.map { ($0.id, $0) })
    }()

    public static let zombieByID: [HybridZombieID: HybridZombieSpec] = {
        Dictionary(uniqueKeysWithValues: allZombies.map { ($0.id, $0) })
    }()

    public static func plant(_ id: HybridPlantID) -> HybridPlantSpec {
        plantByID[id]!
    }

    public static func zombie(_ id: HybridZombieID) -> HybridZombieSpec {
        zombieByID[id]!
    }

    public static var starterUnlockedPlants: Set<HybridPlantID> {
        [
            .peaSunflower, .sunBean, .torchNut, .sunPotatoMine,
            .garlicChomper, .dualCactus, .potPuffShroom, .peaLilyPad
        ]
    }
}
