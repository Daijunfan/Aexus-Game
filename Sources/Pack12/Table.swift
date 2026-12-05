import Foundation
import OldGamesArcadeCore

struct TableRNG12 {
    private var state: UInt64

    init(seed: Int) {
        state = UInt64(truncatingIfNeeded: seed) ^ 0xD1B54A32D192ED03
    }

    mutating func next(_ upperBound: Int) -> Int {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return Int((z ^ (z >> 31)) % UInt64(max(1, upperBound)))
    }

    mutating func shuffled<T>(_ items: [T]) -> [T] {
        var result = items
        guard result.count > 1 else { return result }
        for i in stride(from: result.count - 1, through: 1, by: -1) {
            result.swapAt(i, next(i + 1))
        }
        return result
    }
}

enum Table12 {
    static let cream: UInt32 = 0xf8efda
    static let ink: UInt32 = 0x23323c
    static let brass: UInt32 = 0xdebd77
    static let symbols = ["♣", "♦", "♥", "♠"]
    static let ranks = ["A","2","3","4","5","6","7","8","9","10","J","Q","K"]

    static func felt(_ c: Canvas, _ title: String, _ subtitle: String, _ accent: UInt32) {
        c.rect(0, 0, 960, 540, 0x132a30)
        c.rect(8, 55, 944, 479, 0x264a49)
        c.rect(12, 59, 936, 471, accent, 0.12)
        let g = c.context
        g.beginPath()
        for x in stride(from: 18, to: 944, by: 18) {
            for y in stride(from: 62 + x % 7, to: 528, by: 19) {
                g.move(to: CGPoint(x:x,y:y))
                g.addLine(to: CGPoint(x:x+3,y:y+1))
            }
        }
        g.setStrokeColor(c.color(0xffffff,0.053))
        g.setLineWidth(0.7)
        g.strokePath()
        c.rect(0, 0, 960, 55, 0x14252e)
        c.rect(0, 52, 960, 3, accent)
        c.rect(17, 10, 4, 31, accent)
        c.text(title, 32, 9, 25, cream)
        c.text(subtitle, 320, 15, 16, 0xe1decc)
        for x in [12.0,948.0] {
            c.circle(x, 533, 3, brass)
        }
    }

    static func slot(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ label: String) {
        c.rect(x, y, w, h, 0x98af98, 0.61)
        c.rect(x+1.5, y+1.5, max(0,w-3), max(0,h-3), 0x244442)
        c.text(label, x+4, y+h*0.40, min(15,w/max(2,Double(label.count))), 0xcee2c8)
    }

    static func card(_ c: Canvas, _ id: Int, _ x: Double, _ y: Double, _ w: Double, _ h: Double,
                     selected: Bool = false, back: Bool = false) {
        guard w >= 9, h >= 9 else { return }
        c.rect(x+2, y+3, w, h, 0x071a20, 0.45)
        if selected { c.rect(x-3, y-3, w+6, h+6, 0xffcf62) }
        c.rect(x, y, w, h, back ? 0xd6be8b : cream)
        if back {
            c.rect(x+3,y+3,w-6,h-6,0x324662)
            let r = min(w,h)*0.26
            let cx=x+w/2, cy=y+h/2
            for k in [1.0,0.67,0.34] {
                let a=r*k, b=r*1.25*k
                c.line(cx-a,cy,cx,cy-b,1,brass)
                c.line(cx,cy-b,cx+a,cy,1,brass)
                c.line(cx+a,cy,cx,cy+b,1,brass)
                c.line(cx,cy+b,cx-a,cy,1,brass)
            }
            return
        }
        guard (0...53).contains(id) else { return }
        let joker = id >= 52
        let suit = min(3,id/13), rank=id%13
        let red = (suit == 1 || suit == 2 || id == 53)
        let color: UInt32 = red ? 0xac3e43 : ink
        let face = joker ? "★" : ranks[rank]
        let sign = joker ? "★" : symbols[suit]
        let small = min(18, min(w*0.32,h*0.23))
        c.text(face, x+3, y+1, small, color)
        // Put the suit beside the rank so it survives vertical tableau overlap.
        if w > 31 {
            c.text(sign, x+4+(face == "10" ? 1.12 : 0.72)*small, y+2, small*0.8, color)
        }
        let size = min(w*0.54,h*0.41)
        if !joker && rank >= 10 {
            let mid = x+w/2
            c.line(mid-w*0.23,y+h*0.51,mid-w*0.16,y+h*0.63,2,brass)
            c.line(mid-w*0.16,y+h*0.63,mid+w*0.17,y+h*0.63,2,brass)
            c.line(mid+w*0.17,y+h*0.63,mid+w*0.24,y+h*0.51,2,brass)
        }
        c.text(sign,x+w*0.5-size*0.42,y+h*0.5-size*0.50,size,color)
        if h >= 48 { c.text(face,x+w-small*1.25-1,y+h-small-2,small*0.84,color) }
    }
}
