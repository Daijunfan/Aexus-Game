import Foundation
import CoreGraphics
import OldGamesArcadeCore

final class AimZuma: ArcadeGame {
    struct Stone { var s: Double; var hue: Int }
    struct Shot { var x,y,vx,vy: Double; let hue: Int }
    struct Spark { let x,y: Double; var life: Int; let hue: Int }
    let stage: Int
    var chain: [Stone] = []
    var trail: [CGPoint] = []
    var rng = AimRandom(seed: 1)
    var shot: Shot?
    var sparks: [Spark] = []
    var pointerX = 480.0, pointerY = 270.0
    var angle = -2.45
    var current = 0, next = 1, stock = 0, combo = 0
    var score = 0
    var outcome = Outcome.playing
    let cx = 476.0, cy = 291.0
    init(_ level: Int) {
        stage = min(3,max(1,level))
        var prior = CGPoint(x: 65, y: 96)
        trail = [prior]
        var carry = 0.0
        for j in 0...1200 {
            let u = Double(j)/1200
            let a = -2.48 + u * (6.4 + 0.38 * Double(stage))
            let rx = 441 - 269*u, ry = 207 - 111*u
            let p = CGPoint(x: cx + rx*cos(a), y: cy + ry*sin(a) + Double(stage-1)*10*sin(3*a))
            let dx = p.x-prior.x, dy = p.y-prior.y, d = hypot(dx,dy)
            if d > 0 {
                var offset = 2-carry
                while offset <= d {
                    trail.append(CGPoint(x: prior.x+dx*offset/d,y: prior.y+dy*offset/d))
                    offset += 2
                }
                carry = d - (offset-2)
            }
            prior = p
        }
        reset()
    }
    private func reset() {
        rng = AimRandom(seed: UInt64(179*stage)); combo = 0; score = 0
        stock = 18 + stage*6; outcome = .playing; shot = nil; sparks = []
        chain = (0..<(15 + 2*stage)).map { i in Stone(s: Double(i*24),hue: (i/2 + stage) % (3 + (stage == 3 ? 1 : 0))) }
        current = chain.dropFirst(6).first?.hue ?? 0; next = ammo()
    }
    private func point(_ s: Double) -> CGPoint {
        let pos = max(0,min(Double(trail.count-1),s/2)), i = Int(pos), j = min(trail.count-1,i+1)
        let f = pos-Double(i)
        return CGPoint(x: trail[i].x + (trail[j].x-trail[i].x)*f, y: trail[i].y + (trail[j].y-trail[i].y)*f)
    }
    private func ammo() -> Int {
        guard !chain.isEmpty else { return 0 }
        return chain[rng.pick(chain.count)].hue
    }
    @discardableResult private func match(_ i: Int) -> Bool {
        guard chain.indices.contains(i) else { return false }
        var a=i, b=i
        while a>0 && chain[a-1].hue == chain[i].hue && chain[a].s-chain[a-1].s < 26 { a-=1 }
        while b+1<chain.count && chain[b+1].hue == chain[i].hue && chain[b+1].s-chain[b].s < 26 { b+=1 }
        guard b-a >= 2 else { return false }
        let p=point(chain[i].s)
        sparks.append(Spark(x:p.x,y:p.y,life:32,hue:chain[i].hue))
        combo += 1; score += (b-a+1)*20*combo
        chain.removeSubrange(a...b); return true
    }
    var stateKey: String {
        let marbles=chain.map { "\($0.hue)@\(Int($0.s))" }.joined(separator:",")
        let projectile=shot.map { "\(Int($0.x)),\(Int($0.y))" } ?? "-"
        return "\(marbles)|\(current)/\(next)|\(stock)|\(score)|\(Int(angle*100))|\(projectile)"
    }
    func step(_ input: InputFrame) {
        let press=input.pressed
        if outcome != .playing {
            if press.contains(.click) || press.contains(.action) { reset() }; return
        }
        if press.contains(.secondary) || press.contains(.alt) { let old=current; current=next; next=old }
        if input.held.contains(.left) { angle -= 0.032 }
        if input.held.contains(.right) { angle += 0.032 }
        if input.x.isFinite, input.y.isFinite,
           press.contains(.click) || input.x != pointerX || input.y != pointerY {
            angle=atan2(input.y-cy,input.x-cx); pointerX=input.x; pointerY=input.y
        }
        if shot == nil && (press.contains(.click) || press.contains(.action)) {
            let vx=cos(angle),vy=sin(angle)
            shot=Shot(x:cx+vx*27,y:cy+vy*27,vx:vx*8,vy:vy*8,hue:current)
            current=next; next=ammo(); combo=0
        }
        for i in sparks.indices { sparks[i].life-=1 }
        sparks.removeAll { $0.life<=0 }
        let speed=0.11 + 0.035*Double(stage)
        if !chain.isEmpty {
            chain[0].s += speed
            var junction: Int?
            for i in chain.indices.dropFirst() {
                let gap=chain[i].s-chain[i-1].s
                if gap > 24.001 {
                    chain[i].s=max(chain[i-1].s+24,chain[i].s-1.25)
                    if chain[i].s-chain[i-1].s <= 24.001 { junction=i }
                } else { chain[i].s = chain[i-1].s+24 }
            }
            if let junction { match(junction) }
        }
        if stock>0, (chain.first?.s ?? 30)>=24 {
            let hue=rng.pick(stage == 3 ? 4 : 3)
            chain.insert(Stone(s:max(0,(chain.first?.s ?? 24)-24),hue:hue),at:0); stock-=1
        }
        if var b=shot {
            b.x+=b.vx; b.y+=b.vy; shot=b
            if let i=chain.indices.min(by: { a,c in
                let pa=point(chain[a].s), pc=point(chain[c].s)
                return hypot(pa.x-b.x,pa.y-b.y)<hypot(pc.x-b.x,pc.y-b.y)
            }) {
                let p=point(chain[i].s)
                if hypot(p.x-b.x,p.y-b.y)<22 {
                    let q=point(chain[i].s+2)
                    let ahead=(b.x-p.x)*(q.x-p.x)+(b.y-p.y)*(q.y-p.y)>0
                    let j=ahead ? i+1 : i, anchor=chain[i].s + (ahead ? 24 : 0)
                    chain.insert(Stone(s:anchor,hue:b.hue),at:j)
                    for k in chain.indices.dropFirst(j+1) {
                        chain[k].s=max(chain[k].s,chain[k-1].s+24)
                    }
                    shot=nil; score+=1; match(j)
                }
            }
            if b.x < 0 || b.x > 960 || b.y < 50 || b.y > 540 { shot=nil }
        }
        if chain.isEmpty && stock == 0 { outcome = .won }
        if let head=chain.last, head.s>=Double(trail.count-1)*2 { outcome = .lost }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x162f2c)
        for col in 0..<15 { for row in 0..<8 {
            let x=Double(col*68 + (row%2)*19), y=Double(57+row*61)
            c.rect(x,y,65,59,(col+row)%3 == 0 ? 0x24443b : 0x213e35)
            c.line(x+7,y+8,x+16,y+14,2,0x375445)
        }}
        for i in stride(from: 6,to:trail.count,by:6) {
            let a=trail[i-6], b=trail[i]
            c.line(a.x,a.y,b.x,b.y,33,0x916f45); c.line(a.x,a.y,b.x,b.y,24,0x3a3027)
        }
        if let exit=trail.last {
            c.circle(exit.x,exit.y,24,0xb79a66); c.circle(exit.x,exit.y+3,17,0x282521)
            for k in -1...1 { c.rect(exit.x+Double(k*9)-2,exit.y-12,4,9,0xf2d296) }
        }
        for stone in chain { let p=point(stone.s); AimArt.ball(c,p.x,p.y,12,stone.hue) }
        c.circle(cx,cy+6,35,0x123226); c.circle(cx,cy,32,0x75964f)
        let dx=cos(angle),dy=sin(angle)
        for side in [-1.0,1.0] {
            let x=cx+dx*12-dy*20*side,y=cy+dy*12+dx*20*side
            c.circle(x,y,9,0xcdda91); c.circle(x+dx*2,y+dy*2,4,0x19291f)
        }
        AimArt.ball(c,cx+dx*27,cy+dy*27,12,current)
        if let b=shot { AimArt.ball(c,b.x,b.y,11,b.hue) }
        for puff in sparks { for k in 0..<8 {
            let a=Double(k)*Double.pi/4, r=Double(32-puff.life)*1.25
            c.circle(puff.x+r*cos(a),puff.y+r*sin(a),Double(puff.life)/8,AimArt.color(puff.hue))
        }}
        c.rect(0,0,960,52,0x142823)
        c.text("祖玛  /  石门遗迹",28,10,22,0xf7de9c)
        c.text("第 \(stage) 道石门     待入轨 \(stock)     积分 \(score)",353,15,16,0xddd8b2)
        c.text("下一珠",778,15,15,0xded4a3); AimArt.ball(c,853,27,11,next)
        AimArt.endPanel(c,outcome)
    }
}