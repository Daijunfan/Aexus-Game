import Foundation
import OldGamesArcadeCore

let p16game06 = Cartridge("pack16-06","热血足球","Nintendo World Cup","体育竞技",
    "蓝队向右进攻。方向键带球，动作键传向方向所指的队友。按住副键蓄力，松开射门。防守时动作键换人，副键滑铲。上下键控制射门落点。",
    make: { CupPitch($0) }, demo: { t in
        InputFrame(held: t < 28 ? [.right,.up] : (t < 94 ? [.right] : []), pressed: t == 30 ? [.action] : [])
    })

private final class CupPitch: SportsAudioBank, ArcadeGame {
    private struct Runner { var x: Double; var y: Double }
    private var squad: [Runner] = []
    let level: Int
    var chosen = 1, owner: Int? = 1
    var x = 299.0, y = 283.0, vx = 0.0, vy = 0.0
    var goals = 0, against = 0, halfClock = 0, charge = 0, looseDelay = 0, lock = 0
    var lastKicker = 1, tackle = 0, cooldown = 0, flash = 0, banner = "", freeze = 0
    var sky = 0.0, keeperL = 283.0, keeperR = 283.0, aiHold = 0
    var outcome: Outcome = .playing
    var score: Int { goals }
    var stateKey: String { "\(goals):\(against):\(chosen):\(owner ?? -1):\(Int(x)),\(Int(y)):\(Int(vx*10)),\(Int(vy*10)):\(charge):\(squad.map { "\(Int($0.x))/\(Int($0.y))" }.joined(separator: ","))" }

    init(_ selected: Int) { level = max(1,min(3,selected)); super.init(); kickoff(true) }

    private func kickoff(_ home: Bool) {
        squad = [Runner(x: 367,y: 167),Runner(x: 300,y: 283),Runner(x: 421,y: 407),
                 Runner(x: 588,y: 160),Runner(x: 626,y: 282),Runner(x: 548,y: 419)]
        chosen = 1; let k = home ? 1 : 4
        owner = k; x = squad[k].x+6; y = squad[k].y; vx = 0; vy = 0; sky = 0
        keeperL = 283; keeperR = 283; charge = 0; aiHold = 0; lock = 32; tackle = 0
    }

    private func move(_ k: Int,to tx: Double,_ ty: Double,_ speed: Double) {
        let dx = tx-squad[k].x, dy = ty-squad[k].y, scale = min(1,speed/max(0.01,hypot(dx,dy)))
        squad[k].x = min(887,max(73,squad[k].x+dx*scale)); squad[k].y = min(454,max(109,squad[k].y+dy*scale))
    }
    private func nearest(_ range: Range<Int>,_ bx: Double,_ by: Double) -> Int {
        range.min { a,b in hypot(squad[a].x-bx,squad[a].y-by) < hypot(squad[b].x-bx,squad[b].y-by) } ?? range.lowerBound
    }
    private func kick(_ k: Int,_ tx: Double,_ ty: Double,_ speed: Double,_ height: Double) {
        let dx = tx-squad[k].x, dy = ty-squad[k].y, d = max(1,hypot(dx,dy))
        x = squad[k].x+dx/d*13; y = squad[k].y+dy/d*13
        vx = speed*dx/d; vy = speed*dy/d; sky = height
        tone(speed > 9 ? 540 : 194, speed > 9 ? 0.14 : 0.06,voice: 2)
        owner = nil; lastKicker = k; looseDelay = 7; lock = 19; aiHold = 0
    }

    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) { halfClock = 0; goals = 0; against = 0; outcome = .playing; freeze = 0; flash = 0; kickoff(true) }
            return
        }
        if freeze > 0 { freeze -= 1; return }
        halfClock += 1
        if halfClock >= (62-level*4)*120 && goals != against { outcome = goals > against ? .won : .lost; return }
        lock = max(0,lock-1); cooldown = max(0,cooldown-1); tackle = max(0,tackle-1); flash = max(0,flash-1)
        let dx = Double((i.held.contains(.right) ? 1 : 0) - (i.held.contains(.left) ? 1 : 0))
        let dy = Double((i.held.contains(.down) ? 1 : 0) - (i.held.contains(.up) ? 1 : 0))
        let homeBall = owner.map { $0 < 3 } ?? (lastKicker < 3)
        if let carrier = owner, carrier < 3 { chosen = carrier }
        if !homeBall && i.pressed.contains(.action) { chosen = nearest(0..<3,x,y) }
        if !homeBall && i.pressed.contains(.alt) && cooldown == 0 { tackle = 17; cooldown = 85 }
        if tackle > 0 && !homeBall { move(chosen,to:x,y,4.1) }
        else { move(chosen,to:squad[chosen].x+dx*12,squad[chosen].y+dy*12,charge > 0 ? 1.15 : 2.08) }
        let chaseBlue = nearest(0..<3,x,y), chaseRed = nearest(3..<6,x,y)
        for k in squad.indices where k != chosen && k != owner {
            let blue = k < 3, attacking = blue == homeBall
            if (owner == nil || !attacking) && k == (blue ? chaseBlue : chaseRed) {
                move(k,to:x,y,blue ? 1.40 : 1.12+Double(level)*0.21)
            } else {
                let lane = 156+Double(k%3)*128
                let wave = 17*sin(Double(halfClock)*0.016+Double(k))
                let ahead = k%3 == 1 ? 84.0 : 155.0
                let tx = attacking ? x+(blue ? ahead : -ahead) : (blue ? x*0.57+42 : 920-(920-x)*0.57)
                move(k,to:min(824,max(133,tx)),lane+wave,1.30)
            }
        }
        let goalieSpeed = 1.10+Double(level)*0.29
        keeperL += min(1.6,max(-1.6,min(334,max(230,y))-keeperL))
        keeperR += min(goalieSpeed,max(-goalieSpeed,min(334,max(230,y))-keeperR))
        if let k = owner {
            if k >= 3 {
                aiHold += 1
                let lane = 283+Double((k+against)%3-1)*39
                move(k,to:80,lane,1.04+Double(level)*0.17)
                if aiHold > 37 && squad[k].x < 327 {
                    kick(k,41,keeperL >= 283 ? 240 : 327,6.3+Double(level)*0.42,20)
                } else if aiHold > 85 && hypot(squad[k].x-squad[chosen].x,squad[k].y-squad[chosen].y) < 62 {
                    let receiver = (3..<6).filter { $0 != k }.min { a,b in squad[a].x < squad[b].x }
                    if let r = receiver { kick(k,squad[r].x,squad[r].y,6.2,6) }
                }
            } else if i.pressed.contains(.action) {
                let directionX = dx == 0 && dy == 0 ? 1 : dx
                let peers = (0..<3).filter { $0 != k }
                let r = peers.max { a,b in
                    let da = hypot(squad[a].x-squad[k].x,squad[a].y-squad[k].y)
                    let db = hypot(squad[b].x-squad[k].x,squad[b].y-squad[k].y)
                    let sa = ((squad[a].x-squad[k].x)*directionX+(squad[a].y-squad[k].y)*dy)/max(1,da)
                    let sb = ((squad[b].x-squad[k].x)*directionX+(squad[b].y-squad[k].y)*dy)/max(1,db)
                    return sa < sb
                }
                if let r { kick(k,squad[r].x,squad[r].y,7.6,8); chosen = r; charge = 0 }
            } else if i.held.contains(.alt) || i.pressed.contains(.alt) {
                charge = min(90,charge+1)
            } else if charge > 0 {
                let superShot = charge >= 52
                kick(k,923,283+dy*49,5.9+Double(charge)*0.076,superShot ? 33 : 14)
                if superShot { banner = "必杀 · 旋风射门"; flash = 72 }
                charge = 0
            }
            if owner != nil {
                x = squad[k].x+(k < 3 ? 10 : -10); y = squad[k].y; sky = 0
                let marker = k < 3 ? nearest(3..<6,x,y) : nearest(0..<3,x,y)
                let reach = marker == chosen && tackle > 0 ? 36.0 : 12.0
                if lock == 0 && hypot(squad[marker].x-x,squad[marker].y-y) < reach {
                    tone(320,0.055); owner = marker; if marker < 3 { chosen = marker }; lock = 63; aiHold = 0; charge = 0
                }
            }
            return
        }
        let previousX = x, previousY = y
        let travelX = vx, travelY = vy
        x += travelX; y += travelY; vx *= 0.996; vy *= 0.996; sky = max(0,sky-0.41)
        looseDelay = max(0,looseDelay-1)
        if y < 97 || y > 467 { y = min(467,max(97,y)); vy *= -0.65 }

        let enterRight = travelX > 0 && previousX < 906 && x >= 876
        let enterLeft = travelX < 0 && previousX > 54 && x <= 84
        if enterRight || enterLeft {
            let contactX = enterRight ? max(previousX,876) : min(previousX,84)
            let fraction = (contactX-previousX)/travelX
            let contactY = previousY+travelY*fraction
            let keeperY = enterRight ? keeperR : keeperL
            if abs(contactY-283) < 64 && abs(contactY-keeperY) < 19 {
                x = enterRight ? 875 : 85; y = contactY
                vx = -vx*0.83; vy += (y > 283 ? 1.4 : -1.4)
                sky = 9; looseDelay = 6; banner = "门将挡出"; flash = 50
                tone(119,0.085,voice: 1)
                return
            }
        }
        if x < 54 || x > 906 {
            let lineX = x > 906 ? 906.0 : 54.0
            let fraction = travelX == 0 ? 1 : min(1,max(0,(lineX-previousX)/travelX))
            let crossingY = previousY+travelY*fraction
            if abs(crossingY-283) < 64 {
                let blueScored = x > 906
                tone(blueScored ? 940 : 230,0.21)
                if blueScored { goals += 1 } else { against += 1 }
                if max(goals,against) >= 3 || halfClock >= (62-level*4)*120 {
                    outcome = goals > against ? .won : .lost
                } else { kickoff(!blueScored); banner = blueScored ? "蓝队进球！" : "红队进球"; flash = 90; freeze = 55 }
                return
            }
            x = max(54,min(906,x)); vx *= -0.65
        }
        if looseDelay == 0 && sky < 12 {
            let candidate = nearest(0..<6,x,y)
            if hypot(squad[candidate].x-x,squad[candidate].y-y) < 18 {
                owner = candidate; if candidate < 3 { chosen = candidate }; lock = 42; sky = 0
            }
        }
    }

    private func figure(_ c: Canvas,_ px: Double,_ py: Double,_ color: UInt32,_ num: Int,_ slide: Bool) {
        c.line(px-10,py+4,px+12,py+4,7,0x194b43,0.6)
        let shift = slide ? 10.0 : 0.0, bob = sin(Double(halfClock)*0.12+Double(num))*2
        c.line(px-4,py-8,px-6-shift,py+bob,5,0xf0c39a); c.line(px+3,py-9,px+7+shift,py-bob,5,0xf0c39a)
        c.rect(px-8,py-15,16,7,0x233546); c.rect(px-8,py-29+shift,16,16,color)
        c.line(px-8,py-26+shift,px-13,py-17+shift,5,0xedb489); c.line(px+7,py-26+shift,px+12,py-19+shift,5,0xedb489)
        c.circle(px,py-34+shift,7,0xf2bf92); c.rect(px-7,py-41+shift,14,4,0x2e3640)
        c.text("\(num)",px-3,py-29+shift,9,0xffffff)
    }
    func draw(_ c: Canvas) {
        let chalk: UInt32 = 0xe7efd5, blue: UInt32 = 0x318cd0, red: UInt32 = 0xe46155
        c.rect(0,0,960,540,0x182f3f); c.rect(22,73,916,410,0x3a956b)
        for n in 0..<7 { c.rect(25+Double(n)*130,75,65,407,0x338a64) }
        for gy in [95.0,469.0] { c.line(53,gy,907,gy,2,chalk) }
        for gx in [53.0,907.0,480.0] { c.line(gx,95,gx,469,2,chalk) }
        for k in 0..<40 {
            let a = Double(k)*Double.pi/20, b = Double(k+1)*Double.pi/20
            c.line(480+58*cos(a),283+58*sin(a),480+58*cos(b),283+58*sin(b),2,chalk)
        }
        c.circle(480,283,3,chalk)
        for gx in [53.0,907.0] {
            let d = gx < 400 ? 1.0 : -1.0
            c.line(gx,181,gx+116*d,181,2,chalk); c.line(gx+116*d,181,gx+116*d,385,2,chalk); c.line(gx,385,gx+116*d,385,2,chalk)
            c.rect(min(gx,gx-23*d),219,23,128,0xafc7bd,0.65)
            for j in 0...8 { c.line(gx,219+Double(j)*16,gx-23*d,219+Double(j)*16,1,chalk) }
            c.line(gx,219,gx-23*d,219,4,chalk); c.line(gx,347,gx-23*d,347,4,chalk); c.line(gx-23*d,219,gx-23*d,347,4,chalk)
        }
        figure(c,73,keeperL,0xe8b648,1,false); figure(c,889,keeperR,0xa57ec4,1,false)
        for k in squad.indices.sorted(by: { squad[$0].y < squad[$1].y }) {
            let p = squad[k]
            if k == chosen {
                c.line(p.x-12,p.y+7,p.x+12,p.y+7,4,0xffd35e)
                c.line(p.x-4,p.y-52,p.x,p.y-47,3,0xffd35e); c.line(p.x,p.y-47,p.x+4,p.y-52,3,0xffd35e)
            }
            figure(c,p.x,p.y,k < 3 ? blue : red,k%3+6,k == chosen && tackle > 0)
        }
        c.circle(x,y+3,4,0x28553d,0.7)
        if sky > 17 && lastKicker < 3 { c.line(x-vx*2.8,y-sky-vy*2.8,x,y-sky,7,0xffcf68,0.79) }
        c.circle(x,y-sky,6,0xfff5d6); c.circle(x,y-sky,2.4,0x293541)
        c.rect(57,504,185,10,0x33556a); c.rect(57,504,Double(charge)*2,10,charge >= 52 ? 0xffd575 : 0x68bbe0)
        c.text(flash > 0 ? banner : "传球  /  蓄力射门",268,494,16,chalk)
        let seconds = max(0,(62-level*4)-halfClock/120)
        p16HUD(c,"热血足球",level,goals,"蓝 \(goals) : \(against) 红    \(seconds == 0 ? "金球" : "\(seconds) s")",0x7bcfa7)
        p16Result(c,outcome)
    }
}
