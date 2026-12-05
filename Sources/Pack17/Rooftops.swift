import Foundation
import OldGamesArcadeCore

enum Rooftops {
    static let cart = Cartridge("pack17-13", "跑酷人生", "Canabalt", "竞速与跑酷",
        "空格、↑或点击起跳；轻点小跳，按住远跳。撞纸箱会减速。穿过屋顶天线到达直升机，R 重开。",
        make: { RoofRun(level: $0) }, demo: { t in
            InputFrame(held: (43..<106).contains(t) ? [.action] : [], pressed: t == 43 ? [.action] : [])
        })
}

private struct Roof {
    let x, y, width: Double
    let box: Double?
}

private final class RoofRun: P17Sound, ArcadeGame {
    let level: Int
    let blocks: [Roof]
    var pos = 55.0, feet = 310.0, dy = 0.0, speed = 2.45
    var ground: Int? = 0
    var coyote = 0, buffer = 0, stumble = 0, land = 0, tick = 0
    var crushed: Set<Int> = []
    var outcome: Outcome = .playing
    var score: Int { max(0, Int((pos - 55) / 8)) }
    var stateKey: String { "\(Int(pos))|\(Int(feet))|\(Int(speed*100))|\(ground ?? -1)|\(crushed.sorted())|\(outcome.rawValue)" }

    init(level: Int) {
        let tier = min(3, max(1, level))
        self.level = tier
        var start = 0.0
        var roofs: [Roof] = []
        let heights: [Double] = [310,319,299,315,284,290,276,310,297,281,311,288,307,281,295,275,295,310]
        for i in 0..<(9 + 3*tier) {
            let width = i == 0 ? 245.0 : Double(215 + (i*53 + tier*13) % 126)
            let crate = i % 3 == 2 ? start + width * 0.36 : nil
            roofs.append(Roof(x: start, y: heights[i], width: width, box: crate))
            start += width + Double(42 + tier*7 + (i*17 + tier*3) % 42)
        }
        blocks = roofs
    }

    func step(_ input: InputFrame) {
        if input.pressed.contains(.alt) {
            pos = 55; feet = 310; speed = 2.45; dy = 0; ground = 0; tick = 0
            buffer = 0; coyote = 0; stumble = 0; land = 0; crushed.removeAll(); outcome = .playing
            return
        }
        guard outcome == .playing else { return }
        tick += 1
        let keys: Set<Button> = [.up,.action,.click]
        buffer = input.pressed.isDisjoint(with: keys) ? max(0,buffer-1) : 9
        if ground != nil { coyote = 7 } else { coyote = max(0,coyote-1) }
        if buffer > 0 && coyote > 0 {
            tone(415, 0.045, 0.12, 1)
            dy = -4.78; ground = nil; buffer = 0; coyote = 0
        }
        let oldFeet = feet
        pos += speed
        speed = min(2.78 + 0.22*Double(level),speed + 0.004)
        stumble = max(0,stumble-1); land = max(0,land-1)
        if let i = ground, pos > blocks[i].x + blocks[i].width { ground = nil }
        if ground == nil {
            dy += dy < 0 && input.held.isDisjoint(with: keys) ? 0.19 : 0.099
            feet += dy
        }
        for (i,roof) in blocks.enumerated() where pos+5 >= roof.x && pos-5 <= roof.x+roof.width {
            if ground == nil && dy >= 0 && oldFeet <= roof.y+1 && feet >= roof.y {
                tone(160, 0.035, 0.09, 2)
                feet = roof.y; dy = 0; ground = i; land = 9
            } else if feet > roof.y+4 && pos < roof.x+12 {
                outcome = .lost
            }
            if let box = roof.box, abs(pos-box) < 15, feet > roof.y-20, crushed.insert(i).inserted {
                tone(92, 0.11, 0.19, 3)
                speed = 1.9; stumble = 32
            }
        }
        if feet > 548 { outcome = .lost }
        if let last = blocks.last, ground == blocks.count-1, pos >= last.x+last.width*0.65 { outcome = .won }
    }

    func draw(_ c: Canvas) {
        let cam = pos-187
        for b in 0..<15 { c.rect(0,Double(b*36),960,36,0x343941,0.28); c.rect(0,Double(b*36),960,36,0xced5d2,0.96-Double(b)*0.032) }
        c.circle(730,104,36,0xf6edc9)
        for layer in 0..<2 {
            let pitch = Double(66+layer*31), shift = cam*Double(layer+1)*0.18
            let base = Int(floor(shift/pitch))
            for n in (base-1)...(base+17) {
                let x = Double(n)*pitch-shift
                let y = 177+Double(abs(n*37 + layer*81)%104)+Double(25*layer)
                let ink: UInt32 = layer==0 ? 0xa7afaf : 0x858e90
                c.rect(x,y,pitch-4,540-y,ink)
                c.line(x+11,y,x+11,y-21,2,ink)
                for j in 0..<5 { c.rect(x+8+Double(j)*10,y+12,4,10,0xe8e8d8,0.52) }
            }
        }
        for (i,r) in blocks.enumerated() {
            let x = r.x-cam
            guard x+r.width >= -15 && x <= 970 else { continue }
            c.rect(x,r.y,r.width,540-r.y,0x353c40)
            c.rect(x,r.y,r.width,5,0xf6f4df); c.rect(x,r.y+7,r.width,6,0x191f25)
            for row in 0..<4 {
                for col in 0..<Int(r.width/29) {
                    c.rect(x+6+Double(col*29),r.y+24+Double(row*43),17,24,
                           (row+col+i)%5 == 0 ? 0xe6c883 : 0x566166)
                }
            }
            if let bx = r.box, !crushed.contains(i) {
                c.rect(bx-cam-11,r.y-22,22,22,0x957458)
                c.line(bx-cam-9,r.y-2,bx-cam+8,r.y-20,3,0xddc49a)
            }
            if i == blocks.count-1 {
                let hx = x+r.width*0.65
                c.circle(hx,r.y-58,16,0x343535); c.rect(hx-43,r.y-60,34,5,0x343535)
                c.line(hx,r.y-73,hx,r.y-81,3,0x232523)
                c.line(hx-36,r.y-81,hx+36,r.y-81,3,0x232523)
                c.line(hx-3,r.y-40,hx-3,r.y,2,0xd4be73)
            }
        }
        let px = 187.0, py = feet, ink: UInt32 = 0x151d23
        let stride = ground == nil ? -0.7 : sin(Double(tick)*0.19)
        let hip = py - (land > 0 ? 11.0 : 14.0), lean = stumble>0 ? 10.0 : 5.0
        c.line(px,hip,px+lean,hip-14,8,ink); c.circle(px+lean+1,hip-22,5,ink)
        c.line(px,hip,px+10*stride,py-7,4,ink); c.line(px+10*stride,py-7,px+13*stride+2,py,4,ink)
        c.line(px,hip,px-10*stride,py-6,4,ink); c.line(px-10*stride,py-6,px-15*stride-3,py-4,4,ink)
        c.line(px+lean,hip-12,px+lean-8*stride,hip-3,3,ink)
        c.line(px+lean-7,hip-13,px+lean-18,hip-16+stride*3,3,0xc95f43)
        c.rect(20,18,276,46,0x202930,0.9); c.text("CANABALT   /   DISTRICT 0\(level)",33,25,13,0xcdd9d3)
        c.text("\(score) m",32,42,16,0xffffff)
        if outcome != .playing {
            c.rect(296,194,368,106,0x182027,0.94)
            c.text(outcome == .won ? "EVACUATED" : "ROOFTOP MISSED",320,211,28,0xf9edcc)
            c.text("选择「重新开始」再跑一次",321,257,16,0xc6d5d1)
        }
    }
}
