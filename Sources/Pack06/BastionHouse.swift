import Foundation
import OldGamesArcadeCore

final class HouseStorm: ArcadeGame, BastionSound {
    let chips = BastionChips()
    private struct Raider {
        let id: Int, kind: Int
        var p: BPoint
        var hp: Int
        var stride: Double { kind == 1 ? 0.97 : kind == 2 ? 0.40 : 0.59 }
    }
    private let level: Int
    private var wave = 0, issued = 0, taken = 0, tick = 0, supply = 0
    private var crowd: [Raider] = []
    private var ammo = 9, reload = 0, cooldown = 0, hp = 90, cash = 10, gunners = 0
    private var aim = BPoint(143,326), priorMouse = BPoint(480,270)
    private var shot = BPoint(0,0), trace = 0, hit = false
    private(set) var score = 0
    private(set) var outcome: Outcome = .playing
    private var waveSize: Int { 5+wave*2+level }
    init(_ level: Int) { self.level = max(1,min(3,level)); reset() }
    private func reset() {
        _ = chips.drain()
        wave = 0; issued = 0; taken = 0; tick = 0; supply = 0; crowd = []
        ammo = 9; reload = 0; cooldown = 0; hp = 90; cash = 10; gunners = 0
        aim = BPoint(143,326); priorMouse = BPoint(480,270); trace = 0; hit = false; score = 0; outcome = .playing
        spawn()
    }
    private func spawn() {
        let id = wave*24 + issued
        let kind = (id+level)%7 == 4 ? 2 : (id+level)%4 == 3 ? 1 : 0
        let x = issued == 0 && wave == 0 ? 143.0 : 15.0
        let lane = [343,397,316,368,427][(id*(level+1))%5]
        crowd.append(Raider(id:id,kind:kind,p:BPoint(x,Double(lane)),hp:kind == 2 ? 4 : 2))
        issued += 1
    }
    var stateKey: String {
        "\(ammo)/\(hp)/\(cash)/\(gunners)/\(taken)/\(wave)/" + crowd.map { "\($0.id):\($0.hp):\(Int($0.p.x))" }.joined(separator:",")
    }
    private func shoot(_ p: BPoint) {
        chips.cue(103,0.044,0.17,3)
        ammo -= 1; cooldown = 15; trace = 9; shot = p; hit = false
        // Draw-order priority resolves soldiers whose silhouettes overlap.
        if let j = crowd.indices.reversed().first(where:{
            abs(crowd[$0].p.x-p.x) < (crowd[$0].kind == 2 ? 20 : 15) && p.y > crowd[$0].p.y-35 && p.y < crowd[$0].p.y+10
        }) {
            let headshot = abs(p.y-(crowd[j].p.y-23)) < 9
            crowd[j].hp -= headshot ? 3 : 2; hit = true
        }
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else {
            if !f.pressed.isDisjoint(with:[.action,.click]) { reset() }; return
        }
        tick += 1; cooldown = max(0,cooldown-1); trace = max(0,trace-1)
        let pointer = bPointer(f)
        if priorMouse.distance(pointer) > 0.1 || f.held.contains(.click) || f.pressed.contains(.click) { aim = pointer }
        priorMouse = pointer; aim.move(f.held,speed:3)
        let buy = f.pressed.contains(.click)
        if buy && pointer.y >= 484 {
            if pointer.x >= 514 && pointer.x < 725 && cash >= 28 { cash -= 28; gunners += 1; chips.cue(784,0.09,0.12,0) }
            if pointer.x >= 736 && cash >= 14 && hp < 100 { cash -= 14; hp = min(100,hp+38) }
        } else if reload == 0 && cooldown == 0 && ammo > 0 && !f.held.union(f.pressed).isDisjoint(with:[.click,.action]) {
            shoot(aim)
        }
        if reload > 0 {
            reload -= 1
            if reload == 0 { ammo = 9; chips.cue(668,0.045,0.11,1) }
        } else if (f.pressed.contains(.alt) && ammo < 9) || ammo == 0 {
            reload = 104; chips.cue(480,0.04,0.11,1)
        }
        if gunners > 0 && tick % max(30,155-gunners*15) == 0, let j = crowd.indices.max(by:{crowd[$0].p.x < crowd[$1].p.x}) {
            crowd[j].hp -= gunners > 2 ? 2 : 1; shot = crowd[j].p; trace = 7; hit = true
        }
        for j in crowd.indices.reversed() {
            if crowd[j].hp <= 0 {
                cash += crowd[j].kind == 2 ? 10 : 6; score += 40; taken += 1
                crowd.remove(at:j); continue
            }
            let stride=crowd[j].stride
            crowd[j].p.x = min(762,crowd[j].p.x+stride)
            if crowd[j].p.x >= 761 && (tick+crowd[j].id*7)%100 == 0 { hp -= crowd[j].kind == 2 ? 11 : 6 }
        }
        if hp <= 0 { outcome = .lost; return }
        if supply > 0 {
            supply -= 1; if supply == 0 { spawn() }
        } else if issued < waveSize {
            if tick % max(71,152-level*14-wave*12) == 0 { spawn() }
        } else if crowd.isEmpty {
            if wave == 2 { outcome = .won; score += hp*2 }
            else { wave += 1; issued = 0; supply = 200; cash += 12 }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0xb6c1b9)
        let sky: UInt32 = level == 1 ? 0xe3cfaf : level == 2 ? 0xbebec1 : 0xaeb4bd
        c.rect(0,68,960,198,sky)
        c.circle(673,148,37,0xf7e5bf)
        for i in 0..<17 {
            let x=Double(i*69-37), h=Double(20+(i*31)%83)
            c.rect(x,264-h,45,h,0x9fa599)
            c.rect(x+21,254-h,13,10,0x9fa599)
            for j in 0..<3 { c.rect(x+6,270-h+Double(j*13),4,4,0xd1cbbb) }
        }
        c.rect(0,264,960,216,0xbead91)
        for i in 0..<6 { c.line(-181+Double(i*242),478,306+Double(i*71),269,1,0x9f9886) }
        for i in 0..<50 {
            let x=Double((i*269)%960),y=Double(277+(i*163)%198)
            c.rect(x,y,Double(2+(i*5)%11),2,0xa5987f)
        }
        c.rect(800,275,130,139,0x746e61)
        c.rect(811,302,108,99,0xe1d5bd)
        bPoly(c,[BPoint(775,298),BPoint(858,206),BPoint(948,298)],0x514f48)
        bPoly(c,[BPoint(791,291),BPoint(858,217),BPoint(930,291)],0x8e7d6b)
        c.rect(889,210,20,53,0x8a7767); c.rect(885,210,27,8,0xa0876e)
        c.rect(830,326,60,22,0x413e38); c.rect(838,342,59,6,0x838781)
        for i in 0..<10 {
            let x=772+Double((i%5)*32+(i/5)*9), y=388+Double((i/5)*15)
            c.rect(x,y,30,13,0x857661); c.rect(x+2,y+1,26,5,0xa89778)
        }
        for m in crowd {
            let x=m.p.x, y=m.p.y
            let shadow: UInt32 = 0x363d39
            let gait=sin(Double(tick)*0.1+Double(m.id))*6
            c.line(x-9,y+4,x+8,y+4,4,0x8b826d)
            c.line(x,y-8,x-5-gait,y+2,3,shadow); c.line(x,y-8,x+5+gait,y+2,3,shadow)
            c.line(x,y-18,x,y-8,m.kind == 2 ? 11 : 5,shadow); c.circle(x,y-24,6,shadow)
            c.line(x+1,y-15,x+11,y-11,3,shadow)
            if m.kind == 2 { c.rect(x-9,y-30,16,6,0x5b675c); c.rect(x+7,y-21,7,21,0x67766a) }
            if m.kind == 1 { c.line(x-4,y-26,x-12,y-25,3,0xa7523b) }
        }
        if trace > 0 {
            c.line(859,337,shot.x,shot.y,2,0xffd88c,0.8)
            c.circle(shot.x,shot.y,hit ? 8 : 3,hit ? 0xe39058 : 0xf3e5ca,0.8)
        }
        let x=aim.x,y=aim.y
        c.line(x-13,y,x-4,y,2,0x39413b); c.line(x+4,y,x+13,y,2,0x39413b)
        c.line(x,y-13,x,y-4,2,0x39413b); c.line(x,y+4,x,y+13,2,0x39413b)
        bTop(c,"风暴之屋",["灰尘公路","铅色天幕","最后前哨"][level-1],"房屋 \(max(0,hp))    枪手 \(gunners)    第 \(wave+1)/3 波",0xe4bd83)
        c.rect(0,480,960,60,0x1d2624)
        c.text(reload > 0 ? "更换弹匣…" : "弹匣  \(ammo) / 9",24,494,19,0xf0d7af)
        c.text("赏金  \(cash)",237,496,17,0xe5e2cf)
        c.rect(514,490,209,37,0x4c5a4e); c.text("雇用枪手   $28",541,495,17,0xffeed5)
        c.rect(736,490,199,37,0x5e5847); c.text("修复房屋   $14",760,495,17,0xffeed5)
        if supply > 0 { c.text("袭击暂歇  ·  收到补给",333,111,22,0x494d45) }
        bResult(c,outcome,score)
    }
}