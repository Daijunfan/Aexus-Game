import Foundation

public struct Realm: Sendable {
  public let name, english, landmark, boss, weather: String
  public let start, end: Int
  public static let all: [Realm] = [
    .init(
      name: "林间村落", english: "ELDERWOOD", landmark: "白桦渡口", boss: "苔角巨灵", weather: "金叶", start: 1,
      end: 8),
    .init(
      name: "荒芜墓地", english: "HOLLOW CAIRN", landmark: "守夜人墓园", boss: "挽钟女王", weather: "冷雨",
      start: 9, end: 16),
    .init(
      name: "焦土战场", english: "CINDER MARCH", landmark: "赤烬山口", boss: "熔炉暴君", weather: "余烬",
      start: 17, end: 25),
    .init(
      name: "寒冰要塞", english: "FROSTHOLD", landmark: "极光之门", boss: "霜冠守望者", weather: "飞雪", start: 26,
      end: 33),
    .init(
      name: "幽暗沼泽", english: "MIREVEIL", landmark: "萤灯湿地", boss: "泥沼猎骑", weather: "流萤", start: 34,
      end: 41),
    .init(
      name: "末日魔城", english: "DUSK CITADEL", landmark: "落日王座", boss: "灰烬大君", weather: "血灰",
      start: 42, end: 50),
  ]
}

public struct UnitType: Sendable {
  public let id, role, tier, cost: Int
  public let name, trait: String
  public let power, health, reach, interval, speed: Double
  public static let all: [UnitType] = {
    let names = [
      [
        "狂战士", "重盾卫", "长矛兵", "精灵弓手", "火枪手", "冰法师", "火法师", "圣职医师", "巨锤骑兵", "攻城弩车", "荆棘祭司", "夜行游侠",
        "荒原狼骑", "符炮工匠",
      ],
      [
        "破阵斧卫", "铁壁卫士", "裂甲枪兵", "森语长弓", "燧发猎人", "霜纹术士", "灰烬学者", "圣堂牧师", "金鬃重骑", "龙牙弩车", "古木萨满",
        "影刃斥候", "月牙狼骑", "炼金炮师",
      ],
      [
        "血誓领主", "王庭圣盾", "天锋枪将", "星落神射", "雷鸣铳帅", "极夜冰巫", "熔心贤者", "曙光主教", "风暴领骑", "破城天弩", "翡翠先知",
        "鸦羽猎王", "凛冬狼王", "陨星重炮",
      ],
    ]
    let traits = [
      "损血时挥斧更猛", "举盾吸收正面伤害", "长枪贯穿后排", "远距快速射击", "铳弹穿甲重击", "冰弹减速敌人", "火球溅射灼烧", "为受伤同伴治疗", "冲锋击退敌军",
      "重弩贯穿纵队", "毒棘持续侵蚀", "每三箭一次暴击", "快骑扰乱与眩晕", "炮击大范围溅射",
    ]
    let stats: [(Int, Double, Double, Double, Double, Double)] = [
      (45, 15, 102, 5, 0.8, 7), (60, 9, 210, 5, 1.1, 4), (52, 19, 98, 10, 1.15, 6),
      (52, 12, 68, 34, 1, 6),
      (78, 36, 72, 31, 1.9, 5), (74, 14, 70, 28, 1.35, 5), (84, 24, 65, 25, 1.65, 5),
      (69, 15, 75, 27, 1.45, 5),
      (88, 29, 140, 7, 1.35, 11), (108, 45, 125, 43, 2.25, 3), (75, 15, 80, 30, 1.4, 6),
      (74, 13, 78, 32, 0.78, 8),
      (80, 18, 124, 6, 0.88, 13), (120, 52, 130, 39, 2.7, 3),
    ]
    return (0..<42).map { i in
      let r = i % 14
      let t = i / 14
      let s = stats[r]
      let m = 1 + Double(t) * 0.48
      return UnitType(
        id: i, role: r, tier: t, cost: s.0 + t * 35, name: names[t][r], trait: traits[r],
        power: s.1 * m, health: s.2 * m, reach: s.3 + Double(t), interval: s.4, speed: s.5)
    }
  }()
}

public struct Rune: Sendable {
  public let id: Int
  public let name, detail: String
  public let cooldown: Double
  public var passive: Bool { cooldown == 0 }
  public static let all: [Rune] = [
    ("雷锤飞掷", "投向落点，击退附近敌军", 3.5), ("连锁闪电", "雷霆击中全战线敌军", 14), ("战吼狂暴", "全军八秒内加速攻击", 17),
    ("寒冰新星", "冻结目标区域四秒", 10), ("宝石护盾", "七秒内保护魔法宝石", 17), ("陨火术", "灼烧一片战场", 9),
    ("英灵疗愈", "恢复英雄与全军生命", 14), ("碎岩震击", "眩晕并击退近身敌人", 7), ("逐风冲锋", "冲向落点并打击沿途敌人", 6),
    ("猎手齐射", "箭雨覆盖指定区域", 8), ("亡魂收割", "处决虚弱敌人", 11), ("黎明号角", "在前线增援两名战士", 20),
    ("铁腕", "提高英雄普攻伤害", 0), ("盾墙", "提高军团减伤", 0), ("赏金", "击败敌人获得更多金币", 0), ("古树祝福", "周期治疗英雄", 0),
    ("鹰眼", "增加军团射程", 0), ("寒铁", "延长寒冰减速时间", 0), ("火种", "提高持续灼烧伤害", 0), ("迅捷", "缩短挥锤间隔", 0),
    ("战地军需", "降低招募费用", 0), ("回响", "缩短主动技能冷却", 0), ("誓约", "增加宝石生命上限", 0), ("狂风", "加快英雄行进速度", 0),
  ].enumerated().map {
    Rune(id: $0.offset, name: $0.element.0, detail: $0.element.1, cooldown: Double($0.element.2))
  }
}

public struct Gear: Codable, Equatable, Sendable {
  public var slot, rarity, rank: Int
  public static let slots = ["战锤", "护甲", "符石", "军旗"]
  public static let qualities = ["铁铸", "精制", "史诗", "传奇"]
  public static let effects = ["英雄锤击", "全军护甲", "符文威力", "军团伤害"]
  public var name: String { Self.qualities[rarity] + Self.slots[slot] }
  public var bonus: Double { Double((rarity + 1) * 6 + rank * 3) / 100 }
  public var forgeCost: Int { 55 + rank * 35 + rarity * 20 }
  public var salvage: Int { 22 + rarity * 22 + rank * 12 }
}
public struct Stage: Sendable {
  public let number, realm, count, pattern: Int
  public let isBoss: Bool
  public let cadence, scale: Double
  public init(_ number: Int, endless: Bool = false) {
    self.number = max(1, number)
    let local = endless ? (self.number - 1) % 50 + 1 : min(50, self.number)
    realm = Realm.all.firstIndex { $0.end >= local } ?? 5
    isBoss = endless ? self.number % 8 == 0 : local == Realm.all[realm].end
    pattern = (local * 7 + realm * 3) % 11
    count = 7 + min(self.number, 140) / 2 + pattern % 3
    cadence = max(0.36, 1.40 - Double(min(self.number, 110)) * 0.010)
    scale = 1 + Double(self.number - 1) * 0.067
  }
  public func enemy(_ index: Int) -> Int {
    if isBoss && index == count - 1 { return 51 + realm }
    let deck = [
      [0, 0, 1, 2, 0, 3], [1, 2, 0, 3, 4, 2], [2, 4, 1, 5, 0, 4], [3, 2, 5, 6, 1, 3],
      [4, 1, 7, 3, 6, 0], [5, 6, 2, 7, 4, 3],
    ][realm]
    return 43 + deck[(index + pattern + index / 4) % deck.count]
  }
}
