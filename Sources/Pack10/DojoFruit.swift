import Foundation
import OldGamesArcadeCore

let p10g04 = Cartridge("pack10-04", "水果忍者", "Fruit Ninja", "经典反应街机",
    "按住鼠标拖动切开水果，一刀连斩可加分。飞落水果会失误，碰到炸弹立即结束。也可用方向键和空格挥刀，R 重开。") { DojoFruit($0) } demo: { tick in
    let active = (32...68).contains(tick)
    return InputFrame(held:active ? [.click] : [], pressed:tick == 32 ? [.click] : [],
                      x:95+Double(max(0,tick-32))*13,y:306)
}

private final class DojoFruit: ArcadeGame, ArcadeAudioSource {
    private var audio = CartridgeToneQueue()
    func drainAudioEvents() -> [ArcadeTone] { audio.drain() }

    struct Fruit {
        var x,y,vx,vy: Double
        let kind: Int
        var radius: Double { kind == 4 ? 22 : (kind == 0 ? 30 : 25) }
    }
    struct Fragment { var x,y,vx,vy: Double; let kind: Int; let side: Double; var life: Int }
    struct Mark { let x,y: Double; var life: Int }
    let level: Int
    let skins: [UInt32] = [0x5da96d,0xf0a340,0xbd5151,0x9f6c93]
    let flesh: [UInt32] = [0xf46870,0xffca69,0xffdfb9,0xdba0bc]
    var fruit: [Fruit] = [], pieces: [Fragment] = [], blade: [Mark] = []
    var pointerX = 480.0, pointerY = 300.0, slicing = false
    var score = 0, sliced = 0, strikes = 0, combo = 0, lastCombo = 0, flash = 0
    var timer = 0, wave = 0
    var outcome: Outcome = .playing
    var target: Int { 6 + level*3 }
    var stateKey: String {
        let positions = fruit.map { "\(Int($0.x)),\(Int($0.y)),\($0.kind)" }.joined(separator:"/")
        return "\(positions)-\(sliced)-\(strikes)-\(score)-\(outcome.rawValue)"
    }
    init(_ requested: Int) {
        level = min(3,max(1,requested)); toss()
    }
    func toss() {
        if wave == 0 {
            fruit.append(Fruit(x:245,y:445,vx:0.5,vy:-4.15,kind:0))
            fruit.append(Fruit(x:400,y:463,vx:-0.3,vy:-4.25,kind:1))
        } else {
            let count = 2 + ((wave+level)%3 == 0 ? 1 : 0)
            let start = 145 + (wave*79)%275
            for j in 0..<count {
                let x = Double(start+j*133)
                let vx = x < 480 ? 0.35+Double(wave%4)*0.22 : -0.65
                fruit.append(Fruit(x:x,y:501+Double(j*13),vx:vx,
                                   vy: -4.7-Double((j+wave)%4)*0.38,kind:(j+wave)%4))
            }
            if wave % max(1,4-level) == 0 {
                fruit.append(Fruit(x:Double(start+70),y:516,vx:0.62,vy:-5.23,kind:4))
            }
        }
        wave += 1; timer = 235-level*21
    }
    func intersects(_ f: Fruit, _ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> Bool {
        let dx = bx-ax, dy = by-ay
        let len = dx*dx+dy*dy
        guard len >= 3 else { return false }
        let t = min(1,max(0,((f.x-ax)*dx+(f.y-ay)*dy)/len))
        return hypot(f.x-(ax+t*dx),f.y-(ay+t*dy)) <= f.radius+2
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        let ax = pointerX, ay = pointerY
        let mouse = input.held.contains(.click) || input.pressed.contains(.click)
        let keyboard = input.held.contains(.action) || input.pressed.contains(.action)
        if mouse && input.x.isFinite && input.y.isFinite {
            pointerX = min(960,max(0,input.x)); pointerY = min(540,max(0,input.y))
        } else {
            if input.held.contains(.left) { pointerX -= 5 }
            if input.held.contains(.right) { pointerX += 5 }
            if input.held.contains(.up) { pointerY -= 5 }
            if input.held.contains(.down) { pointerY += 5 }
            pointerX = min(930,max(30,pointerX)); pointerY = min(491,max(68,pointerY))
        }
        for i in blade.indices { blade[i].life -= 1 }; blade.removeAll { $0.life <= 0 }
        let cut = mouse || keyboard
        if cut {
            if !slicing { combo = 0; blade.removeAll() }
            blade.append(Mark(x:pointerX,y:pointerY,life:10))
        }
        for i in fruit.indices.reversed() {
            fruit[i].x += fruit[i].vx; fruit[i].y += fruit[i].vy; fruit[i].vy += 0.048
            let f = fruit[i]
            if cut && slicing && intersects(f,ax,ay,pointerX,pointerY) {
                fruit.remove(at:i)
                if f.kind == 4 {
                    audio.send(ArcadeTone(66, 0.28, 0.21, 2)); outcome = .lost; return
                }
                audio.send(ArcadeTone(420 + 85*Double(min(combo,6)), 0.075, 0.14, 2))
                sliced += 1; combo += 1; lastCombo = combo; flash = 65; score += 10 * min(5,combo)
                for side in [-1.0,1.0] {
                    pieces.append(Fragment(x:f.x+side*6,y:f.y,vx:f.vx+side*1.7,
                                           vy:f.vy-1,kind:f.kind,side:side,life:58))
                }
            } else if f.y > 557 && f.vy > 0 {
                fruit.remove(at:i)
                if f.kind != 4 {
                    audio.send(ArcadeTone(148, 0.13, 0.15, 0)); strikes += 1
                }
            }
        }
        if strikes >= 3 { outcome = .lost }
        else if sliced >= target { outcome = .won }
        slicing = cut; if flash > 0 { flash -= 1 }
        for i in pieces.indices {
            pieces[i].x += pieces[i].vx; pieces[i].y += pieces[i].vy
            pieces[i].vy += 0.07; pieces[i].life -= 1
        }
        pieces.removeAll { $0.life <= 0 }
        timer -= 1
        if timer <= 0 { toss() }
    }

    func paint(_ c: Canvas,_ f: Fruit) {
        let x = f.x, y = f.y, r = f.radius
        if f.kind == 4 {
            c.line(x+9,y-15,x+18,y-31,4,0xc3a16f)
            c.circle(x+18,y-32,5,0xffc357); c.circle(x+18,y-32,2,0xfff9b5)
            c.circle(x,y,r,0x202231); c.circle(x-6,y-6,9,0x464759)
            c.rect(x-13,y+4,26,4,0xe88769)
        } else {
            c.circle(x+1,y+3,r,0x35222a,0.6); c.circle(x,y,r,skins[f.kind])
            c.circle(x-r*0.35,y-r*0.37,5,0xfff2c5,0.5)
            if f.kind == 0 {
                for k in [-1.0,0,1] { c.line(x+k*13,y-19,x+k*14+5,y+19,3,0x3d805e) }
            } else {
                c.line(x,y-r+3,x+4,y-r-7,3,0x49372c)
                c.line(x+3,y-r-2,x+13,y-r-5,5,0x88a350)
            }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x362a2c)
        for i in 0..<10 {
            let x = Double(i*100)
            c.rect(x+1,0,97,540,i%2 == 0 ? 0x67453c : 0x735042)
            for j in 0..<5 {
                let dx = Double((j*19+i*7)%87)
                c.line(x+dx,80+Double(j*65),x+dx+4,153+Double(j*65),1,0x3e302d,0.5)
            }
            c.circle(x+10,503,2,0x342c29)
        }
        c.circle(480,278,106,0x241b24,0.15); c.circle(480,278,97,0xa4714d,0.15)
        c.line(426,336,525,205,9,0xdaa174,0.12); c.line(440,344,538,214,3,0xdaa174,0.12)
        for part in pieces {
            let a = Double(part.life)/58
            c.circle(part.x,part.y,17,skins[part.kind],a)
            c.circle(part.x-part.side*4,part.y,14,flesh[part.kind],a)
            c.circle(part.x+part.side,part.y-3,2,0x52342f,a)
            c.circle(part.x+part.side*27,part.y+8,3,flesh[part.kind],a)
        }
        for f in fruit { paint(c,f) }
        for (a,b) in zip(blade,blade.dropFirst()) {
            c.line(a.x,a.y,b.x,b.y,Double(a.life)*0.9,0x95f3f1,Double(a.life)/13)
            c.line(a.x,a.y,b.x,b.y,2,0xfffceb)
        }
        if blade.isEmpty {
            c.line(pointerX-7,pointerY,pointerX+7,pointerY,1,0xf0d5aa,0.65)
            c.line(pointerX,pointerY-7,pointerX,pointerY+7,1,0xf0d5aa,0.65)
        }
        c.rect(0,0,960,55,0x30282b); c.rect(0,53,960,3,0xb78755)
        c.text("果 刃 道 場",25,12,23,0xffdd97); c.text("修行 0\(level)   \(sliced) / \(target)",255,15,19,0xfbdfb6)
        c.text("积分 \(score)",510,15,19,0xfbdfb6)
        for i in 0..<3 { c.circle(835+Double(i*29),28,8,i < strikes ? 0xd76a5d : 0x615250) }
        if flash > 0 && lastCombo > 1 { c.text("\(lastCombo) 连斩",430,77,28,0xffde89) }
        if outcome != .playing {
            c.rect(351,246,258,53,0x312630,0.9)
            c.text(outcome == .won ? "修行完成" : "修行结束",434,258,22,0xffcd88)
        }
    }
}
