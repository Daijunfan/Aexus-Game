import Foundation
import OldGamesArcadeCore

final class BalloonMeadow: ArcadeGame, ArcadeAudioSource {
    private struct Balloon {
        let id: Int
        var track: Double, layers: Int, shell: Int, frost = 0
    }
    private struct Tower {
        let p: GardenPoint, species: Int
        var rank = 1, cd = 0, angle = 0.0
    }
    private struct Dart {
        var p: GardenPoint, vx: Double, vy: Double, pierce: Int, life = 87
        var hit = Set<Int>()
    }
    private struct Flare { var p: GardenPoint; var icy: Bool; var life = 18; var big: Bool }
    private let level: Int, track: GardenTrail
    private var balloons: [Balloon] = [], towers: [Tower] = [], darts: [Dart] = [], flares: [Flare] = []
    private var cursor = GardenPoint(210,239)
    private var selection = 0, money = 210, lives = 30, tick = 0, sent = 0, next = 5
    private var hint = ""
    private var hintTimer = 0
    private var tones = GardenNotes()
    func drainAudioEvents() -> [ArcadeTone] { tones.drain() }
    private var quota: Int { 45+level*12 }
    private(set) var score = 0
    private(set) var outcome = Outcome.playing
    init(_ level: Int) {
        self.level = min(3,max(1,level))
        let paths: [[(Double,Double)]] = [
            [(0,170),(320,170),(320,328),(121,328),(121,406),(546,406),(546,160),(745,160),(745,341),(960,341)],
            [(0,349),(198,349),(198,168),(469,168),(469,322),(334,322),(334,414),(689,414),(689,199),(960,199)],
            [(0,153),(257,153),(257,345),(464,345),(464,210),(636,210),(636,380),(817,380),(817,146),(960,146)]
        ]
        track = GardenTrail(paths[self.level-1].map { GardenPoint($0.0,$0.1) })
        balloons = [Balloon(id:0,track:98,layers:1,shell:0), Balloon(id:1,track:62,layers:2,shell:0), Balloon(id:2,track:28,layers:1,shell:0)]
        sent = 3
    }
    var stateKey: String {
        let queue = balloons.map { "\($0.layers).\($0.shell)@\((Int($0.track)))" }
        return "\(money)|\(lives)|\(towers.map { "\($0.species):\($0.rank)@\($0.p.x),\($0.p.y)" })|\(queue)|\(score)"
    }
    private func inform(_ message: String) { hint = message; hintTimer = 250 }
    private func place(_ p: GardenPoint) {
        guard p.x.isFinite && p.y.isFinite else { return }
        if let i = towers.firstIndex(where:{ $0.p.distance(p)<24 }) {
            let rank = towers[i].rank, price = 32+rank*16
            guard rank<3 else { inform("此塔已经满级"); return }
            guard money>=price else { inform("升级需要 \(price) 枚金币"); return }
            money -= price; towers[i].rank += 1; tones.add(693,0.08,1); return
        }
        guard (23...937).contains(p.x) && (94...429).contains(p.y) else { return }
        guard p.distance(track.point(track.closestProgress(p)))>34 else { inform("塔需要摆在跑道两侧的草地"); return }
        guard towers.allSatisfy({ $0.p.distance(p)>36 }) else { inform("相邻塔需要更多空间"); return }
        let price = [55,90,70][selection]
        guard money>=price else { inform("需要 \(price) 枚金币"); return }
        money -= price; towers.append(Tower(p:p,species:selection)); tones.add(421+Double(selection)*67,0.07,1)
    }
    private func pop(_ i: Int,_ amount: Int,_ blast: Bool) {
        guard balloons[i].layers>0 else { return }
        if balloons[i].shell == 1 && !blast { return }
        if balloons[i].shell == 2 && blast { return }
        if balloons[i].shell == 1 || balloons[i].shell == 2 { balloons[i].shell = 0 }
        let removed = min(amount,balloons[i].layers)
        balloons[i].layers -= removed; score += removed*10; money += removed*2
        flares.append(Flare(p:track.point(balloons[i].track),icy:false,big:false))
        if tick%3 == 0 { tones.add(630+Double(balloons[i].layers)*85,0.025,0) }
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        tick += 1; hintTimer = max(0,hintTimer-1)
        if input.pressed.contains(.alt) { selection = (selection+1)%3 }
        let buttons = input.held.union(input.pressed)
        if buttons.contains(.left) { cursor.x = max(23,cursor.x-2) }
        if buttons.contains(.right) { cursor.x = min(937,cursor.x+2) }
        if buttons.contains(.up) { cursor.y = max(95,cursor.y-2) }
        if buttons.contains(.down) { cursor.y = min(429,cursor.y+2) }
        if input.pressed.contains(.action) { place(cursor) }
        if input.pressed.contains(.click), input.x.isFinite && input.y.isFinite {
            if input.y>=463 && input.y<=509 && input.x>=20 && input.x<473 {
                selection = Int((input.x-20)/151)
            } else if input.x>=0 && input.x<=960 && input.y>=80 && input.y<=440 {
                cursor = GardenPoint(input.x,input.y); place(cursor)
            }
        }
        if tick>=next && sent<quota {
            let wave = sent/12
            var skin = 0
            if wave>=1 && sent%11 == 7 { skin = 1 }
            if wave>=2 && sent%9 == 5 { skin = 2 }
            let n = min(5,1+wave+(sent%4 == 3 ? 1 : 0))
            balloons.append(Balloon(id:sent,track:0,layers:n,shell:skin))
            sent += 1; next += sent%12 == 0 ? 370 : max(23,77-level*7-wave*5)
        }
        for i in towers.indices {
            let t = towers[i]
            towers[i].cd = max(0,t.cd-1)
            guard towers[i].cd == 0 else { continue }
            let reach = Double([139,145,85][t.species]+t.rank*11)
            let near = balloons.indices.filter { j in
                balloons[j].layers>0 && t.p.distance(track.point(balloons[j].track)) < reach
            }
            guard let j = near.filter({ j in
                switch t.species {
                case 0: return balloons[j].shell != 1 && balloons[j].frost == 0
                case 1: return balloons[j].shell != 2
                default: return balloons[j].frost == 0
                }
            }).max(by:{ balloons[$0].track<balloons[$1].track }) else { continue }
            let ahead = track.point(balloons[j].track + (t.species == 0 ? 8 : 0))
            let angle = atan2(ahead.y-t.p.y,ahead.x-t.p.x)
            towers[i].angle = angle
            switch t.species {
            case 0:
                let speed = 4.0+Double(t.rank)*0.35
                darts.append(Dart(p:t.p,vx:cos(angle)*speed,vy:sin(angle)*speed,pierce:t.rank))
                towers[i].cd = 67-8*t.rank
            case 1:
                let center = track.point(balloons[j].track)
                for k in balloons.indices where track.point(balloons[k].track).distance(center)<Double(44+10*t.rank) {
                    pop(k,1+t.rank/2,true); balloons[k].frost = 0
                }
                flares.append(Flare(p:center,icy:false,big:true)); tones.add(97,0.10,2)
                towers[i].cd = 148-10*t.rank
            default:
                for k in near {
                    balloons[k].frost = 125+t.rank*25
                    if t.rank==3 && balloons[k].shell==0 { pop(k,1,false) }
                }
                flares.append(Flare(p:t.p,icy:true,big:true)); tones.add(770,0.08,1)
                towers[i].cd = 358-t.rank*25
            }
        }
        for i in darts.indices.reversed() {
            var dart = darts[i]; dart.p.x += dart.vx; dart.p.y += dart.vy; dart.life -= 1
            for j in balloons.indices where dart.pierce>0 && balloons[j].layers>0 && !dart.hit.contains(balloons[j].id) {
                if dart.p.distance(track.point(balloons[j].track))<13 {
                    dart.hit.insert(balloons[j].id); dart.pierce -= 1
                    if balloons[j].frost == 0 { pop(j,1,false) }
                }
            }
            if dart.life == 0 || dart.pierce == 0 { darts.remove(at:i) } else { darts[i] = dart }
        }
        for j in balloons.indices.reversed() {
            if balloons[j].layers == 0 { balloons.remove(at:j); continue }
            if balloons[j].frost > 0 { balloons[j].frost -= 1 }
            else {
                let speed = 0.61 + Double(balloons[j].layers)*0.12 + Double(level)*0.07
                balloons[j].track += speed
            }
            if balloons[j].track >= track.length {
                lives -= balloons[j].layers; balloons.remove(at:j)
            }
        }
        for i in flares.indices { flares[i].life -= 1 }
        flares.removeAll { $0.life<=0 }
        if lives<=0 { outcome = .lost }
        else if sent == quota && balloons.isEmpty { outcome = .won }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,[0x8cb668,0xa3b36f,0x89b794][level-1])
        for i in 0..<95 {
            let x = Double((i*83+25)%960), y = 72+Double((i*31)%369)
            c.line(x-3,y-2,x,y+2,2,0x719b61); c.line(x,y+2,x+2,y-3,2,0x719b61)
            if i%7==0 { c.circle(x,y-3,2.5,0xffe9a8) }
        }
        track.paint(c,34,0xbd9866,0xf1d49c)
        for d in stride(from:28.0,to:track.length,by:67) {
            let p = track.point(d); c.circle(p.x+2,p.y+3,1.8,0xd5b787)
        }
        for t in towers {
            let p = t.p
            c.circle(p.x,p.y+7,16,0x709562)
            if t.species == 0 {
                c.circle(p.x-10,p.y-4,6,0x875837); c.circle(p.x+10,p.y-4,6,0x875837)
                c.circle(p.x,p.y-4,12,0x815438); c.circle(p.x,p.y,8,0xdcaa74)
                c.circle(p.x+3*cos(t.angle)-3,p.y-5,1.8,0x342e28); c.circle(p.x+3*cos(t.angle)+3,p.y-5,1.8,0x342e28)
                c.line(p.x+7*cos(t.angle),p.y+7*sin(t.angle),p.x+21*cos(t.angle),p.y+21*sin(t.angle),3,0x56403a)
            } else if t.species == 1 {
                c.circle(p.x,p.y+2,15,0x566870); c.circle(p.x,p.y+2,11,0x77878c)
                c.line(p.x,p.y-1,p.x+20*cos(t.angle),p.y+20*sin(t.angle),11,0x37454b)
                c.circle(p.x+20*cos(t.angle),p.y+20*sin(t.angle),3,0x1e2d32)
            } else {
                c.circle(p.x,p.y,15,0x72c0cf)
                for k in 0..<6 {
                    let a = Double(k)*Double.pi/3
                    c.line(p.x,p.y,p.x+12*cos(a),p.y+12*sin(a),2.4,0xf0ffff)
                }
            }
            for n in 0..<t.rank { c.circle(p.x-6+Double(n*6),p.y+17,2.2,0xffe88f) }
        }
        let colors: [UInt32] = [0xda525b,0x538fda,0x5daf77,0xe5bd4c,0xee8dad]
        for b in balloons {
            let p = track.point(b.track)
            let hue: UInt32 = b.frost>0 ? 0xc5edfa : (b.shell == 1 ? 0x83939c : (b.shell == 2 ? 0x4b4653 : colors[max(0,min(4,b.layers-1))]))
            c.line(p.x,p.y+9,p.x+sin(Double(tick+b.id)/13)*3,p.y+22,1,0x625a50)
            c.line(p.x,p.y+5,p.x,p.y+10,10,hue); c.circle(p.x,p.y-2,11,hue)
            c.circle(p.x-4,p.y-6,2.8,0xf9f5e6,0.84)
            if b.shell == 1 { c.line(p.x-8,p.y,p.x+8,p.y,2,0x667680); c.circle(p.x+5,p.y,1,0xe8e6d7) }
        }
        for d in darts { c.line(d.p.x,d.p.y,d.p.x-d.vx*2,d.p.y-d.vy*2,2,0x3b3432) }
        for f in flares {
            let size = (f.big ? 12.0 : 5.0) + Double(18-f.life)*(f.big ? 1.9 : 0.5)
            for k in 0..<7 {
                let a = Double(k)*Double.pi*2/7
                c.line(f.p.x+cos(a)*size*0.55,f.p.y+sin(a)*size*0.55,f.p.x+cos(a)*size,f.p.y+sin(a)*size,2,f.icy ? 0xc4f7ff : 0xffefae,Double(f.life)/18)
            }
        }
        c.line(cursor.x-22,cursor.y,cursor.x-15,cursor.y,2,0xfff8d2); c.line(cursor.x+15,cursor.y,cursor.x+22,cursor.y,2,0xfff8d2)
        gardenHUD(c,"飞镖小岛  /  \(["折返草原","沙洲环道","热带阶梯"][level-1])","金币 \(money)     爱心 \(max(0,lives))     波次 \(min((quota+11)/12,sent/12+1))/\((quota+11)/12)",0xf4b65c)
        c.rect(0,452,960,88,0x3c5041)
        for i in 0..<3 {
            let x = Double(20+151*i)
            c.rect(x,465,144,39,selection == i ? 0xffdc8f : 0xaebc86)
            c.text(["飞镖猴   55","炸弹炮   90","冰冻塔   70"][i],x+14,473,17,0x33473b)
        }
        c.text(hintTimer>0 ? hint : "铅皮用炸弹，黑球用飞镖",501,472,17,0xffeab7)
        c.text("点击塔升级  ·  高级飞镖能穿透多个气球  ·  炮击可打碎冻结的气球",22,512,13,0xf3e9c4)
        gardenBanner(c,outcome,"气球全部拦截！","气球突破了终点")
    }
}
