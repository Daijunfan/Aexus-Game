import Foundation
import OldGamesArcadeCore

let p10g15 = Cartridge("pack10-15", "啤酒小子", "Tapper", "经典反应街机",
    "上下来回换柜，按住动作键蓄满一杯，松手滑出。客人喝完会把空杯滑回来，站在对应柜台接住。不要把酒送进空巷。三个营业场次逐渐加快。",
    make: { Taproom($0) }, demo: { t in
        if t < 31 { return InputFrame(held: [.action], pressed: t == 0 ? [.action] : []) }
        if t == 56 { return InputFrame(held: [.down], pressed: [.down]) }
        return InputFrame(held: (65..<96).contains(t) ? [.action] : [])
    })

private final class Taproom: ArcadeGame, ArcadeAudioSource {
    private var sounds = CartridgeToneQueue()
    private func tone(_ hz: Double, _ seconds: Double, _ voice: Int) {
        sounds.send(ArcadeTone(hz, seconds, 0.14, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] { sounds.drain() }
    private struct Guest {
        var x: Double
        var drink = 0
        let jacket: UInt32
    }
    private struct Mug { var x: Double; let lane: Int; let empty: Bool }
    private let firstShift: Int
    private var shift: Int, lane = 0, moveLock = 0, fill = 0, spills = 0, served = 0
    private var tick = 0, arrivals = 0, nextArrival = 0, bell = 0, cheer = 0
    private var holding = false, notice = ""
    private var guests = [[Guest]](repeating: [],count: 4)
    private var mugs: [Mug] = []
    private let coats: [UInt32] = [0x568888,0xbd685c,0x6977a6,0xb48e4e]
    private(set) var outcome = Outcome.playing
    private(set) var score = 0
    private var quota: Int { 4 + shift*2 }
    init(_ level: Int) { firstShift = max(1,min(3,level)); shift = firstShift; openDoors() }
    private func startX(_ row: Int) -> Double { 108.0 + Double(row)*25 }
    private func tapX(_ row: Int) -> Double { 744.0 + Double(row)*28 }
    private func top(_ row: Int) -> Double { 138.0 + Double(row)*95 }
    private func openDoors() {
        mugs.removeAll(); guests = [[Guest]](repeating: [],count: 4)
        served = 0; arrivals = 0; tick = 0; lane = 0; holding = false; fill = 0; bell = 0; moveLock = 0; cheer = 0
        for row in 0..<4 {
            guests[row].append(Guest(x: startX(row)+100+Double((row+shift)%3)*34,jacket: coats[row]))
        }
        arrivals = 4; nextArrival = 220-shift*27
    }
    private func spill(_ message: String) {
        tone(151,0.14,2); spills += 1; notice = message; bell = 100
        if spills >= 3 { outcome = .lost }
    }
    var stateKey: String {
        let people = guests.map { $0.map { "\(Int($0.x)):\($0.drink)" }.joined(separator: ".") }.joined(separator: "|")
        let glasses = mugs.map { "\($0.lane):\(Int($0.x)):\($0.empty)" }.joined(separator: ".")
        return "\(shift)/\(lane)/\(fill)/\(spills)/\(served)/\(score)/\(people)/\(glasses)"
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) {
                shift = firstShift; spills = 0; score = 0; outcome = .playing; openDoors()
            }
            return
        }
        tick = (tick+1)%24000; bell = max(0,bell-1); cheer = max(0,cheer-1); moveLock = max(0,moveLock-1)
        let down = i.held.contains(.down) || i.pressed.contains(.down)
        let up = i.held.contains(.up) || i.pressed.contains(.up)
        if (moveLock == 0 || i.pressed.contains(.down) || i.pressed.contains(.up)) && up != down {
            let dest = min(3,max(0,lane + (down ? 1 : -1)))
            if dest != lane { lane = dest; fill = 0; holding = false }
            moveLock = 23
        }
        let pull = i.held.contains(.action) || i.pressed.contains(.action)
        if pull { fill = min(26,fill+1) }
        if holding && !pull {
            if fill >= 22 { tone(420,0.064,1); mugs.append(Mug(x: tapX(lane)-17,lane: lane,empty: false)) }
            fill = 0
        }
        holding = pull
        nextArrival -= 1
        if nextArrival <= 0 && arrivals < quota {
            let row = (arrivals*3+shift)%4
            guests[row].append(Guest(x: startX(row),jacket: coats[(arrivals+row)%4]))
            arrivals += 1; nextArrival = 295-shift*42
        }
        var returns: [Mug] = []
        for row in guests.indices {
            for j in guests[row].indices {
                var g = guests[row][j]
                if g.drink > 0 {
                    g.drink -= 1
                    if g.drink == 0 { returns.append(Mug(x: g.x+8,lane: row,empty: true)) }
                } else { g.x += 0.30+Double(shift)*0.13 }
                guests[row][j] = g
            }
            let runaway = guests[row].filter { $0.x > tapX(row)-22 }.count
            if runaway > 0 {
                guests[row].removeAll { $0.x > tapX(row)-22 }
                for _ in 0..<runaway { spill("客人闯入了柜台"); arrivals = max(0,arrivals-1) }
            }
        }
        var active: [Mug] = []
        for var mug in mugs {
            let row = mug.lane
            if mug.empty {
                mug.x += 1.65+Double(shift)*0.30
                if mug.x >= tapX(row)-12 {
                    if lane == row { score += 60; cheer = 48; tone(1109,0.085,0) } else { spill("空杯落地") }
                } else { active.append(mug) }
            } else {
                let oldX = mug.x; mug.x -= 3.8
                if let j = guests[row].indices.filter({ guests[row][$0].drink == 0 && guests[row][$0].x+14 >= mug.x && guests[row][$0].x-14 <= oldX }).max(by: { guests[row][$0].x < guests[row][$1].x }) {
                    let from = guests[row][j].x
                    score += 100; tone(659,0.078,0)
                    // Guests pushed through the saloon door leave. Those too far in drink and return their glass.
                    if from-190 <= startX(row) {
                        guests[row].remove(at: j); served += 1
                        returns.append(Mug(x: max(startX(row),from-110),lane: row,empty: true))
                    } else {
                        guests[row][j].x -= 172; guests[row][j].drink = 83
                    }
                } else if mug.x < startX(row)-10 { spill("空柜送酒，杯子摔碎了") }
                else { active.append(mug) }
            }
        }
        mugs = active+returns
        if outcome == .playing && served >= quota && mugs.isEmpty {
            if shift == 3 { outcome = .won }
            else { shift += 1; openDoors() }
        }
    }
    private func glass(_ c: Canvas,_ x: Double,_ y: Double,_ empty: Bool) {
        c.rect(x-6,y-13,13,15,0xffe4b0); c.rect(x+6,y-10,5,8,0xf6d593); c.rect(x+7,y-8,3,4,0x553e33)
        c.rect(x-4,y-11,9,11,empty ? 0x858b80 : 0xe7a342)
        if !empty { c.circle(x-4,y-13,3,0xffffdd); c.circle(x+1,y-14,3.5,0xffffdd); c.circle(x+5,y-13,2.8,0xffffdd) }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x282326)
        for k in 0..<32 { c.rect(Double(k*30),57,28,426,k%3 == 0 ? 0x53382e : 0x48312c) }
        for k in 0..<7 {
            let x = Double(80+k*129)
            c.line(x,57,x,69,2,0xb78a58); c.circle(x,75,9,0xe9b96b); c.circle(x,76,21,0xedbf71,0.08)
        }
        for row in 0..<4 {
            let y = top(row), left = startX(row), right = tapX(row)
            c.rect(left-42,y-42,46,54,0x281f25); c.rect(left-43,y-24,22,32,0x966741); c.rect(left-20,y-24,23,32,0x9f6e47)
            for g in guests[row] {
                c.rect(g.x-12,y-22,24,22,g.jacket); c.circle(g.x,y-30,9.5,0xeac49c); c.rect(g.x-13,y-38,25,4,0x342c31); c.rect(g.x-8,y-44,15,7,0x70614b)
                c.line(g.x+3,y-21,g.x+14,y-12,5,g.jacket)
                if g.drink > 0 { glass(c,g.x+16,y-15,false) }
            }
            c.rect(left-10,y,right-left+34,19,0x5a3830)
            c.rect(left-12,y-1,right-left+38,6,lane == row ? 0xffcc73 : 0xbe8457)
            for k in 0..<9 { c.circle(left+Double(k)*(right-left)/8,y+12,1.6,0xd79e60) }
            c.rect(right+28,y-27,10,32,0xbd8b55); c.line(right+34,y-25,right+19,y-25,4,0xf2c87d)
            if row == lane {
                let x = right+53
                c.rect(x-13,y-20,24,22,0xded7b5); c.rect(x-8,y-11,16,14,0x699c94)
                c.circle(x,y-31,9.5,0xe2ba8e); c.rect(x-8,y-30,10,3,0x533932)
                c.rect(x-8,y-42,18,5,0xf7e6c4); c.line(x-6,y-16,right+20,y-20,4,0xdcd6b5)
                if fill > 0 {
                    glass(c,right+16,y-3,fill<22); c.rect(right+58,y-29,6,29,0x2d2827)
                    c.rect(right+59,y-Double(fill),4,Double(fill),fill >= 22 ? 0x8ae0a7 : 0xf1c969)
                }
                if cheer > 0 { c.text("+60",x-12,y-64,13,0xb7e6ad) }
            }
            for mug in mugs where mug.lane == row { glass(c,mug.x,y-3,mug.empty) }
            c.text("\(row+1)",left-69,y-13,16,lane == row ? 0xfadf9b : 0xbc9675)
        }
        c.rect(0,0,960,55,0x273831); c.text("啤酒小子",24,12,24,0xf6dfad)
        c.text("场次  \(shift) / 3",240,16,17,0xe6c799); c.text("送客  \(served) / \(quota)",425,16,17,0xf6dfad)
        c.text("失误  \(spills) / 3",617,16,17,0xf0b09a); c.text("积分  \(score)",806,16,17,0xf6dfad)
        c.rect(0,478,960,62,0x283731)
        let msg = outcome == .won ? "打烊！三场营业完成   •   按 R 重开" : outcome == .lost ? "本次营业结束   •   按 R 重开" : bell > 0 ? notice : "↑ ↓ 换柜台    按住动作键装酒，松手滑出    回到对应柜台接空杯"
        c.text(msg,25,498,17,0xf9dfac)
    }
}
