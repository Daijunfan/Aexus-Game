import Foundation
import OldGamesArcadeCore

let cartridge07 = Cartridge("pack08-07", "老鼠警察", "Mappy", "迷宫街机",
    "左右移动。进入竖井弹起，在目标楼层按左右离开；同一弹床连续四跳会破裂。主键开门，蓝门会放出清场波。收回全部赃物。",
    make: { TrampolineManor($0) }, demo: { frame in
        InputFrame(held: frame < 105 ? [.right] : [], pressed: frame == 21 ? [.action] : [])
    })

private final class TrampolineManor: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    private struct Cat {
        var x: Double, floor: Int, stun = 0, warp = 0
        var boss: Bool
    }
    private struct Door {
        let x: Double, floor: Int, magic: Bool
        var open = false, cooldown = 0, swing = 0
    }
    private struct Goods {
        let x: Double, floor: Int, kind: Int
        var present = true
    }
    private struct Wave { var x: Double; let floor: Int; let direction: Double }
    private let stage: Int
    private var x = 90.0, y = 0.0, floor = 3, shaft: Int?, velocity = 0.0, jumps = 0
    private var shafts: [Double] = [], doors: [Door] = [], cats: [Cat] = [], goods: [Goods] = [], waves: [Wave] = []
    private var lives = 3, grace = 150, tick = 0, previous = -1, chain = 0
    private var direction = 1.0, exitDelay = 0, bounceGlow = 0
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    var stateKey: String { "\(Int(x)):\(Int(y)):\(floor):\(shaft ?? -1):\(jumps):\(goods.map(\.present)):\(doors.map(\.open)):\(cats.map { Int($0.x) }):\(lives):\(score)" }
    init(_ n: Int) { stage = min(3,max(1,n)); reset() }
    private func floorY(_ f: Int) -> Double { 127+74*Double(f) }
    private func reset() {
        notes.removeAll(keepingCapacity: true)
        x = 91; floor = 3; y = floorY(3); shaft = nil; velocity = 0; jumps = 0; direction = 1
        lives = 3; grace = 170; tick = 0; score = 0; outcome = .playing; previous = -1; chain = 0
        exitDelay = 0; bounceGlow = 0; waves = []; goods = []; doors = []
        shafts = stage == 1 ? [249,516,739] : stage == 2 ? [205,443,673] : [229,406,596,782]
        let slots: [(Double,Int)] = [(105,0),(333,1),(863,2),(655,3),(110,4),(850,0),(345,3),(552,4),(130,2),(839,4)]
        for (i,s) in slots.prefix(6+2*(stage-1)).enumerated() {
            goods.append(Goods(x:s.0,floor:s.1,kind:i % (stage+2)))
        }
        for f in 0..<5 {
            doors.append(Door(x: f%2 == 0 ? 350 : 145,floor:f,magic:f%2 == 0))
            doors.append(Door(x: f%2 == 0 ? 809 : 620,floor:f,magic:f%2 == 1))
        }
        cats = [Cat(x:815,floor:3,boss:false),Cat(x:709,floor:1,boss:true)]
        if stage >= 2 { cats.append(Cat(x:420,floor:0,boss:false)) }
        if stage == 3 { cats.append(Cat(x:515,floor:4,boss:false)) }
    }
    private func hurt() {
        lives -= 1; tone(lives == 0 ? 85 : 178,0.22,2)
        if lives <= 0 { outcome = .lost; return }
        x = 91; floor = 3; y = floorY(3); shaft = nil; grace = 220; velocity = 0; jumps = 0
        previous = -1; chain = 0; exitDelay = 18
    }
    private func activate() {
        guard let i = doors.indices.filter({ doors[$0].floor == floor && abs(doors[$0].x-x) < 55 && doors[$0].cooldown == 0 }).min(by: {
            abs(doors[$0].x-x) < abs(doors[$1].x-x)
        }) else { return }
        doors[i].open.toggle(); doors[i].cooldown = 70; doors[i].swing = 26
        let door = doors[i]
        tone(door.magic ? 729 : 228,0.10,1)
        if door.magic && door.open { waves.append(Wave(x:door.x,floor:floor,direction:direction)) }
        for j in cats.indices where cats[j].floor == floor && abs(cats[j].x-door.x) < 74 {
            cats[j].stun = 220
            cats[j].x = min(878,max(82,cats[j].x+direction*49)); score += 20
        }
    }
    private func animateCat(_ i: Int) {
        if cats[i].stun > 0 { cats[i].stun -= 1; return }
        if cats[i].warp > 0 { cats[i].warp -= 1; return }
        let r = cats[i]
        let targetFloor = shaft == nil ? floor : min(4,max(0,Int(((y-127)/74).rounded())))
        var dest = x
        if r.floor != targetFloor {
            guard let near = shafts.min(by: { abs($0-r.x)+0.7*abs($0-x) < abs($1-r.x)+0.7*abs($1-x) }) else { return }
            dest = near
            if abs(dest-r.x) < 4 {
                cats[i].floor += r.floor < targetFloor ? 1 : -1; cats[i].warp = 62
                return
            }
        }
        let speed = r.boss ? 0.82 + 0.12*Double(stage) : 0.64 + 0.09*Double(stage)
        if abs(r.x-dest) > speed { cats[i].x += r.x < dest ? speed : -speed }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        tick += 1; grace = max(0,grace-1); exitDelay = max(0,exitDelay-1); bounceGlow = max(0,bounceGlow-1)
        let keys = input.held.union(input.pressed)
        let dx = (keys.contains(.right) ? 1.0 : 0) - (keys.contains(.left) ? 1.0 : 0)
        if dx != 0 { direction = dx }
        if let s = shaft {
            y += velocity; velocity += 0.145
            let f = min(4,max(0,Int(((y-127)/74).rounded())))
            if dx != 0 && exitDelay == 0 && abs(y-floorY(f)) < 10 {
                floor = f; y = floorY(f); x = shafts[s]+dx*25; shaft = nil; exitDelay = 11; jumps = 0
            } else if y >= 467 {
                if jumps >= 3 { hurt() }
                else { y = 467; velocity = -10.35; jumps += 1; bounceGlow = 28; tone(280+Double(jumps)*82,0.10,1) }
            }
        } else {
            x = min(882,max(78,x+dx*1.96))
            if input.pressed.contains(.action) { activate() }
            if exitDelay == 0, let s = shafts.firstIndex(where: { abs($0-x) < 17 }) {
                shaft = s; x = shafts[s]; velocity = 0.4; exitDelay = 18; jumps = 0
            }
            for i in goods.indices where goods[i].present && goods[i].floor == floor && abs(goods[i].x-x) < 16 && shaft == nil {
                goods[i].present = false
                chain = previous == goods[i].kind ? min(4,chain+1) : 1
                previous = goods[i].kind; tone(523+Double(chain)*130,0.14); score += 100*chain
            }
        }
        for i in doors.indices {
            doors[i].cooldown = max(0,doors[i].cooldown-1); doors[i].swing = max(0,doors[i].swing-1)
        }
        for i in cats.indices { animateCat(i) }
        for k in waves.indices.reversed() {
            waves[k].x += waves[k].direction*5.8
            let w = waves[k]
            for i in cats.indices where cats[i].floor == w.floor && cats[i].warp == 0 && abs(cats[i].x-w.x)<22 {
                cats[i].warp = 240; cats[i].x = w.direction > 0 ? 85 : 869
                cats[i].floor = (w.floor+2)%5; score += cats[i].boss ? 350 : 190
            }
            if w.x < 55 || w.x > 906 { waves.remove(at:k) }
        }
        if goods.allSatisfy({ !$0.present }) { outcome = .won; tone(1046,0.32); score += lives*200; return }
        if shaft == nil && grace == 0 && cats.contains(where: { $0.floor == floor && $0.stun == 0 && $0.warp == 0 && abs($0.x-x) < 13 }) { hurt() }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x172239); c.rect(58,63,845,425,0x30334d)
        for f in 0..<5 {
            let y = floorY(f)
            c.rect(65,y-60,830,57,f%2 == 0 ? 0x39415f : 0x363c55)
            for w in 0..<7 {
                let wx = Double(w)*116+93
                c.rect(wx,y-47,28,32,0x262e4a); c.rect(wx+3,y-44,21,25,0x5a7589)
                c.rect(wx+12,y-44,3,25,0x38455e); c.rect(wx+3,y-33,21,3,0x38455e)
            }
            c.rect(64,y,832,7,0xdfacc3); c.rect(64,y+7,832,4,0x936889)
            for sx in shafts {
                c.rect(sx-19,y-57,38,69,0x222b45); c.line(sx-15,y-55,sx-15,y+7,1,0x45526b)
            }
        }
        for (i,sx) in shafts.enumerated() {
            let burning = i == shaft && jumps >= 2
            let color: UInt32 = burning ? 0xfc966e : 0x7cdbcd
            let mid = i == shaft && bounceGlow > 0 ? 469+Double(bounceGlow%9)/2 : 467.0
            c.line(sx-20,463,sx,mid,4,color); c.line(sx,mid,sx+20,463,4,color)
            c.rect(sx-23,463,5,11,0xc5a2a6); c.rect(sx+18,463,5,11,0xc5a2a6)
        }
        for d in doors {
            let yy = floorY(d.floor)
            let color: UInt32 = d.magic ? 0x67cce0 : 0xcb7368
            c.rect(d.x-12,yy-38,24,38,0x202837)
            let width = d.open ? 5.0 : 22.0
            c.rect(d.x-11,yy-37,width,36,color)
            if !d.open { c.rect(d.x-7,yy-32,13,13,0xffffff,0.18); c.circle(d.x+6,yy-15,2,0xffdf93) }
            if d.swing > 0 { c.line(d.x,yy-20,d.x+15,yy-29,2,0xffdba3) }
        }
        for item in goods where item.present {
            let yy = floorY(item.floor)-10, xx = item.x
            switch item.kind {
            case 0: c.rect(xx-10,yy-14,20,19,0xdfaa68); c.rect(xx-7,yy-11,14,11,0x80c8cb); c.line(xx,yy-14,xx-6,yy-20,2,0xb8d5da)
            case 1: c.rect(xx-12,yy-9,24,14,0xc284a4); c.circle(xx-5,yy-3,5,0x32485d); c.circle(xx+6,yy-3,3,0xd2e2c5)
            case 2: c.circle(xx,yy-4,10,0xedbc78); c.circle(xx,yy-4,7,0x38415a); c.line(xx,yy-4,xx+2,yy-10,2,0xe2dabb)
            case 3: c.rect(xx-11,yy-8,22,13,0x9ddac1); c.rect(xx-6,yy-12,11,4,0xb9cfc1); c.circle(xx,yy-2,5,0x374258)
            default: c.rect(xx-10,yy-10,20,14,0xe9a696); c.circle(xx,yy-6,7,0xc8ccd0); c.circle(xx,yy-6,3,0x536976)
            }
        }
        for cat in cats where cat.warp == 0 {
            let xx = cat.x, yy = floorY(cat.floor)-14
            let color: UInt32 = cat.boss ? 0xea9a67 : 0xd99bbd
            c.circle(xx,yy,10,color); c.line(xx-8,yy-5,xx-9,yy-13,5,color); c.line(xx+8,yy-5,xx+9,yy-13,5,color)
            c.circle(xx-4,yy-1,2,0x342e46); c.circle(xx+4,yy-1,2,0x342e46)
            c.rect(xx-6,yy+7,12,7,color); c.line(xx+6,yy+9,xx+13,yy+4,3,color)
            if cat.stun > 0 { c.text("✧",xx-5,yy-26,13,0xffdc7c) }
        }
        for w in waves { for r in [16,11,6] { c.line(w.x-Double(r),floorY(w.floor)-28,w.x,floorY(w.floor)-14,2,0xa2f5ec); c.line(w.x,floorY(w.floor)-14,w.x-Double(r),floorY(w.floor)-2,2,0xa2f5ec) } }
        if grace == 0 || tick/10%2 == 0 {
            let yy = y-13
            c.circle(x-7,yy-8,6,0xb7baca); c.circle(x+6,yy-7,6,0xb7baca)
            c.circle(x,yy,9,0xd3d1ce); c.circle(x+direction*7,yy+1,3,0x453949)
            c.rect(x-7,yy+5,14,9,0x65a7d0); c.rect(x-8,yy-10,16,4,0x5690be); c.circle(x,yy-11,5,0x76a9ce)
        }
        c.text("老鼠警察  /  MAPPY",65,16,25,0xa8e6e1)
        c.text("HOUSE  \(stage)     GOODS  \(goods.filter { $0.present }.count)     LIFE  \(lives)     \(score)",464,22,16,0xe7d9ce)
        c.text(outcome == .playing ? "进井后松开方向键  ·  弹至目标层再左右离井  ·  主键触门" : (outcome == .won ? "失物全部追回！  R 再玩" : "行动结束  ·  R 重开"),68,503,16,0xdddfd7)
    }
}
