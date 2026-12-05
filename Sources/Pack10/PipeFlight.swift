import Foundation
import OldGamesArcadeCore

let p10g03 = Cartridge("pack10-03", "像素鸟", "Flappy Bird", "经典反应街机",
    "点按空格、上键或鼠标拍翼。穿过每组水管，避开地面管壁，R 重开。") { PipeFlight($0) } demo: { tick in
    InputFrame(pressed: [1,72].contains(tick) ? [.action] : [])
}

private final class PipeFlight: ArcadeGame, ArcadeAudioSource {
    private var audio = CartridgeToneQueue()
    func drainAudioEvents() -> [ArcadeTone] { audio.drain() }

    let level: Int
    let birdX = 233.0
    var y = 240.0, vy = 0.0, distance = 0.0
    var wing = 0, passed = 0, perfect = 0
    var started = false, score = 0
    var outcome: Outcome = .playing
    let centers: [Double] = [244,290,202,270,182,260,308,220,275,195,240,283]
    var goal: Int { 4+level*2 }
    var gap: Double { 174 - 14*Double(level) }
    var spacing: Double { 282 - 7*Double(level) }
    var stateKey: String { "\(Int(y*10)),\(Int(vy*10)),\(passed),\(score),\(started),\(outcome.rawValue)" }
    init(_ requested: Int) { level = min(3,max(1,requested)) }
    func center(_ gate: Int) -> Double {
        let index = (gate + 3*(level-1)) % centers.count
        return centers[index] + (level == 3 ? 12*sin(distance/91+Double(gate)) : 0)
    }
    func left(_ gate: Int) -> Double { 568 + Double(gate)*spacing-distance }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if !input.pressed.isDisjoint(with:[.action,.up,.click]) {
            audio.send(ArcadeTone(610, 0.045, 0.10, 2))
            started = true; wing = 18; vy = -2.85
        }
        guard started else { return }
        wing = max(0,wing-1)
        distance += 1.38 + 0.16*Double(level)
        vy = min(4.75,vy+0.062); y += vy
        if y-12 < 3 || y+12 >= 467 { crash(); return }
        for i in passed..<goal {
            let x = left(i)
            if x > birdX+13 { break }
            let middle = center(i)
            if birdX-10 < x+72 && (y-10 < middle-gap/2 || y+10 > middle+gap/2) {
                crash(); return
            }
            if x+72 < birdX-10 {
                audio.send(ArcadeTone(abs(y-middle) <= 16 ? 1046.5 : 783.99, 0.10, 0.16, 0))
                passed += 1
                if abs(y-middle) <= 16 { perfect += 1; score += 2 } else { score += 1 }
            }
        }
        if passed >= goal { outcome = .won }
    }
    private func crash() {
        audio.send(ArcadeTone(110, 0.15, 0.16, 1)); outcome = .lost
    }
    func pipe(_ c: Canvas,_ x: Double,_ edge: Double,_ upper: Bool) {
        let start = upper ? 0 : edge
        let length = upper ? edge : 468-edge
        c.rect(x+5,start,62,length,0x31474b)
        c.rect(x+9,start,54,length,0x569551)
        c.rect(x+13,start,10,length,0xb0da64); c.rect(x+47,start,9,length,0x3f734c)
        let cap = upper ? edge-24 : edge
        c.rect(x,cap,72,24,0x334947); c.rect(x+3,cap+3,66,18,0x7eb65a)
        c.rect(x+9,cap+4,11,16,0xc4e078); c.rect(x+54,cap+3,10,18,0x4d8150)
    }
    func draw(_ c: Canvas) {
        let sky: [UInt32] = [0x81c8d3,0xe6ae9c,0x7787b4]
        c.rect(0,0,960,540,sky[level-1]); c.circle(785,81,37,0xffeab0)
        let scroll = distance * 0.14
        for i in 0..<9 {
            let x = Double(i)*157-scroll.truncatingRemainder(dividingBy:157)-40
            let h = 85+Double((i*53)%146)
            c.rect(x,h,76,15,0xf4ecd4,0.76); c.rect(x+13,h-9,40,10,0xf4ecd4,0.76)
        }
        for i in 0..<24 {
            let x = Double(i*48)-((distance*0.27).truncatingRemainder(dividingBy:48))
            let h = 36 + Double(i%3)*16
            c.rect(x,420-h,36,h,0x83ab9e); c.rect(x+7,425-h,5,9,0xccdbb7)
            c.circle(x+8,441,37,0x6ba179)
        }
        c.rect(0,445,960,24,0x6ba179)
        for i in 0..<goal {
            let x = left(i); guard x > -75 && x < 960 else { continue }
            pipe(c,x,center(i)-gap/2,true); pipe(c,x,center(i)+gap/2,false)
        }
        c.rect(0,467,960,7,0x40554c); c.rect(0,474,960,12,0xadca63)
        for i in 0..<62 { c.rect(Double(i*16)-distance.truncatingRemainder(dividingBy:16),477,7,7,0x739a59) }
        c.rect(0,486,960,54,0xe9d4a1)
        let x = birdX, outline: UInt32 = 0x483f43
        c.rect(x-17,y-7,30,15,outline); c.rect(x-12,y-14,22,28,outline)
        c.rect(x-14,y-6,24,16,0xf5b540); c.rect(x-9,y-11,18,21,0xffdb55)
        c.rect(x+1,y-12,16,16,outline); c.rect(x+4,y-10,10,10,0xfff5d4)
        c.rect(x+10,y-8,4,6,outline); c.rect(x+6,y+2,17,8,outline)
        c.rect(x+8,y+3,14,4,0xe97e43)
        let wingY = y + (wing > 7 ? -6 : 3)
        c.rect(x-20,wingY,15,9,outline); c.rect(x-17,wingY+1,11,5,0xffe589)
        c.text("P I X E L   F L I G H T",23,497,17,outline)
        c.text("航线 0\(level)     管道 \(passed) / \(goal)",318,497,18,outline)
        c.text("正中 \(perfect)    积分 \(score)",734,497,18,outline)
        if !started || outcome != .playing {
            let label = outcome == .won ? "航线完成" : (outcome == .lost ? "坠落" : "点按起飞")
            c.rect(375,102,170,48,outline,0.82); c.text(label,423,112,22,0xffecc6)
        }
    }
}
