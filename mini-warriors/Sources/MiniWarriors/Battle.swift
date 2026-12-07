import Foundation
import simd

typealias V2 = SIMD2<Float>
struct Warrior {
  var pos: V2, homeY: Float, hp: Float, maxHP: Float, power: Float, speed: Float, interval: Float
  var team: Int, squad: Int, champion: Int, corps: Corps, leader: Bool
  var target = -1, reload: Float = 0, swing: Float = 0, ward: Float = 0, haste: Float = 0,
    slow: Float = 0
  var push = V2.zero, marched: Float = 0
}
struct Record {
  let hero: Int, team: Int, slot: Int
  var dealt: Float = 0, taken: Float = 0, healed: Float = 0, kills = 0, alive = 0
}
enum EffectKind { case arrow, shot, magic, cut, meteor, ring, ice, banner, number, charge, ward }
struct Effect {
  let kind: EffectKind, from: V2, to: V2, life: Float, value: Int
  var age: Float = 0
}
struct SectorGrid {
  static let width = 20, height = 13
  var cells = Array(repeating: [Int](), count: width * height)
  static func sector(_ pos: V2) -> (Int, Int) {
    (max(0, min(width - 1, Int(pos.x) / 60)), max(0, min(height - 1, Int(pos.y) / 60)))
  }
  mutating func rebuild(_ fighters: [Warrior]) {
    for i in cells.indices { cells[i].removeAll(keepingCapacity: true) }
    for i in fighters.indices where fighters[i].hp > 0 {
      let (x, y) = Self.sector(fighters[i].pos)
      cells[y * Self.width + x].append(i)
    }
  }
}
final class Battle {
  var fighters = [Warrior](), records = [Record](), leaders = [Int](), spells = [Float]()
  var grid = SectorGrid(), dice: Dice, time: Float = 0, tick = 0, living = [0, 0],
    initial = [0, 0], morale: Float = 55
  var effects = [Effect](), soundBits = 0, winner: Int?, spellName = "", spellUntil: Float = 0
  let region: Int?
  init(
    left: [Muster], right: [Muster], strength: Float, boss: Bool, seed: UInt64, region: Int? = nil
  ) {
    self.region = region
    dice = Dice(state: seed)
    for side in 0...1 {
      for (order, m) in (side == 0 ? left : right).enumerated() where m.quantity > 0 {
        let hero = champions[m.hero]
        let c = hero.corps
        let squad = records.count
        let factor = (1 + Float(m.grade) * 0.20 + m.gear) * (side == 1 ? strength : 1)
        records.append(Record(hero: hero.id, team: side, slot: m.slot, alive: m.quantity))
        leaders.append(fighters.count)
        spells.append(3 + Float(order % 7) * 0.57)
        let cols = max(3, Int(ceil(sqrt(Double(m.quantity)) * 0.95)))
        for k in 0..<m.quantity {
          let isHero = k == 0
          let major = side == 1 && boss && order == 0 && isHero
          let j = Float(k % cols) - Float(cols - 1) / 2
          let unitX = Float(72 + m.slot % 5 * 73) + j * 10.0 + dice.unit() * 8
          let depth = Float(k / cols) - Float((m.quantity - 1) / cols) * 0.5
          let y = min(624, max(135, Float(182 + m.slot / 5 * 131) + depth * 11 + dice.unit() * 9))
          let x = side == 0 ? unitX : 1200 - unitX
          let hp =
            c.hp * factor * (isHero ? (major ? 12.0 : 4.0) : 1)
            * (hero.gift == .vigor ? 1 + hero.giftRate : 1)
          let climate: Float = region.map { favoredCorps[$0] == c ? 1.12 : 1 } ?? 1
          let attack =
            c.power * climate * factor * (isHero ? (major ? 4 : 2.0) : 1)
            * (hero.gift == .fury ? 1 + hero.giftRate : 1)
          let speed = c.speed * (hero.gift == .swiftness ? 1 + hero.giftRate : 1)
          let interval = c.interval / (hero.gift == .haste ? 1 + hero.giftRate : 1)
          var w = Warrior(
            pos: V2(x, y), homeY: y, hp: hp, maxHP: hp, power: attack,
            speed: speed * (0.91 + dice.unit() * 0.18), interval: interval, team: side,
            squad: squad, champion: hero.id, corps: c, leader: isHero)
          w.reload = dice.unit() * interval
          fighters.append(w)
        }
        living[side] += m.quantity
      }
    }
    initial = living
    grid.rebuild(fighters)
  }
  func choose(_ i: Int) -> Int {
    let w = fighters[i]
    let (cx, cy) = SectorGrid.sector(w.pos)
    var best = -1
    var cost = Float.greatestFiniteMagnitude
    for ring in 0..<20 {
      for y in max(0, cy - ring)...min(12, cy + ring) {
        for x in max(0, cx - ring)...min(19, cx + ring) where max(abs(cx - x), abs(cy - y)) == ring
        {
          for j in grid.cells[y * 20 + x] where fighters[j].team != w.team && fighters[j].hp > 0 {
            let v = fighters[j]
            let d = v.pos - w.pos
            var score = (d.x * d.x + d.y * d.y * 1.85) / w.corps.counter(v.corps)
            if w.corps.mounted && v.corps.reach > 50 { score *= 0.73 }
            score += abs(v.pos.y - w.homeY) * 26
            if score < cost {
              cost = score
              best = j
            }
          }
        }
      }
      if best >= 0 && Float(max(0, ring - 1) * 60) * Float(max(0, ring - 1) * 60) > cost * 2.3 {
        break
      }
      if best >= 0 && ring >= 3 { break }
    }
    return best
  }
  func separation(_ i: Int) -> V2 {
    let w = fighters[i]
    let (x, y) = SectorGrid.sector(w.pos)
    var push = V2.zero
    for j in grid.cells[y * 20 + x] where j != i && fighters[j].team == w.team && fighters[j].hp > 0
    {
      let delta = w.pos - fighters[j].pos
      let d = simd_length_squared(delta)
      if d < 73 && d > 0.02 { push += delta * (1 / sqrt(d) - 0.117) }
    }
    return push * 12
  }
  func woundedAlly(_ i: Int) -> Int? {
    let w = fighters[i]
    let (cx, cy) = SectorGrid.sector(w.pos)
    var best: Int?
    var ratio: Float = 0.98
    for y in max(0, cy - 2)...min(12, cy + 2) {
      for x in max(0, cx - 2)...min(19, cx + 2) {
        for j in grid.cells[y * 20 + x] where fighters[j].team == w.team && fighters[j].hp > 0 {
          let v = fighters[j]
          let fraction = v.hp / v.maxHP
          if fraction < ratio && simd_distance_squared(v.pos, w.pos) < 125 * 125 {
            best = j
            ratio = fraction
          }
        }
      }
    }
    return best
  }
  func fx(_ kind: EffectKind, _ from: V2, _ to: V2, _ life: Float, _ value: Int = 0) {
    if effects.count < 1100 || (kind == .meteor && effects.count < 1400) {
      effects.append(Effect(kind: kind, from: from, to: to, life: life, value: value))
    }
  }
  func heal(_ j: Int, by i: Int, amount: Float) {
    guard fighters[j].hp > 0 else { return }
    let actual = min(amount, fighters[j].maxHP - fighters[j].hp)
    fighters[j].hp += actual
    records[fighters[i].squad].healed += actual
  }
  func wound(_ j: Int, by i: Int, raw: Float, cheats: Cheats, reflect: Bool = false) {
    let v = fighters[j]
    let a = fighters[i]
    guard v.hp > 0, !(cheats.immortal && v.team == 0) else { return }
    let h = champions[v.champion]
    let shield: Float = v.ward > 0 ? 0.46 : 1
    let dealt = min(v.hp, max(0, raw * shield * (h.gift == .shelter ? 1 - h.giftRate : 1)))
    fighters[j].hp = max(0, v.hp - dealt)
    records[v.squad].taken += dealt
    records[a.squad].dealt += dealt
    if fighters[j].hp == 0 {
      living[v.team] -= 1
      records[v.squad].alive -= 1
      records[a.squad].kills += 1
    }
    if !reflect {
      let giver = champions[a.champion]
      if giver.gift == .leech { heal(i, by: i, amount: dealt * giver.giftRate) }
      if h.gift == .thorns && a.corps.reach < 35 {
        wound(i, by: j, raw: dealt * h.giftRate, cheats: cheats, reflect: true)
      }
    }
  }
  func invoke(_ rite: Rite, by i: Int, at p: V2, power: Float, radius: Float, cheats: Cheats) {
    let team = fighters[i].team
    let allied = [.heal, .ward, .rally].contains(rite)
    let kind: EffectKind
    switch rite {
    case .meteor: kind = .meteor
    case .volley: kind = .arrow
    case .heal: kind = .ring
    case .frost: kind = .ice
    case .rally: kind = .banner
    case .ward: kind = .ward
    case .charge: kind = .charge
    case .pierce: kind = .shot
    }
    if rite == .meteor || rite == .volley {
      for n in 0..<(rite == .meteor ? 8 : 24) {
        let q = p + V2((dice.unit() - 0.5) * radius * 1.7, (dice.unit() - 0.5) * radius * 1.4)
        fx(
          kind, q + V2(rite == .meteor ? 110 : -130, -100 - Float(n % 4) * 15), q,
          0.65 + Float(n % 6) * 0.09)
      }
    } else {
      fx(kind, allied ? p : fighters[i].pos, p, 0.85)
    }
    switch rite {
    case .meteor: soundBits |= 8
    case .charge: soundBits |= 2
    case .heal: soundBits |= 16
    case .volley: soundBits |= 4
    default: break
    }
    if rite == .meteor || rite == .volley {
      impacts.append(
        Impact(
          source: i, at: p, radius: radius, power: power,
          deadline: time + (rite == .meteor ? 0.50 : 0.36)))
      return
    }
    for j in fighters.indices
    where fighters[j].hp > 0 && (fighters[j].team == team) == allied
      && simd_distance_squared(p, fighters[j].pos) <= radius * radius
    {
      switch rite {
      case .heal: heal(j, by: i, amount: power)
      case .ward: fighters[j].ward = 4.5
      case .rally: fighters[j].haste = 5
      default:
        wound(j, by: i, raw: power, cheats: cheats)
        if rite == .frost { fighters[j].slow = 4 }
        if rite == .charge { fighters[j].pos.x += team == 0 ? 7 : -7 }
      }
    }
  }
  func cast(_ index: Int, free: Bool) -> Bool {
    guard (0...2).contains(index), winner == nil, free || morale >= 30,
      let i = leaders.first(where: { fighters[$0].team == 0 && fighters[$0].hp > 0 })
        ?? fighters.firstIndex(where: { $0.team == 0 && $0.hp > 0 })
    else { return false }
    let target = fighters.indices.filter {
      fighters[$0].team == (index == 2 ? 0 : 1) && fighters[$0].hp > 0
    }
    guard !target.isEmpty else { return false }
    var point = V2.zero
    for j in target { point += fighters[j].pos }
    point /= Float(target.count)
    let j = target.min {
      simd_distance_squared(fighters[$0].pos, point)
        < simd_distance_squared(fighters[$1].pos, point)
    }!
    if !free { morale -= 30 }
    invoke(
      [.meteor, .volley, .heal][index], by: i, at: fighters[j].pos, power: [41, 28, 34][index],
      radius: [108, 145, 122][index], cheats: liveCheats)
    spellName = ["流星火雨", "万箭齐发", "圣光涟漪"][index]
    spellUntil = time + 1.4
    return true
  }
  struct Impact { let source: Int, at: V2, radius: Float, power: Float, deadline: Float }
  var impacts = [Impact]()
  var liveCheats = Cheats()
  func advance(_ dt: Float, cheats: Cheats) {
    guard winner == nil else { return }
    liveCheats = cheats
    tick += 1
    time += dt
    morale = cheats.morale ? 100 : min(100, morale + dt * 2.1)
    for impact in impacts where impact.deadline <= time {
      let team = fighters[impact.source].team
      for j in fighters.indices
      where fighters[j].hp > 0 && fighters[j].team != team
        && simd_distance_squared(fighters[j].pos, impact.at) <= impact.radius * impact.radius
      {
        wound(j, by: impact.source, raw: impact.power, cheats: cheats)
        if j % 37 == 0 { fx(.number, fighters[j].pos, fighters[j].pos, 0.65, Int(impact.power)) }
      }
    }
    impacts.removeAll { $0.deadline <= time }
    for e in effects.indices { effects[e].age += dt }
    effects.removeAll { $0.age >= $0.life }
    if tick % 6 == 1 { grid.rebuild(fighters) }
    for i in fighters.indices where fighters[i].hp > 0 {
      let v = fighters[i]
      var t = v.target
      if (i + tick) % 25 == 0 || t < 0 || fighters[t].hp <= 0 {
        t = choose(i)
        fighters[i].target = t
      }
      guard t >= 0 else { continue }
      let diff = fighters[t].pos - v.pos
      let distance = max(0.01, simd_length(diff))
      if (i + tick) % 8 == 0 { fighters[i].push = separation(i) }
      fighters[i].ward = max(0, v.ward - dt)
      fighters[i].slow = max(0, v.slow - dt)
      fighters[i].haste = max(0, v.haste - dt)
      fighters[i].reload = max(0, v.reload - dt * (v.haste > 0 ? 1.55 : 1))
      fighters[i].swing = max(0, v.swing - dt)
      if v.corps == .priest && fighters[i].reload <= 0 && (i + tick) % 4 == 0,
        let j = woundedAlly(i)
      {
        heal(j, by: i, amount: v.power * 1.8)
        fighters[i].reload = v.interval
        fighters[i].swing = 0.3
        if i % 5 == 0 { fx(.ring, v.pos, fighters[j].pos, 0.54) }
        continue
      }
      var motion = v.push
      if distance > v.corps.reach {
        motion +=
          diff / distance * v.speed * (v.slow > 0 ? 0.48 : 1)
          * (v.corps.mounted && distance > 70 ? 1.24 : 1)
        fighters[i].marched += v.speed * dt
      } else if fighters[i].reload <= 0 {
        fighters[i].reload = v.interval * (0.94 + dice.unit() * 0.12)
        fighters[i].swing = 0.33
        let h = champions[v.champion]
        let critical = h.gift == .precision && dice.unit() < h.giftRate
        var hit =
          v.power * v.corps.counter(fighters[t].corps) * (critical ? 1.9 : 1)
          * (0.9 + dice.unit() * 0.22)
        if v.corps.mounted && v.marched > 48 {
          hit *= 1.65
          fx(.charge, v.pos, fighters[t].pos, 0.4)
          soundBits |= 2
        }
        fighters[i].marched = 0
        wound(t, by: i, raw: hit, cheats: cheats)
        let kind: EffectKind =
          v.corps == .gun
          ? .shot
          : v.corps == .mage || v.corps == .priest ? .magic : v.corps.reach > 35 ? .arrow : .cut
        if kind != .cut || i % 5 == 0 {
          fx(kind, v.pos, fighters[t].pos, kind == .arrow ? 0.52 : 0.23)
        }
        if i % 43 == 0 || (v.leader && dice.pick(3) == 0) {
          fx(.number, fighters[t].pos, fighters[t].pos, 0.74, Int(hit))
        }
        if i % 17 == 0 { soundBits |= kind == .arrow ? 4 : 1 }
      }
      fighters[i].pos = simd_clamp(v.pos + motion * dt, V2(20, 116), V2(1180, 643))
    }
    for k in leaders.indices {
      let i = leaders[k]
      let v = fighters[i]
      guard v.hp > 0 else { continue }
      spells[k] -= dt
      guard spells[k] <= 0 else { continue }
      let h = champions[v.champion]
      let ally = [Rite.heal, .rally, .ward].contains(h.rite)
      let t = v.target
      guard ally || (t >= 0 && simd_distance(v.pos, fighters[t].pos) < 190) else { continue }
      invoke(
        h.rite, by: i, at: ally ? v.pos : fighters[t].pos, power: h.force, radius: h.radius,
        cheats: cheats)
      switch h.id {
      case 0, 6:
        let q = fighters[t].pos + V2(h.id == 0 ? 18 : -20, 12)
        impacts.append(
          Impact(
            source: i, at: q, radius: h.radius * 0.76, power: h.force * 0.55, deadline: time + 0.92)
        )
        fx(.meteor, q + V2(66, -110), q, 1.32)
      case 1, 9:
        let vector = fighters[t].pos - v.pos
        let distance = max(1, simd_length(vector))
        fighters[i].pos += vector / distance * min(30, distance)
        fighters[i].ward = 1.8
      case 2:
        for j in fighters.indices where fighters[j].squad == k {
          heal(j, by: i, amount: h.force * 0.42)
        }
      case 3:
        fighters[i].ward = 9
        heal(i, by: i, amount: h.force * 1.4)
      case 4:
        if fighters[t].hp > 0 {
          wound(
            t, by: i, raw: h.force * (fighters[t].corps == .guardUnit ? 2.4 : 1.2), cheats: cheats)
        }
      case 5:
        for j in fighters.indices where fighters[j].squad == k { fighters[j].haste = 2.4 }
      case 7: fighters[i].haste = 4.8
      case 8:
        fighters[i].reload = 0
        fighters[i].haste = 3.8
      default: break
      }
      spells[k] = h.cooldown
    }
    if living.contains(0) || time >= 150 {
      let a = Float(living[0]) / Float(max(1, initial[0]))
      let b = Float(living[1]) / Float(max(1, initial[1]))
      winner = a > b ? 0 : 1
    }
  }
}
