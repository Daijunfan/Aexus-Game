import Foundation
import CoreGraphics
import OldGamesArcadeCore

final class TowerOfHanoi: ArcadeGame, ArcadeAudioSource {
    private var sound = TabletopSound()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    private let count: Int
    private let targetMoves: Int
    private var posts: [[Int]]
    private var origin: Int?
    private var cursor = 0
    private var moves: [(Int,Int)] = []
    private var flight: (disc: Int, from: Int, to: Int, startY: Double, endY: Double)?
    private var flightAge = 0
    private var warning = 0
    private(set) var outcome: Outcome = .playing
    var score: Int { posts[2].count*100 + (outcome == .won ? max(0,1000-8*(moves.count-targetMoves)) : 0) }
    var stateKey: String { "\(posts)|\(moves.count)|\(outcome.rawValue)" }

    init(_ level: Int) {
        let n = 2 + min(3,max(level,1))
        count = n
        targetMoves = (1 << n)-1
        posts = [Array((1...n).reversed()),[],[]]
    }
    private func x(_ post: Int) -> Double { 189 + 291*Double(post) }
    private func y(_ stackIndex: Int) -> Double { 369 - 23*Double(stackIndex) }

    private func select(_ post: Int) {
        if let source = origin {
            if post == source { origin = nil; return }
            guard let ring = posts[source].last else { origin = nil; return }
            if let top = posts[post].last, top < ring { warning = 105; return }
            let fromY = y(posts[source].count-1), toY = y(posts[post].count)
            posts[source].removeLast()
            posts[post].append(ring)
            sound.strike(660 / (1+Double(ring)*0.26), 0.12, 0.17, 2)
            moves.append((source,post))
            origin = nil
            warning = 0
            flightAge = 0
            flight = (ring,source,post,fromY,toY)
            if posts[2].count == count { outcome = .won }
            else if moves.count >= targetMoves*3 { outcome = .lost }
            if outcome != .playing { flight = nil }
            if outcome == .won { sound.strike(784,0.24,0.14,0) }
        } else if !posts[post].isEmpty { origin = post }
    }

    func step(_ input: InputFrame) {
        if flight != nil {
            flightAge += 1
            if flightAge >= 25 { flight = nil }
        }
        if warning > 0 { warning -= 1 }
        let k = input.pressed
        if k.contains(.alt) || k.contains(.secondary) {
            if let (source,dest) = moves.popLast(), let ring = posts[dest].popLast() {
                posts[source].append(ring)
                origin = nil
                flight = nil
                warning = 0
                outcome = .playing
            }
            return
        }
        guard outcome == .playing else { return }
        if k.contains(.left) { cursor = (cursor+2)%3 }
        if k.contains(.right) { cursor = (cursor+1)%3 }
        if k.contains(.click), (155...434).contains(input.y),
           let post = (0..<3).first(where: { abs(input.x-x($0)) < 135 }) {
            cursor = post
            select(post)
        } else if k.contains(.action) { select(cursor) }
    }

    private func disc(_ c: Canvas, _ atX: Double, _ atY: Double, _ rank: Int, lifted: Bool) {
        let colors: [UInt32] = [0xf9cf68,0xe8925d,0xc46669,0x81b5ae,0x7289aa]
        let w = Double(rank)*14 + 29
        let top = atY - (lifted ? 9 : 0)
        c.rect(atX-w+3,top+4,2*w-6,17,0x433543)
        c.rect(atX-w,top,2*w,16,colors[rank-1])
        c.rect(atX-w+4,top+2,2*w-8,2,0xffe5a9,0.65)
        for i in 0..<rank {
            let mark = atX + (Double(i) - Double(rank-1)/2)*7
            c.line(mark,top+7,mark,top+10,2,0x654348)
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x222e46)
        for i in 0..<16 {
            let t = UInt32(i)
            let color = ((77+4*t)<<16) | ((91+3*t)<<8) | (118+t)
            c.rect(0,90+Double(i)*17,960,17,color)
        }
        c.circle(728,174,44,0xffd79c)
        for pass in 0..<2 {
            let ctx = c.context
            ctx.beginPath()
            ctx.move(to: CGPoint(x: 0, y: 397))
            for i in 0...96 {
                let xx = Double(i)*10
                let wave = sin(xx/(67+Double(pass)*9)) + 0.5*cos(xx/35+Double(pass)*3)
                let yy = 264 + Double(pass)*38 + wave*22
                ctx.addLine(to: CGPoint(x: xx, y: yy))
            }
            ctx.addLine(to: CGPoint(x: 960, y: 397))
            ctx.closePath()
            ctx.setFillColor(c.color(pass == 0 ? 0x697c8c : 0x495e71))
            ctx.fillPath()
        }
        c.text("河内塔",57,20,31,0xffedc8)
        c.text("HANOI  /  暮色山寺",57,62,14,0xdfc8ab)
        c.text("已走 \(moves.count) 步     最少 \(targetMoves) 步",580,30,20,0xf1dcbf)
        for post in 0..<3 {
            let xx = x(post)
            c.rect(xx-9,200,18,188,0x513f43)
            c.rect(xx-5,200,5,186,0xb98362)
            c.circle(xx,198,11,post == 2 ? 0xf0c781 : 0xb99071)
            c.rect(xx-115,388,230,11,0xc89b76)
            c.rect(xx-108,399,216,12,0x5e4846)
            for (i,rank) in posts[post].enumerated() {
                if let f = flight, f.to == post && f.disc == rank { continue }
                disc(c,xx,y(i),rank,lifted: origin == post && i == posts[post].count-1)
            }
            c.text(["起 · 山门","渡 · 云台","终 · 金阁"][post],xx-40,420,17,post == cursor ? 0xffd38c : 0xcbc9c6)
            if cursor == post { c.line(xx-42,449,xx+42,449,2,0xffd286) }
        }
        if let f = flight {
            let t = Double(flightAge)/25
            let xx = x(f.from) + (x(f.to)-x(f.from))*t
            let yy = f.startY + (f.endY-f.startY)*t - 145*sin(t * .pi)
            disc(c,xx,yy,f.disc,lifted:false)
        }
        let tip: String
        if outcome == .won { tip = moves.count == targetMoves ? "金阁落成 · 最少步数达成" : "金阁落成 · 全塔归位" }
        else if outcome == .lost { tip = "步数已尽 · 可重新挑战" }
        else if warning > 0 { tip = "大盘不能压住小盘，请另选一柱。" }
        else if origin != nil { tip = "选择落点。再次选择原柱可放回。" }
        else { tip = "将所有圆盘移到金阁，每次只能搬动顶盘。" }
        c.text(tip,54,478,19,0xffe7bc)
        c.text("点击两柱   /   方向 + 动作   /   副键撤回",607,480,15,0xc0c7ca)
    }
}
