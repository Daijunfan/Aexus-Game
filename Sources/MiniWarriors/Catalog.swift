import Foundation

struct Dice {
  var state: UInt64
  mutating func next() -> UInt64 {
    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    var x = state
    x ^= x >> 29
    return x &* 0x9E37_79B9_7F4A_7C15
  }
  mutating func pick(_ n: Int) -> Int { Int(next() % UInt64(max(1, n))) }
  mutating func unit() -> Float { Float(next() >> 40) / 16_777_216 }
}
enum Corps: Int, CaseIterable, Codable {
  case foot, pike, guardUnit, horse, rider, bow, bolt, gun, mage, priest
  var title: String { ["剑步", "长枪", "重盾", "重骑", "游骑", "长弓", "劲弩", "火枪", "奥法", "圣牧"][rawValue] }
  var ranks: [String] {
    [
      ["剑士", "誓约剑卫", "狮心近卫"], ["枪兵", "白蜡长枪", "王庭方阵"], ["盾卫", "塔盾卫士", "铁壁禁军"],
      ["侍骑", "披甲骑士", "圣杯重骑"], ["轻骑", "林地游骑", "疾风猎骑"], ["弓手", "紫杉长弓", "星羽神射"],
      ["弩兵", "绞盘劲弩", "破城弩卫"], ["铳手", "燧发枪兵", "鹰眼火枪"], ["学徒", "星辉术士", "天穹贤者"],
      ["修士", "随军祭司", "黎明主教"],
    ][rawValue]
  }
  var prey: [Corps] {
    [
      [.pike, .gun], [.horse, .rider], [.bow, .gun], [.foot, .bolt], [.mage, .priest],
      [.pike, .mage], [.guardUnit, .horse], [.guardUnit, .horse], [.guardUnit, .foot],
      [.mage, .bolt],
    ][rawValue]
  }
  var hp: Float { [91, 83, 148, 130, 89, 65, 72, 69, 60, 74][rawValue] }
  var reach: Float { [15, 22, 14, 19, 87, 145, 119, 109, 103, 96][rawValue] }
  var speed: Float { [29, 26, 21, 48, 46, 26, 23, 22, 23, 25][rawValue] }
  var power: Float { [14, 17, 12, 18, 12, 13, 18, 22, 21, 10][rawValue] }
  var interval: Float { [0.84, 1.02, 1.08, 1.18, 0.88, 1.08, 1.44, 1.66, 1.55, 1.22][rawValue] }
  var mounted: Bool { self == .horse || self == .rider }
  func counter(_ other: Corps) -> Float {
    prey.contains(other) ? 1.55 : (other.prey.contains(self) ? 0.84 : 1)
  }
}
enum Rite: Int, CaseIterable { case meteor, charge, ward, volley, heal, frost, rally, pierce }
enum Gift: Int, CaseIterable {
  case vigor, fury, swiftness, haste, leech, thorns, shelter, precision
}
struct Champion {
  let id: Int, name: String, english: String, corps: Corps, stars: Int, skill: String, rite: Rite,
    oath: String, gift: Gift
  var force: Float { Float(13 + (id * 7) % 14 + stars * 3) }
  var radius: Float { Float(45 + (id * 13) % 42) }
  var cooldown: Float { Float(8 + id % 7) }
  var passive: String {
    ["生命提升", "打击增强", "行军加速", "攻击加速", "命中吸血", "近身反伤", "全队减伤", "精准重击"][gift.rawValue]
  }
  var giftRate: Float { Float(8 + (id * 3) % 13) / 100 }
}
let champions: [Champion] = {
  let rows: [(String, String, Corps, Int, String, Rite, String, Gift)] = [
    ("梅林", "Merlin", .mage, 4, "天陨星雨", .meteor, "占星术", .precision),
    ("兰斯洛特", "Lancelot", .horse, 4, "湖光突击", .charge, "白马誓约", .swiftness),
    ("亚瑟", "Arthur", .foot, 4, "王剑号令", .rally, "圆桌誓言", .vigor),
    ("理查", "Richard", .guardUnit, 4, "狮心铁壁", .ward, "狮王甲胄", .thorns),
    ("卡特", "Carter", .gun, 4, "赤隼齐射", .pierce, "校准机簧", .precision),
    ("屋大维", "Octavius", .pike, 4, "鹰旗方阵", .ward, "百夫长", .shelter),
    ("巴尔萨扎", "Balthazar", .mage, 4, "暮星爆裂", .meteor, "黑曜之心", .leech),
    ("希尔达", "Hilda", .horse, 4, "霜狼践踏", .frost, "北地血脉", .vigor),
    ("威廉", "William", .rider, 4, "征服者驰射", .volley, "逐风骑术", .haste),
    ("阿喀琉斯", "Achilles", .pike, 4, "破晓神枪", .pierce, "不朽之怒", .fury),
    ("奥蕾莉亚", "Aurelia", .priest, 4, "晨曦圣泉", .heal, "光之庇佑", .shelter),
    ("西尔维娅", "Sylvia", .bow, 3, "蔷薇箭雨", .volley, "林间足音", .swiftness),
    ("罗薇娜", "Rowena", .bolt, 4, "鸦羽贯甲", .pierce, "黑羽瞄准", .precision),
    ("加雷斯", "Gareth", .pike, 3, "青矛突围", .charge, "坚韧", .vigor),
    ("塞德里克", "Cedric", .foot, 3, "猩红战吼", .rally, "双刃", .haste),
    ("摩根娜", "Morgana", .mage, 4, "寒鸦霜幕", .frost, "月蚀", .leech),
    ("伊索尔德", "Isolde", .priest, 4, "白蔷薇之祷", .heal, "纯净誓言", .haste),
    ("罗兰", "Roland", .horse, 3, "象牙号角", .charge, "山隘勇士", .fury),
    ("碧翠丝", "Beatrice", .bow, 4, "猎后之令", .rally, "翠羽", .precision),
    ("邓肯", "Duncan", .guardUnit, 3, "高地壁垒", .ward, "铜墙", .shelter),
    ("阿拉里克", "Alaric", .pike, 3, "铁荆长枪", .pierce, "铁刺", .thorns),
    ("芙蕾雅", "Freya", .priest, 3, "金穗祝福", .heal, "泉涌", .vigor),
    ("索恩", "Thorne", .rider, 3, "棘林奔袭", .charge, "山猫步", .swiftness),
    ("艾莲娜", "Elena", .mage, 3, "绯红焰轮", .meteor, "余烬", .fury),
    ("马格努斯", "Magnus", .foot, 3, "雷霆战歌", .rally, "怒涛", .thorns),
    ("佩林", "Perrin", .bolt, 3, "碎甲矢", .pierce, "快弦", .haste),
    ("布兰", "Bran", .guardUnit, 3, "黑铁守望", .ward, "守誓", .vigor),
    ("莱拉", "Lyra", .rider, 3, "月轮飞矢", .volley, "狼群步", .swiftness),
    ("奥斯温", "Oswin", .pike, 3, "冬青壁垒", .ward, "密林守卫", .thorns),
    ("赛莉娅", "Celia", .priest, 3, "群星治愈", .heal, "星屑", .shelter),
    ("罗德里克", "Roderick", .horse, 3, "奔雷铁蹄", .charge, "雷霆", .fury),
    ("奈莎", "Nessa", .bow, 3, "鹰羽暴雨", .volley, "苍鹰之眼", .precision),
    ("赫克托尔", "Hector", .guardUnit, 4, "城门不落", .ward, "守城者", .shelter),
    ("贞德", "Joan", .foot, 4, "百合战旗", .rally, "圣火", .vigor),
    ("阿塔兰忒", "Atalanta", .bow, 4, "金苹果之箭", .pierce, "猎神恩典", .haste),
    ("布伦希尔德", "Brynhild", .horse, 4, "虹桥冲锋", .charge, "瓦尔基里", .leech),
    ("达芬奇", "Leonardo", .gun, 4, "星盘火炮", .meteor, "发条", .precision),
    ("特里斯坦", "Tristan", .bolt, 4, "哀歌连弩", .volley, "游侠", .haste),
    ("帕拉塞尔苏斯", "Paracelsus", .priest, 4, "贤者之露", .heal, "点金术", .leech),
    ("维多利亚", "Victoria", .gun, 3, "王冠排枪", .pierce, "军工学", .fury),
    ("菲奥娜", "Fiona", .rider, 3, "薄雾缰绳", .frost, "疾风", .swiftness),
    ("戈德弗里", "Godfrey", .guardUnit, 4, "十字圣盾", .ward, "苦修", .thorns),
    ("安格斯", "Angus", .gun, 3, "灰烬礼炮", .meteor, "火药学", .haste),
    ("泰蕾莎", "Teresa", .priest, 3, "铃兰福音", .heal, "善牧", .vigor),
    ("埃斯特", "Esther", .bolt, 3, "银月冰矢", .frost, "静候", .precision),
    ("鲍德温", "Baldwin", .foot, 4, "沙海凯歌", .rally, "白面王", .shelter),
    ("埃达", "Edda", .mage, 3, "符文雪暴", .frost, "冰镜", .thorns),
    ("贝奥武夫", "Beowulf", .foot, 4, "屠龙裂地", .charge, "英雄诗篇", .leech),
  ]
  return rows.enumerated().map { i, r in
    Champion(
      id: i, name: r.0, english: r.1, corps: r.2, stars: r.3, skill: r.4, rite: r.5, oath: r.6,
      gift: r.7)
  }
}()
let realms = ["翡翠海岸", "白鹿林地", "暮光山隘", "赤岩边境", "霜冠高原", "余烬王座"]
let favoredCorps: [Corps] = [.rider, .bow, .pike, .gun, .guardUnit, .mage]
let bosses = ["黑帆公爵", "荆棘女王", "灰隼统领", "赤岩暴君", "冰誓领主", "余烬皇帝"]
let places = ["雾港", "旧驿道", "银杏坡", "修道院", "渡鸦桥", "日落哨", "月桂谷", "断剑丘", "双塔关", "白石营", "王道", "王城"]
struct Stage {
  let number: Int
  var chapter: Int { (number - 1) / 12 }
  var local: Int { (number - 1) % 12 }
  var boss: Bool { local == 11 }
  var title: String { boss ? bosses[chapter] : places[local] }
  var threat: Float { 0.77 + Float(number - 1) * 0.011 }
  static let all = (1...72).map { Stage(number: $0) }
}
struct Doctrine {
  let name: String, ids: [Int]
  let slots: [Int]
}
let doctrines: [Doctrine] = {
  let names = [
    "铁砧长枪", "圣杯楔阵", "林间箭幕", "王庭禁卫", "陨星议会", "白马侧翼", "十字铁壁", "破盾枪线", "霜冠双翼", "晨祷方阵", "鹰旗军团", "火药纵队",
    "疾风游猎", "黑羽狙击", "狮王重锤", "暮光咒阵", "百合先锋", "银弩回廊", "余烬骑枪", "圣泉守望", "月刃伏击", "山隘枪林", "北境突骑", "圆桌合阵",
  ]
  let cores = [
    5, 1, 11, 3, 0, 8, 41, 4, 7, 10, 9, 36, 22, 12, 2, 15, 33, 37, 30, 16, 27, 20, 35, 45,
  ]
  let allies = [
    3, 7, 18, 2, 10, 11, 21, 25, 46, 5, 3, 39, 34, 44, 1, 6, 16, 19, 4, 32, 40, 11, 17, 2,
  ]
  return names.indices.map { i in
    let core = cores[i]
    let ally = allies[i]
    let desired = [core, ally, core, ally, (i * 7 + 10) % 48, (i * 11 + 3) % 48, core, ally]
    var ids = [Int]()
    for id in desired {
      let matches = champions.filter { $0.corps == champions[id].corps && !ids.contains($0.id) }
      if !ids.contains(id) {
        ids.append(id)
      } else if !matches.isEmpty {
        ids.append(matches[(i + ids.count) % matches.count].id)
      } else {
        ids.append(champions.first { !ids.contains($0.id) }!.id)
      }
    }
    let order = [
      [4, 8, 13, 19, 1, 6, 12, 16], [9, 3, 13, 17, 0, 5, 11, 15], [1, 5, 10, 16, 4, 9, 14, 19],
      [4, 9, 14, 19, 2, 7, 12, 17],
    ]
    return Doctrine(name: names[i], ids: ids, slots: order[i % 4])
  }
}()
