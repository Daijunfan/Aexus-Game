import Foundation
import OldGamesArcadeCore

let p16game03 = Cartridge("pack16-03","乒乓球","Table Tennis","体育竞技",
    "左右移拍，上下调站位。主键发球或上旋抽击，副键削球。落台后在球靠近拍面时出手，偏心击球能变线。P2 方向键或击球键加入双人对战。每两球换发，10 平后逐球换发，11 分领先两分取胜。",make:{ PingPong($0) },demo:{ t in
        InputFrame(held: t < 20 ? [.left] : (t < 70 ? [.right] : []),pressed:t == 7 ? [.action] : [])
    })

private final class PingPong: SportsAudioBank, ArcadeGame {
    let level: Int
    var score = 0, other = 0, hits = 0, bounce = 0, pause = 0, flash = 0
    var px = -16.0, pz = 1.0, cx = 14.0, x = 0.0, z = 0.0, h = 0.0
    var vx = 0.0, vz = 0.0, vh = 0.0, sideSpin = 0.0, spin = 0.0
    var live = false, last = true, service = true, dual = false
    var cz = 99.0
    var label = "准备发球", outcome = Outcome.playing
    var humanServe: Bool { score >= 10 && other >= 10 ? (score+other).isMultiple(of:2) : ((score+other)/2).isMultiple(of:2) }
    init(_ n: Int) { level = min(3,max(1,n)); super.init() }
    var stateKey: String { "\(score)/\(other)/\(hits)/\(bounce)/\(Int(px*3))/\(Int(pz*3))/\(Int(x*3))/\(Int(z*3))/\(Int(h*3))/\(live)/\(dual)/\(Int(cx*3))/\(Int(cz*3))" }
    func project(_ a: Double,_ depth: Double,_ height: Double = 0) -> (Double,Double) {
        let factor = 1 - depth * 0.0034
        return (480 + a*4.5*factor,425 - depth*2.5 - height*2.7)
    }
    func serve(_ who: Bool) {
        tone(who ? 534 : 672,0.04,voice: 1)
        last = who; live = true; service = true; bounce = 0; hits = 1
        x = who ? px : cx; z = who ? 1 : 99; h = 13
        vz = who ? 1.02 : -1.02
        vx = (who ? -x*0.55 : (px > 0 ? -32.0 : 32.0)-x)/80
        vh = -0.29; sideSpin = 0; spin = 0; label = "发球 · 两跳"
    }
    func strike(_ who: Bool,_ slice: Bool,_ offset: Double) {
        tone(slice ? 430 : 735,0.036,voice: 1)
        hits += 1; bounce = 0; last = who; service = false
        let t = slice ? 78.0 : 51.0 + max(0,7-h)*0.8
        let targetZ = who ? (slice ? 67.0 : 84.0) : (slice ? 31.0 : 14.0)
        var targetX = (who || dual) ? x*0.15 + offset*3.8 : (px > 0 ? -30.0 : 30.0) + sin(Double(hits+score))*Double(8-level)
        targetX = min(54,max(-54,targetX))
        sideSpin = offset*0.00074; spin = slice ? -1 : 1
        vx = (targetX-x)/t-sideSpin*(t+1)*0.5
        vz = (targetZ-z)/t; vh = (0-h)/t+0.038*(t+1)*0.5
        flash = 15; label = slice ? "反旋削球" : "上旋抽击"
    }
    func point(_ player: Bool,_ why: String) {
        tone(player ? 820 : 315,0.085)
        if player { score += 1 } else { other += 1 }
        label = why; live = false; pause = 85; flash = 0
        if max(score,other) >= 11 && abs(score-other) >= 2 { outcome = score > other ? .won : .lost }
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        let second: Set<Button> = [.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]
        if !dual && (!i.held.isDisjoint(with: second) || !i.pressed.isDisjoint(with: second)) { dual = true }
        let secondMove = (i.held.contains(.p2Right) ? 1.0 : 0) - (i.held.contains(.p2Left) ? 1.0 : 0)
        if dual {
            cx = max(-59,min(59,cx + secondMove*0.78))
            if i.held.contains(.p2Down) { cz = max(78,cz-0.35) }
            if i.held.contains(.p2Up) { cz = min(108,cz+0.35) }
        }
        let secondDrive = i.pressed.contains(.p2Action), secondSlice = i.pressed.contains(.p2Alt)
        let lateral = (i.held.contains(.right) ? 1.0 : 0) - (i.held.contains(.left) ? 1.0 : 0)
        px = min(59,max(-59,px + lateral*0.78))
        if i.held.contains(.up) { pz = min(22,pz+0.35) }
        if i.held.contains(.down) { pz = max(-8,pz-0.35) }
        if i.held.contains(.click) && i.x.isFinite { px = min(59,max(-59,(i.x-480)/4.5)) }
        let drive = i.pressed.contains(.action) || i.pressed.contains(.click)
        let slice = i.pressed.contains(.alt) || i.pressed.contains(.secondary)
        if !live {
            if pause > 0 { pause -= 1; return }
            x = humanServe ? px : cx; z = humanServe ? 1 : 99; h = 13
            if humanServe ? (drive || slice) : (!dual || secondDrive || secondSlice) { serve(humanServe) }
            return
        }
        flash = max(0,flash-1)
        let oldZ = z
        vx += sideSpin; x += vx; z += vz; vh -= 0.038; h += vh
        if (oldZ-50)*(z-50)<=0 && h < 5.7 { point(!last,"触网"); return }
        if h <= 0 {
            tone(335,0.024,voice: 2)
            if abs(x)>60 || z<0 || z>100 {
                point(bounce >= (service ? 2 : 1) ? last : !last,"出界"); return
            }
            let sideOK = last ? z > 50 : z < 50
            if service && bounce == 0 {
                if sideOK { point(!last,"发球失误"); return }
                bounce = 1; h = 0.1; vh = 1.26
            } else if bounce == (service ? 1 : 0) {
                if !sideOK { point(!last,"落点失误"); return }
                bounce += 1; h = 0.1; vh = max(0.65,min(1.21,abs(vh)*0.78))
                vx += sideSpin*26; vz *= (spin < 0 ? 0.73 : 1.04)
            } else { point(last,"二跳得分"); return }
        }
        let ready = bounce == (service ? 2 : 1)
        if !last && ready && z < pz+13 && z > pz-14 && abs(x-px)<16 && h<19 && (drive || slice) {
            strike(true,slice,x-px + lateral*2.0)
        }
        let ideal = last ? max(-57,min(57,x + vx*Double(9+level*3))) : 4.0
        let move = 0.37+Double(level)*0.13
        if !dual { cx += max(-move,min(move,ideal-cx)) }
        if last && ready && z>cz-13 && z<cz+14 && h<19 && abs(x-cx)<(dual ? 16.0 : Double(9+level*2)) {
            if dual {
                if secondDrive || secondSlice { strike(false,secondSlice,x-cx+secondMove*2) }
            } else { strike(false,(hits+other).isMultiple(of:4),x-cx) }
        }
        if z < -25 || z > 125 { point(ready ? last : !last,"落点得分") }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x172737)
        for k in 0..<13 { let a = Double(k)*80; c.line(a,64,a-110,176,6,0x253F51); c.rect(a+7,98,39,3,0x567486) }
        for k in 0..<9 { let a = Double(k)*113; c.rect(a,140,98,22,0x334751); c.line(a+10,150,a+57,150,3,0x9A9D83) }
        c.rect(0,164,960,350,0x69414D)
        for k in 0..<14 { c.line(Double(k)*100-170,502,Double(k)*68,164,2,0x7D4C56) }
        func line(_ a: Double,_ b: Double,_ d: Double,_ e: Double,_ width: Double,_ color: UInt32) {
            let p = project(a,b), q = project(d,e); c.line(p.0,p.1,q.0,q.1,width,color)
        }
        for sx in [-52.0,52] { let p = project(sx,5); c.rect(p.0-4,p.1,9,51,0x29353A); c.circle(p.0,p.1+50,5,0x1B2632) }
        for d in 0...100 { let a = project(-60,Double(d)), b = project(60,Double(d))
            c.line(a.0,a.1,b.0,b.1,3.3,d<50 ? 0x2F7792 : 0x327C99) }
        for d in [0.0,100] { line(-60,d,60,d,2.5,0xEBEDDF) }
        for sx in [-60.0,0,60] { line(sx,0,sx,100,2.2,0xDDE5DA) }
        line(-60,0,60,0,6,0x245269)
        func paddle(_ x: Double,_ z: Double,_ color: UInt32,_ human: Bool) {
            let a = project(x,z,9), f = human ? 1.0 : -1.0
            c.line(a.0+4*f,a.1+3*f,a.0+21*f,a.1+24*f,7,0xD8BE94)
            c.circle(a.0,a.1,15,0xE0CFB1); c.circle(a.0,a.1,12.8,color); c.line(a.0-6,a.1-7,a.0+3,a.1-9,1.5,0xEBA498)
        }
        paddle(cx,cz,0x292833,false)
        let net = project(-64,50), end = project(64,50)
        c.rect(net.0,net.1-16,end.0-net.0,16,0x243641,0.66)
        for j in 0..<75 { let a = net.0+Double(j)*(end.0-net.0)/74; c.line(a,net.1-16,a,net.1,0.7,0xD0D6CF) }
        for j in 0...4 { c.line(net.0,net.1-Double(j)*4,end.0,end.1-Double(j)*4,0.8,0xDBDBD3) }
        c.line(net.0,net.1-16,end.0,end.1-16,2.5,0xF0EDD8)
        let ball = project(x,z,max(0,h)), sh = project(x,z)
        c.circle(sh.0,sh.1,4,0x123D50,0.7); c.circle(ball.0,ball.1,5.2,0xFFCA68); c.circle(ball.0-1.5,ball.1-1.5,1.8,0xFFF0B1)
        paddle(px,pz,0xB83748,true)
        c.rect(0,492,960,48,0x182B36); c.text(label,45,502,16,0xF3D7A1)
        c.text("发球 \(humanServe ? "我方" : "对方")     ·     回合 \(hits)",610,503,15,0xC4D4D5)
        p16HUD(c,"乒乓球",level,score,"\(dual ? "P2" : "对手") \(other)    ·    11 分制",0xFFC267); p16Result(c,outcome)
    }
}
