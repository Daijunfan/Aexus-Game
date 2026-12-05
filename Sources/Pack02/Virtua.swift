import Foundation
import OldGamesArcadeCore

final class VirtuaBout: ArcadeGame, ArcadeAudioSource {
    private let sounds = ArenaSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.take() }
    enum Move: Int {
        case free, jab, palm, sweep, throwHold
        var start: Int {
            switch self { case .free: return 0; case .jab: return 7; case .palm: return 15; case .sweep: return 19; case .throwHold: return 10 }
        }
        var recovery: Int { self == .jab ? 13 : (self == .throwHold ? 30 : 24) }
    }
    final class Fighter {
        var x: Double
        var hp = 100, wins = 0, age = 0, stun = 0
        var recoil = 0.0
        var move = Move.free
        var guardUp = false, low = false
        init(_ x: Double) { self.x = x }
        func reset(_ at: Double) {
            x = at; hp = 100; age = 0; stun = 0; recoil = 0
            move = .free; guardUp = false; low = false
        }
    }
    let left = Fighter(407), right = Fighter(553)
    let difficulty: Int, edge: Double
    var outcome = Outcome.playing
    var score = 0, tick = 0, pause = 0, time = 5400
    var human = false, banner = "", notice = "", flash = 0
    init(_ level: Int) {
        difficulty = min(3,max(1,level))
        edge = [128.0,164,207][min(3,max(1,level))-1]
    }
    var stateKey: String {
        [left,right].map { "\(arenaNumber($0.x)),\($0.hp),\($0.wins),\($0.move.rawValue),\($0.guardUp),\($0.low)" }.joined(separator:"/") + " \(outcome.rawValue)"
    }
    func intent(_ f: Fighter, _ foe: Fighter, _ p: ArenaPad) {
        f.x += f.recoil; f.recoil *= 0.88
        if abs(f.recoil) < 0.04 { f.recoil = 0 }
        if f.stun > 0 { f.stun -= 1; f.guardUp = false; return }
        if f.move != .free {
            f.age += 1
            if f.age > f.move.start + f.move.recovery { f.move = .free; f.age = 0 }
            return
        }
        f.guardUp = p.altHeld; f.low = p.down
        if p.attack && p.altHeld { f.move = .throwHold }
        else if p.attack { f.move = p.down ? .sweep : (p.dx * (foe.x >= f.x ? 1 : -1) > 0 ? .palm : .jab) }
        else { f.x += p.dx * (f.guardUp ? 0.42 : 1.65) }
        if f.move != .free { f.age = 0; f.guardUp = false }
    }
    func connect(_ f: Fighter, _ foe: Fighter) {
        let m = f.move
        guard m != .free, f.age == m.start, f.stun == 0 else { return }
        let dir = foe.x >= f.x ? 1.0 : -1.0
        let reach = m == .throwHold ? 60.0 : (m == .jab ? 78 : 108)
        guard abs(foe.x-f.x) <= reach else { return }
        if m == .throwHold && (foe.move != .free || foe.stun > 0) { return }
        if m != .throwHold && foe.guardUp && (m == .sweep ? foe.low : (!foe.low || m == .palm)) {
            sounds.cue(590,0.045,1); foe.recoil = dir * 0.8; notice = "防御"; flash = 17; return
        }
        let damage = m == .jab ? 9 : (m == .throwHold ? 29 : 17)
        sounds.cue(m == .throwHold ? 86 : (m == .palm ? 134 : 205),0.09,3)
        foe.hp = max(0,foe.hp-damage)
        foe.stun = m == .jab ? 12 : 27
        foe.move = .free; foe.guardUp = false
        foe.recoil = dir * (m == .throwHold ? 8 : (m == .palm ? 5 : 2.7))
        if m == .throwHold { let start = f.x; f.x = foe.x; foe.x = start - dir*34; foe.recoil = -dir*6 }
        notice = m == .throwHold ? "背负投" : (m == .palm ? "掌底" : (m == .sweep ? "下段扫腿" : "直拳"))
        flash = 24
        if f === left { score += damage*10 }
    }
    func ai() -> ArenaPad {
        let dir = left.x >= right.x ? 1.0 : -1.0
        let gap = abs(left.x-right.x), phase = tick / max(15,37-difficulty*6)
        if gap > 93 { return ArenaPad(dx:dir) }
        if difficulty > 1 && left.move != .free && left.move != .throwHold && left.age < left.move.start && phase % 4 != 0 {
            return ArenaPad(down:left.move == .sweep,guarding:true)
        }
        if right.move == .free && tick % max(6,20-3*difficulty) == 0 {
            if gap < 61 && (left.guardUp || phase % 5 == 0) { return ArenaPad(attack:true,alt:true) }
            return ArenaPad(dx:phase % 3 == 1 ? dir : 0, down:phase % 4 == 2,attack:true)
        }
        return ArenaPad(dx:gap > 53 ? dir : 0,guarding:phase % 3 == 0)
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if ArenaPad.partnerJoined(input) { human = true }
        if pause > 0 {
            pause -= 1
            if pause == 0 { left.reset(407); right.reset(553); time = 5400; flash = 0 }
            return
        }
        tick += 1; time -= 1; flash = max(0,flash-1)
        let guest = human ? ArenaPad(input,second:true) : ai()
        intent(left,right,ArenaPad(input,second:false)); intent(right,left,guest)
        let delta = right.x-left.x
        if abs(delta) < 38 {
            let amount = (38-abs(delta))*0.5*(delta >= 0 ? 1.0 : -1.0)
            left.x -= amount; right.x += amount
        }
        if tick % 2 == 0 { connect(left,right); connect(right,left) }
        else { connect(right,left); connect(left,right) }
        let lOut = left.x < edge || left.x > 960-edge, rOut = right.x < edge || right.x > 960-edge
        if lOut || rOut || min(left.hp,right.hp) == 0 || time == 0 {
            if (lOut && rOut) || (!lOut && !rOut && left.hp == right.hp) {
                banner = "平局 · 本回合重赛"; pause = 90
                sounds.cue(392,0.14,1)
                return
            }
            let win = rOut || (!lOut && left.hp > right.hp)
            let victor = win ? left : right
            sounds.cue(win ? 740 : 215,0.2,1)
            victor.wins += 1
            banner = (win ? "一方" : "二方") + ((lOut || rOut) ? " · 场外胜" : " · 本胜")
            if victor.wins == 2 { outcome = win ? .won : .lost }
            else { pause = 90 }
        }
    }
    func draw(_ c: Canvas) {
        let skies: [UInt32] = [0x627e9b,0x715668,0x35586b]
        c.rect(0,0,960,540,skies[difficulty-1])
        c.circle(750,133,52,0xf3d394)
        for n in 0..<9 {
            let x = Double(n)*130-40
            PackFighterArt.polygon(c,[(x-120,294),(x,140+Double(n%3)*32),(x+145,296)],n%2==0 ? 0x476275 : 0x415669)
        }
        c.rect(0,296,960,160,0x375363)
        let far = edge+64
        PackFighterArt.polygon(c,[(far,309),(960-far,309),(990-edge,441),(edge-30,441)],0xdcc59a)
        PackFighterArt.polygon(c,[(edge-30,441),(990-edge,441),(973-edge,465),(edge-13,465)],0x765347)
        for n in 0...8 {
            let t = Double(n)/8
            c.line(far+(960-2*far)*t,310,edge-30+(1020-2*edge)*t,441,1,0x9e8b74)
        }
        for h in [329.0,354,387,424] { let t = (h-309)/132; c.line(far-94*t,h,960-far+94*t,h,2,0xb19b7e) }
        for f in [left,right] {
            let rival = f === left ? right : left, facing = rival.x >= f.x ? 1.0 : -1.0
            c.line(f.x-28,395,f.x+28,395,8,0x776656,0.47)
            let pose = f.move == .free ? 0.0 : max(0,1-Double(abs(f.age-f.move.start))/14)
            PackFighterArt.body(c,x:f.x,feet:395,facing:facing,color:f === left ? 0xeee7cf : 0x36456c,pose:pose,crouch:f.low ? 24 : 0)
            if f.move == .sweep { c.line(f.x,358,f.x+facing*(24+57*pose),381,13,0xb38967) }
            if f.guardUp { c.line(f.x+facing*19,302+(f.low ? 24 : 0),f.x+facing*27,328+(f.low ? 24 : 0),8,0xedbe9a) }
        }
        arenaBanner(c,name:"虚拟战士 2  /  VIRTUA FIGHTER",score:"\(left.wins)    ROUND    \(right.wins)      \(time/120)",hint:"方向移动 · 攻击出拳／前掌／下扫 · 副键防御 · 防御＋攻击投技")
        c.rect(34,70,300,12,0x343746); c.rect(34,70,3*Double(left.hp),12,0xf3cd7e)
        c.rect(626,70,300,12,0x343746); c.rect(926-3*Double(right.hp),70,3*Double(right.hp),12,0x74d2cf)
        if pause > 0 || outcome != .playing { c.rect(347,149,266,48,0x192438,0.92); c.text(banner,382,159,23,0xffdfac) }
        else if flash > 0 { c.text(notice,449,192,20,0xffe7ae) }
    }
}
