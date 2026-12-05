import Foundation
import OldGamesArcadeCore

enum VertRamp {
    static let cart = Cartridge("pack17-15","极速滑板","Skate or Die","竞速与跑酷",
        "谷底按住↓蓄速，接近管沿按动作键豚跳。空中左右转体，按住动作键抓板，着地前松开自动对坡。限时达标，进阶场还要完成指定动作；R 重开。",
        make: { VertSession($0) }, demo: { t in
            InputFrame(held: (45..<120).contains(t) ? [.down] : [], pressed: t == 93 ? [.action] : [])
        })
}

private final class VertSession: P17Sound, ArcadeGame {
    let level: Int
    var pos = -0.82, velocity = 0.003, side = 1.0
    var inAir = false, air = 0, airtime = 74, clock = 0, grabs = 0, landings = 0, bails = 0
    var angle = 0.0, turned = 0.0, chain = 0, banner = 0, ollie = 0, landingLine = ""
    var approach = 0.0, energy = 0.0
    var score = 0, outcome: Outcome = .playing
    var signatureLanded = false
    var holdingGrab = false
    var depth: Double { [148.0, 163.0, 176.0][level-1] }
    var challenge: String {
        if level == 1 { return "自由赛" }
        if signatureLanded { return "指定动作 ✓" }
        return level == 2 ? "指定：抓板 12 帧" : "指定：抓板 180°"
    }
    var goal: Int { 360+220*level }
    var timeLimit: Int { (83-4*level)*120 }
    var stateKey: String { "\(Int(pos*1000))|\(Int(velocity*10000))|\(air)|\(Int(angle*50))|\(grabs)|\(score)|\(bails)|\(outcome.rawValue)" }

    init(_ l: Int) { level = min(3,max(l,1)) }
    func reset() {
        pos = -0.82; velocity = 0.003; inAir = false; air = 0; clock = 0; grabs = 0; signatureLanded = false; holdingGrab = false
        angle = 0; turned = 0; chain = 0; banner = 0; ollie = 0; landingLine = ""
        bails = 0; landings = 0; score = 0; energy = 0; outcome = .playing
    }
    func wrap(_ a: Double) -> Double { atan2(sin(a),cos(a)) }
    func rampY(_ u: Double) -> Double { 426-depth*u*u }
    func tangent(_ u: Double) -> Double { atan(-2*depth*u/279) }

    func step(_ input: InputFrame) {
        if input.pressed.contains(.alt) { reset(); return }
        guard outcome == .playing else { return }
        clock += 1; banner = max(0,banner-1)
        if clock >= timeLimit { outcome = .lost; return }
        let button: Set<Button> = [.action,.click,.up]
        if inAir {
            air += 1
            let target = tangent(side)
            let turn = (input.held.contains(.right) ? 1.0 : 0) - (input.held.contains(.left) ? 1.0 : 0)
            let grab = !input.held.isDisjoint(with:button)
            holdingGrab = grab
            if turn != 0 {
                let delta = turn*(grab ? 0.078 : 0.116)
                angle += delta; turned += delta
            } else if !grab {
                angle += max(-0.11,min(0.11,wrap(target-angle)))
            }
            if grab { grabs += 1 }
            guard air >= airtime else { return }
            inAir = false; pos = side*0.985
            velocity = -side*max(0.0038,min(0.008,approach*0.88))
            if abs(wrap(angle-target)) > 0.73-Double(level)*0.06 || grab {
                tone(82, 0.16, 0.22, 3)
                bails += 1; chain = 0; velocity *= 0.55; landingLine = "BAIL    •    松开抓板，对齐管沿"
                if bails == 3 { outcome = .lost }
            } else {
                let turns = Int((abs(turned)+0.3)/(.pi))
                chain = min(5,chain+1); landings += 1
                let points = (42+turns*58+min(80,grabs)*2+airtime/5)*chain
                tone(330 + Double(chain)*73, 0.14, 0.16, 1)
                score += points
                let trick = turns > 0 ? "\(turns*180)°" : "STRAIGHT AIR"
                landingLine = "\(trick)  \(grabs>10 ? "INDY" : "")   ×\(chain)   +\(points)"
                signatureLanded = signatureLanded || level == 1 || (grabs >= 12 && (level == 2 || turns >= 1))
                if score >= goal && signatureLanded { outcome = .won }
            }
            angle = target; banner = 145; air = 0; return
        }
        if !input.pressed.isDisjoint(with:button) { ollie = 28 } else { ollie = max(0,ollie-1) }
        let direction = velocity < 0 ? -1.0 : 1.0
        velocity -= pos*0.000091
        let pumping = (input.held.contains(.down) || input.held.contains(.p2Down)) && abs(pos) < 0.55
        if pumping { velocity += direction*0.000040 }
        velocity = max(-0.0138,min(0.0138,velocity*0.99982))
        pos += velocity
        energy = min(1,abs(velocity)/0.012)
        if abs(pos) >= 1 {
            side = pos > 0 ? 1 : -1; pos = side
            approach = abs(velocity)
            airtime = Int(46+min(0.011,approach)*3100)+(ollie>0 ? 26 : 0)
            tone(246.94, 0.08, 0.12, 2)
            angle = tangent(side); inAir = true; air = 0; turned = 0; grabs = 0; ollie = 0
        }
    }

    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x8bd8cf)
        c.circle(763,112,62,0xffdb86)
        for i in 0..<12 {
            let x = Double(i)*89
            let h = Double((i*37)%72+27)
            c.rect(x,277-h,79,h,0x70aaa4); c.rect(x+8,268-h,46,9,0x70aaa4)
        }
        for j in 0..<2 {
            let x = j==0 ? 84.0 : 876.0
            c.line(x,278,x-4,163,7,0x435b53)
            for k in -2...2 {
                c.line(x-4,163,x+Double(k)*16,150+Double(abs(k))*5,5,0x416b58)
            }
        }
        let lipY = rampY(1)
        c.rect(0,lipY,201,455-lipY,0xae694c); c.rect(759,lipY,201,455-lipY,0xae694c)
        for j in 0..<82 {
            let u = -1 + Double(j)/41, u2 = u+1/41.0
            let x1 = 480+279*u, x2 = 480+279*u2, y1 = rampY(u), y2 = rampY(u2)
            let wood: UInt32 = (j/3)%2==0 ? 0xd68b5c : 0xe4a36f
            c.context.beginPath(); c.context.move(to: CGPoint(x:x1,y:y1))
            c.context.addLine(to:CGPoint(x:x2+0.5,y:y2)); c.context.addLine(to:CGPoint(x:x2+0.5,y:455))
            c.context.addLine(to:CGPoint(x:x1,y:455)); c.context.closePath(); c.context.setFillColor(c.color(wood)); c.context.fillPath()
            c.line(x1,y1,x2,y2,4,0x613e33)
        }
        c.line(0,lipY,201,lipY,7,0xf6e5ad); c.line(759,lipY,960,lipY,7,0xf6e5ad)
        c.rect(0,455,960,85,0x233c43)
        c.text("VERT SERIES   /   SANTA CRUZ",34,472,15,0xa3d4c8)
        c.text("↓ PUMP      ← → SPIN      ● GRAB",560,472,15,0xffe3aa)
        let phase = inAir ? min(1,Double(air)/Double(airtime)) : 0
        let riderX = 480+279*pos+(inAir ? side*32*sin(.pi*phase) : 0)
        let riderY = rampY(pos)-(inAir ? Double(airtime)*1.2*4*phase*(1-phase) : 0)
        c.context.saveGState(); c.context.translateBy(x:riderX,y:riderY-4)
        c.context.rotate(by:inAir ? angle : tangent(pos))
        c.line(-17,-3,15,-3,4,0xfe6186); c.line(15,-3,19,-6,3,0xfe6186)
        c.circle(-10,0,3,0x202a35); c.circle(11,0,3,0x202a35)
        let crouch = inAir && holdingGrab ? 7.0 : 0
        c.line(-9,-7,-11,-18+crouch,5,0x263849); c.line(-11,-18+crouch,0,-25+crouch,5,0x263849)
        c.line(0,-25+crouch,11,-15+crouch,5,0x263849); c.line(11,-15+crouch,9,-7,5,0x263849)
        c.line(0,-25+crouch,-4,-38+crouch,9,0xdf4c59)
        c.line(-3,-34+crouch,9,inAir && holdingGrab ? -9 : -30+crouch,4,0x804834)
        c.circle(-5,-46+crouch,7,0xb97c51); c.line(-13,-50+crouch,2,-50+crouch,5,0xffd357)
        c.context.restoreGState()
        c.rect(19,18,922,61,0x233c43,0.95)
        c.text("SKATE OR DIE    /    HEAT 0\(level)",35,27,18,0xffdc93)
        c.text("得分 \(score) / \(goal)",35,53,13,0xffffff)
        c.text("\((timeLimit-clock+119)/120)s     失误 \(bails)/3",710,34,18,0xffffff)
        c.text(challenge,409,22,14,0xffe0af)
        c.rect(407,50,165,7,0x41636a); c.rect(407,50,165*energy,7,0xe5a353)
        if banner>0 && outcome == .playing { c.text(landingLine,313,110,16,0x213c43) }
        if outcome != .playing {
            c.rect(302,184,356,102,0x203742,0.95)
            c.text(outcome == .won ? "HEAT CLEARED" : "SESSION OVER",331,202,25,0xffce77)
            c.text("得分 \(score)     选择「重新开始」",332,247,16,0xecf1db)
        }
    }
}
