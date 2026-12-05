import Foundation
import OldGamesArcadeCore

final class BambooDuel: ArcadeGame, ArcadeAudioSource {
    private let sounds = ArenaSounds()
    func drainAudioEvents() -> [ArcadeTone] { sounds.take() }
    enum Form: Int, CaseIterable {
        case low, middle, high
        var label: String { ["低段","中段","上段"][rawValue] }
        var wind: Int { [13,10,21][rawValue] }
        var length: Double { [98,116,91][rawValue] }
    }
    final class Swordsman {
        var x: Double, face: Double
        var form: Form = .middle, cut: Form = .middle
        var motion = -1, lag = 0, dodge = 0, dodgeLock = 0
        var arm = false, leg = false, guardOn = false, connected = false
        init(_ x: Double,_ face: Double) { self.x=x; self.face=face }
    }
    let player = Swordsman(405,1), rival = Swordsman(555,-1)
    let level: Int
    var outcome = Outcome.playing, human = false, score = 0
    var tick = 0, flash = 0, words = "对峙", center = 480.0
    init(_ level: Int) { self.level = min(3,max(1,level)) }
    var stateKey: String {
        [player,rival].map { "\(arenaNumber($0.x)),\($0.form.rawValue),\($0.motion >= 0),\($0.arm),\($0.leg),\($0.guardOn),\($0.dodge > 0)" }.joined(separator:"/") + outcome.rawValue
    }
    func ai() -> ArenaPad {
        let gap = abs(player.x-rival.x), sign = player.x >= rival.x ? 1.0 : -1.0
        if gap > 108 { return ArenaPad(dx:sign) }
        let phase = (tick/(30-level*4))%9
        if player.motion >= 0 && (phase+level)%4 != 0 {
            return ArenaPad(up:player.cut == .high, down:player.cut == .low,alt:player.cut == .middle && rival.form != .middle,guarding:true)
        }
        if rival.lag > 0 && level == 3 && gap < 90 { return ArenaPad(dx:-sign,alt:true) }
        let fire = tick%(31-level*6)==0
        let guess = player.leg || phase > 6 ? Form.middle : (phase > 2 ? Form.high : Form.low)
        if guess == .middle && rival.form != .middle { return ArenaPad(alt:true) }
        return ArenaPad(dx:gap > 81 ? sign : 0, up:guess == .high,down:guess == .low,attack:fire)
    }
    func act(_ a: Swordsman,_ foe: Swordsman,_ pad: ArenaPad) {
        a.face = foe.x >= a.x ? 1 : -1
        a.dodgeLock = max(0,a.dodgeLock-1); a.lag = max(0,a.lag-1)
        if a.dodge > 0 { a.dodge -= 1; a.x -= a.face*(a.leg ? 1.3 : 3.05) }
        a.guardOn = false
        if a.motion >= 0 {
            a.motion += 1
            if a.motion > a.cut.wind + (a.arm ? 32 : 20) { a.motion = -1 }
        } else if a.lag == 0 && a.dodge == 0 {
            if pad.down { a.form = .low }
            else if pad.up { a.form = .high }
            else if pad.alt && abs(pad.dx)<0.1 { a.form = .middle }
            a.guardOn = pad.altHeld
            if pad.alt && pad.dx*a.face < 0 && a.dodgeLock == 0 {
                a.dodge = 12; a.dodgeLock = a.leg ? 95 : 58
            } else if pad.attack {
                sounds.cue(357,0.04,3); a.cut = a.form; a.motion = 0; a.connected = false; a.guardOn = false
            } else {
                let speed = (a.leg ? 0.69 : 1.75)*(a.guardOn ? 0.48 : 1)
                a.x += pad.dx * speed
            }
        }
        let bound = [76.0,140,210][level-1]
        a.x = min(960-bound,max(bound,a.x))
    }
    func strike(_ a: Swordsman,_ b: Swordsman) {
        guard outcome == .playing, a.motion >= a.cut.wind, a.motion <= a.cut.wind+3, !a.connected, b.dodge == 0 else { return }
        let gap = abs(a.x-b.x)
        guard gap < a.cut.length-(a.arm ? 17 : 0) else { return }
        a.connected = true
        center = (a.x+b.x)*0.5; flash = 33
        if b.guardOn && b.form == a.cut {
            sounds.cue(942,0.09,1); a.lag = 16; b.x += a.face*9; a.motion = -1; words = "锷迫 · 架开"
            return
        }
        if b.motion >= 0 && b.motion < b.cut.wind && b.cut == a.cut && b.motion+4 >= b.cut.wind {
            a.lag = 22; b.lag = 22; a.motion = -1; b.motion = -1; words = "交锋"; return
        }
        let opening = b.lag > 0 || (b.motion > b.cut.wind+3)
        let decisive = (a.cut == .middle && (opening || b.leg || b.arm))
                     || (a.cut == .high && (opening || b.arm)) || (a.cut == .low && b.leg)
        if decisive {
            sounds.cue(111,0.25,2); words = "一本"; outcome = a === player ? .won : .lost
            if a === player { score += max(300,1200-tick/12) }
        } else {
            sounds.cue(218,0.07,3)
            if a.cut == .low { b.leg = true; words = "步法受限" }
            else { b.arm = true; words = "剑势受限" }
            b.lag = 23; b.motion = -1; b.x += a.face*16
            if a === player { score += 180 }
        }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        human = human || ArenaPad.partnerJoined(i); tick += 1; flash = max(0,flash-1)
        let cpu = human ? ArenaPad(i,second:true) : ai()
        act(player,rival,ArenaPad(i,second:false)); act(rival,player,cpu)
        let gap = rival.x-player.x
        if abs(gap)<39 {
            let push = (39-abs(gap))*(gap>=0 ? 0.5 : -0.5)
            player.x -= push; rival.x += push
        }
        if tick%2 == 0 { strike(player,rival); strike(rival,player) }
        else { strike(rival,player); strike(player,rival) }
    }
    func person(_ c: Canvas,_ a: Swordsman) {
        let g = c.context
        g.saveGState(); defer { g.restoreGState() }
        g.translateBy(x:a.x,y:394); g.scaleBy(x:a.face,y:1)
        let first = a === player, robes: UInt32 = first ? 0x3e6870 : 0x844949
        let bend = a.leg ? 8.0 : 0.0
        PackFighterArt.polygon(c,[(-21,-67+bend),(9,-68+bend),(23,-10),(7,-6),(-1,-21),(-7,-7),(-30,-8)],0x27313e)
        c.line(-25,-4,-10,-4,6,0xd4b693); c.line(11,-4,25,-4,6,0xd4b693)
        PackFighterArt.polygon(c,[(-17,-94+bend),(2,-107+bend),(13,-99+bend),(23,-62+bend),(-19,-60+bend)],robes)
        c.line(-12,-93+bend,8,-69+bend,4,0xc9bfad)
        c.line(-18,-64+bend,18,-67+bend,6,0x1c2732)
        c.circle(0,-113+bend,12,0xd8aa85); c.circle(-7,-124+bend,9,0x242937)
        c.line(-9,-118+bend,6,-121+bend,7,0x292938)
        let pose = a.motion >= 0 ? a.cut : a.form
        let progress = a.motion < 0 ? 0 : min(1,Double(a.motion)/Double(pose.wind))
        let active = a.motion >= pose.wind
        let start = [-0.15,-0.72,-1.61][pose.rawValue]
        let angle = active ? [0.42,-0.04,0.69][pose.rawValue] : start-progress*0.6
        let handX = active ? 37.0 : 24, handY = (-76.0+bend)-(pose == .high ? 24 : 0)
        let length = a.arm ? 51.0 : 69
        c.line(0,-93+bend,handX,handY,9,robes)
        c.line(handX-8*cos(angle),handY-8*sin(angle),handX+5*cos(angle),handY+5*sin(angle),5,0xb7a27e)
        c.line(handX+4*cos(angle),handY+4*sin(angle),handX+length*cos(angle),handY+length*sin(angle),3,0xe5efdf)
        if a.guardOn { c.circle(handX,handY,8,0xf5cb74,0.64) }
    }
    func draw(_ c: Canvas) {
        let sky: [UInt32] = [0xa9b4a5,0xbfc6c9,0x566a7c], ground: [UInt32] = [0x6e7865,0xb9bdb4,0x75645a]
        c.rect(0,0,960,540,sky[level-1]); c.circle(715,145,48,0xe9d7a6)
        for n in 0..<8 { let x = Double(n)*148; PackFighterArt.polygon(c,[(x-139,315),(x,180+Double(n%3)*18),(x+145,315)],0x74867e,0.7) }
        c.rect(0,312,960,186,ground[level-1])
        if level == 3 {
            c.rect(0,339,960,7,0x443b3a); c.rect(0,370,960,4,0x514343)
            for n in 0..<11 { c.rect(Double(n)*98,317,9,75,0x514343) }
        } else {
            for n in 0..<27 {
                let x = Double((n*137+21)%960), top = Double((n*43)%150)-15, lean = Double(n%5-2)*7
                c.line(x,335,x+lean,top,Double(4+n%6),0x486455,0.6)
                for j in 0..<4 { let y = 79.0+Double(j)*60; c.line(x+lean*0.5,y,x+lean+Double(j%2==0 ? 23 : -28),y-16,3,0x566c59,0.8) }
            }
        }
        for n in 0..<29 { let x = Double((n*103+tick/(level == 2 ? 4 : 9))%967); let y = Double((n*173+tick/4)%400)
            c.line(x,y,x+4,y+1,2,level == 2 ? 0xf1f3eb : 0xcdac7c,0.75) }
        for a in [player,rival] { c.line(a.x-34,396,a.x+34,396,7,0x363f3d,0.38); person(c,a) }
        if flash > 0 { c.text(words,min(845,max(30,center-43)),214,22,0xffedb7) }
        arenaBanner(c,name:"武士道之刃  /  BUSHIDO BLADE",score:["竹林  ·  一番","雪庭  ·  二番","月桥  ·  三番"][level-1],hint:"上／下选剑势 · 点副键归中段，按住架剑 · 后＋副键撤步 · 攻击挥刀")
        for (a,x) in [(player,32.0),(rival,696.0)] {
            let status = (a.arm ? "伤腕 " : "")+(a.leg ? "伤足" : "")
            c.rect(x,74,230,36,0x253638,0.78); c.text(a.form.label+"   "+(status.isEmpty ? "无伤" : status),x+13,81,17,0xffe7b6)
        }
    }
}
