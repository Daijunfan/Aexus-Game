import Foundation
import OldGamesArcadeCore

final class CarrotGarden: ArcadeGame, ArcadeAudioSource {
    private var tones = GardenNotes()
    func drainAudioEvents() -> [ArcadeTone] { tones.drain() }
    private struct Pad {
        var p: GardenPoint
        var crop: Int
        var thicket: Int
        var rank = 0
        var cooldown = 0
        var angle = 0.0
    }
    private struct Pest {
        var id: Int
        var progress = 0.0
        var hp: Int
        var maximum: Int
        var speed: Double
    }
    private struct Ray { var start: GardenPoint; var end: GardenPoint; var life = 13; var splash: Bool }
    private let level: Int, trail: GardenTrail
    private var pads: [Pad]
    private var pests: [Pest] = [], rays: [Ray] = []
    private var tick = 0, cursor = 0, markedPad: Int?, markedPest: Int?
    private var coins = 150, hearts = 8, sent = 0
    private var quota: Int { 17 + level * 5 }
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    init(_ level: Int) {
        self.level = min(3,max(1,level))
        let geometry: [[(Double, Double)]] = [
            [(21,328),(115,328),(115,142),(348,142),(348,375),(575,375),(575,173),(780,173),(780,334),(878,334)],
            [(22,176),(155,176),(155,355),(380,355),(380,150),(643,150),(643,380),(814,380),(814,238),(892,238)],
            [(23,382),(127,382),(127,180),(412,180),(412,352),(626,352),(626,164),(785,164),(785,294),(899,294)]
        ]
        let places: [[(Double,Double)]] = [
            [(215,195),(292,211),(177,290),(274,319),(425,237),(481,321),(505,421),(646,285),(701,223),(837,237),(710,378)],
            [(215,195),(292,211),(224,294),(312,410),(438,243),(511,207),(576,295),(706,314),(729,420),(871,315),(89,262)],
            [(215,237),(292,245),(183,326),(330,119),(475,269),(535,417),(560,280),(693,239),(717,345),(848,217),(87,117)]
        ]
        let l = self.level-1
        trail = GardenTrail(geometry[l].map { GardenPoint($0.0,$0.1) })
        pads = places[l].enumerated().map { i, pair in
            Pad(p:GardenPoint(pair.0,pair.1),crop:i%3,thicket: (i == 1 || i == 4 || i == 6 || i == 8) ? 8+i : 0)
        }
        pads[5].rank = 1
        pests = [Pest(id:0,progress:63,hp:6,maximum:6,speed:0.68)]
        sent = 1
    }
    var stateKey: String {
        "\(coins)|\(hearts)|\(pads.map { "\($0.rank):\($0.thicket)" })|\(pests.map { "\($0.hp)@\((Int($0.progress)))" })|\(markedPad ?? -1)|\(markedPest ?? -1)"
    }
    private func select(_ i: Int) {
        cursor = i
        if pads[i].thicket > 0 {
            markedPad = i; markedPest = nil; return
        }
        let rank = pads[i].rank
        let cost = rank == 0 ? 50 : 40 + 30 * rank
        guard rank < 3 && coins >= cost else { return }
        coins -= cost; pads[i].rank += 1; tones.add(525+Double(rank)*105,0.09,1)
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1
        if !input.pressed.isDisjoint(with:[.left,.up]) { cursor = (cursor+pads.count-1)%pads.count }
        if !input.pressed.isDisjoint(with:[.right,.down]) { cursor = (cursor+1)%pads.count }
        if input.pressed.contains(.alt) {
            let start = markedPad ?? cursor
            markedPad = (1...pads.count).map { (start+$0)%pads.count }.first { pads[$0].thicket > 0 }
            markedPest = nil
        }
        if input.pressed.contains(.action) { select(cursor) }
        if input.pressed.contains(.click) {
            let at = GardenPoint(input.x,input.y)
            if let enemy = pests.first(where:{ trail.point($0.progress).distance(at)<24 }) {
                markedPest = enemy.id; markedPad = nil
            } else if let i = pads.firstIndex(where:{ $0.p.distance(at)<31 }) { select(i) }
            else { markedPad = nil; markedPest = nil }
        }
        if sent < quota && (tick == 1 || tick % max(115,287-level*22) == 0) {
            let leader = sent%7 == 6
            let hp = leader ? 20+level*3 : 5+sent/6+level
            pests.append(Pest(id:sent,hp:hp,maximum:hp,speed:leader ? 0.52 : 0.66+0.09*Double(sent%3)))
            sent += 1
        }
        for i in pads.indices where pads[i].rank > 0 {
            pads[i].cooldown -= 1
            guard pads[i].cooldown <= 0 else { continue }
            let p = pads[i].p, rank = pads[i].rank
            let burst = i%3 == 2, reach = Double(139 + rank*17)
            var target: GardenPoint?
            let aim = markedPad.flatMap { j in pads[j].thicket > 0 && p.distance(pads[j].p)<reach ? j : nil }
            if let j = aim {
                target = pads[j].p
                pads[j].thicket = max(0,pads[j].thicket-rank-1)
                if pads[j].thicket == 0 { coins += 46; score += 35; markedPad = nil; tones.add(838,0.12,1) }
            } else {
                let near = pests.indices.filter { pests[$0].hp>0 && p.distance(trail.point(pests[$0].progress))<reach }
                if let j = near.first(where:{ pests[$0].id == markedPest }) ?? near.max(by:{ pests[$0].progress < pests[$1].progress }) {
                    let point = trail.point(pests[j].progress)
                    target = point
                    pests[j].hp -= (burst ? 3 : 1) + rank
                    if burst {
                        for k in pests.indices where k != j && point.distance(trail.point(pests[k].progress)) < 72 {
                            pests[k].hp -= rank+1
                        }
                    }
                }
            }
            if let target {
                pads[i].angle = atan2(target.y-p.y,target.x-p.x)
                pads[i].cooldown = burst ? 124 : 61; tones.add(burst ? 168 : 385,0.04,burst ? 2 : 0)
                rays.append(Ray(start:p,end:target,splash:burst))
            }
        }
        for j in pests.indices.reversed() {
            if pests[j].hp<=0 {
                if markedPest == pests[j].id { markedPest = nil }
                coins += 14; score += 50; pests.remove(at:j)
            } else {
                pests[j].progress += pests[j].speed
                if pests[j].progress>=trail.length {
                    hearts -= pests[j].maximum > 18 ? 2 : 1; pests.remove(at:j)
                }
            }
        }
        for i in rays.indices { rays[i].life -= 1 }
        rays.removeAll { $0.life<=0 }
        if hearts<=0 { outcome = .lost }
        else if sent == quota && pests.isEmpty { outcome = .won }
    }
    private func star(_ c:Canvas,_ p:GardenPoint,_ radius:Double,_ angle:Double,_ ink:UInt32) {
        for i in 0..<5 {
            let a = Double(i)*2*Double.pi/5 + angle
            c.line(p.x,p.y,p.x+cos(a)*radius,p.y+sin(a)*radius,radius*0.55,ink)
        }
    }
    func draw(_ c:Canvas) {
        let backgrounds: [UInt32] = [0x8fc5aa,0xacbfe9,0xf1bc99]
        let grasses: [UInt32] = [0x82b9a4,0xa1b3de,0xe6b08f]
        c.rect(0,0,960,540,backgrounds[level-1])
        for i in 0..<38 {
            let xx = Double((73*i+27)%960), yy = 72+Double((53*i)%394)
            c.line(xx-5,yy-5,xx,yy,2,grasses[level-1]); c.line(xx,yy,xx+4,yy-7,2,grasses[level-1])
        }
        trail.paint(c,47,0xb68d79,0xffe0b6)
        for mark in stride(from:12.0,to:trail.length,by:38) {
            let p = trail.point(mark); c.circle(p.x-4,p.y+2,2.3,0xe5b698)
        }
        for (i,pad) in pads.enumerated() {
            let p = pad.p
            c.circle(p.x,p.y+4,24,0x719c8f); c.circle(p.x,p.y,24,0xece6bc)
            if pad.thicket > 0 {
                if pad.crop == 1 {
                    c.rect(p.x-10,p.y-1,20,20,0xe5caa6); c.circle(p.x,p.y-6,20,0xd56871)
                    c.circle(p.x-8,p.y-12,4,0xffe9c6); c.circle(p.x+7,p.y-5,4,0xffe9c6)
                } else {
                    c.rect(p.x-4,p.y-5,8,24,0x9e7151)
                    for (dx,dy) in [(-9.0,-4.0),(8.0,-8.0),(0.0,-18.0)] { c.circle(p.x+dx,p.y+dy,13,0x5c9e77) }
                }
                if markedPad == i { c.line(p.x-12,p.y-30,p.x+12,p.y-30,4,0xdf534e) }
            } else if pad.rank == 0 {
                c.line(p.x-8,p.y,p.x+8,p.y,3,0xb8b39a); c.line(p.x,p.y-8,p.x,p.y+8,3,0xb8b39a)
            } else {
                let burst = i%3 == 2
                c.circle(p.x,p.y,19,0x627b8a)
                star(c,p,17,pad.angle,burst ? 0xffba80 : 0xffe265)
                c.circle(p.x,p.y,7,burst ? 0xe87863 : 0xe49c42)
                for k in 0..<pad.rank { c.circle(p.x-8+Double(k*7),p.y+20,2.6,0xfdf085) }
            }
            if i == cursor { c.line(p.x-14,p.y+28,p.x+14,p.y+28,2,0xfffae2) }
        }
        for pest in pests {
            let p = trail.point(pest.progress), boss = pest.maximum > 18
            let bob = sin(Double(tick)/13+Double(pest.id))*2
            let yy = p.y+bob, rad = boss ? 18.0 : 12.0
            let skin: UInt32 = boss ? 0xaa659d : (pest.id%2==0 ? 0x7099c1 : 0x977ac5)
            c.line(p.x-6,yy-5,p.x-9,yy-rad-5,5,skin); c.line(p.x+5,yy-5,p.x+10,yy-rad-6,5,skin)
            c.circle(p.x,yy,rad,skin); c.circle(p.x-4,yy-2,3,0xfffaea); c.circle(p.x+5,yy-2,3,0xfffaea)
            c.circle(p.x-4,yy-2,1.4,0x32465a); c.circle(p.x+5,yy-2,1.4,0x32465a)
            c.line(p.x-3,yy+5,p.x+3,yy+5,2,0x634b68)
            if pest.hp<pest.maximum || pest.id==markedPest {
                c.rect(p.x-12,p.y-rad-12,24,3,0x82556e); c.rect(p.x-12,p.y-rad-12,24*Double(pest.hp)/Double(pest.maximum),3,0xffdb95)
            }
        }
        for r in rays {
            let alpha = Double(r.life)/13
            c.line(r.start.x,r.start.y,r.end.x,r.end.y,r.splash ? 4 : 2,0xffef94,alpha)
            star(c,r.end,r.splash ? 20 : 9,0.3,0xffd27b)
        }
        let end = trail.point(trail.length)
        c.line(end.x,end.y+17,end.x+9,end.y-11,19,0xd7743e); c.circle(end.x+8,end.y-9,16,0xf39a4b)
        for a in [-2.4,-1.65,-0.8] { c.line(end.x+7,end.y-20,end.x+7+12*cos(a),end.y-20+15*sin(a),6,0x478764) }
        c.circle(end.x+2,end.y-11,2.2,0x533d42); c.circle(end.x+12,end.y-9,2.2,0x533d42)
        gardenHUD(c,"萝卜田  /  \(["薄荷园","云莓湾","杏子坡"][level-1])","金币 \(coins)     萝卜 \(max(0,hearts))/8     怪物 \(sent)/\(quota)",0xf3bd86)
        c.rect(0,480,960,60,0x354f56)
        c.text("花垫 50  ·  二级 70  ·  三级 100",24,493,16,0xffe5ad)
        c.text("点蘑菇或树丛集火清障，获得金币与新塔位",433,493,16,0xf2e6cd)
        gardenBanner(c,outcome,"萝卜毫发无忧！","萝卜被吃掉了")
    }
}
