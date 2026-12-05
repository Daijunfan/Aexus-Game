import Foundation
import OldGamesArcadeCore

let p16game11 = Cartridge("pack16-11","迷你高尔夫","Mini Golf","体育竞技",
    "左右转动瞄准线，按住空格蓄力、松开推杆。也可点击草坪，距离决定力度。避开沙坑与池塘，在杆数上限内打完三洞。",
    make: { GardenPutt($0) }, demo: { t in
        InputFrame(held: t >= 4 && t < 66 ? [.action] : [], pressed:t == 4 ? [.action] : [])
    })

private final class GardenPutt: SportsAudioBank, ArcadeGame {
    struct Obstacle {
        let x,y,w,h: Double
        init(_ x:Double,_ y:Double,_ w:Double,_ h:Double) { self.x=x; self.y=y; self.w=w; self.h=h }
    }
    let level: Int
    var hole = 0, strokes = 0, completed = 0, grace = 0
    var x = 0.0, y = 0.0, vx = 0.0, vy = 0.0, prevX = 0.0, prevY = 0.0
    var cupX = 0.0, cupY = 0.0, angle = 0.0, power = 0.0
    var moving = false, charging = false
    var rails = [Obstacle](), ponds = [Obstacle](), sand = [Obstacle]()
    var note = "选择角度，松键击球"
    var outcome = Outcome.playing
    var layout: Int { (hole+level-1)%3 }
    var budget: Int { [16,14,12][level-1] }
    var score: Int { max(0,completed*100 + (strokes > 0 ? max(0,budget-strokes)*2 : 0)) }
    var stateKey: String { "\(hole)|\(strokes)|\(moving)|\(Int(x*10)),\(Int(y*10))|\(Int(angle*1000))|\(Int(power*100))" }
    init(_ n:Int) { level = max(1,min(3,n)); super.init(); resetHole() }
    func resetHole() {
        switch layout {
        case 0:
            x=150; y=389; cupX=806; cupY=180
            rails=[Obstacle(415,122,22,207)]
            ponds=[]
            sand=[Obstacle(550,314,168,69)]
        case 1:
            x=144; y=183; cupX=802; cupY=391
            rails=[Obstacle(338,254,18,195),Obstacle(607,117,18,199)]
            ponds=[Obstacle(423,295,94,67)]
            sand=[Obstacle(656,332,102,63)]
        default:
            x=143; y=399; cupX=801; cupY=193
            rails=[Obstacle(285,117,16,170),Obstacle(458,323,115,17),Obstacle(680,285,17,164)]
            ponds=[Obstacle(362,190,135,86)]
            sand=[Obstacle(544,135,116,54),Obstacle(772,347,71,64)]
        }
        vx=0; vy=0; moving=false; charging=false; power=0
        angle=atan2(cupY-y,cupX-x)
        prevX=x; prevY=y
    }
    func putt(_ energy:Double) {
        guard !moving else { return }
        let speed=1.55+6.25*min(1,max(0,energy))
        tone(520+energy*230, 0.049)
        vx=cos(angle)*speed; vy=sin(angle)*speed
        moving=true; charging=false; strokes+=1; power=0
        prevX=x; prevY=y; note="球正在滚动"
    }
    func inside(_ r:Obstacle) -> Bool {
        let dx = (x-r.x-r.w/2)/(r.w/2), dy = (y-r.y-r.h/2)/(r.h/2)
        return dx*dx+dy*dy < 1
    }
    func stop() {
        vx=0; vy=0; moving=false
        if strokes >= budget { outcome = .lost }
        else { note="调整方向，准备下一杆" }
    }
    func bounce(_ r:Obstacle) {
        let nx = max(r.x,min(r.x+r.w,x)), ny = max(r.y,min(r.y+r.h,y))
        let dx=x-nx, dy=y-ny, d=hypot(dx,dy)
        if d > 0.0001 && d < 5.8 {
            let ax=dx/d, ay=dy/d, dot=vx*ax+vy*ay
            x += ax*(5.8-d); y += ay*(5.8-d)
            if dot < 0 {
                if dot < -0.6 { tone(266, 0.032, voice: 1) }
                vx -= 1.85*dot*ax; vy -= 1.85*dot*ay
            }
        }
    }
    func step(_ i:InputFrame) {
        guard outcome == .playing else { return }
        if grace>0 { grace-=1; return }
        if !moving {
            if i.held.contains(.left) { angle -= 0.018 }
            if i.held.contains(.right) { angle += 0.018 }
            angle = angle.truncatingRemainder(dividingBy: 2*Double.pi)
            if i.pressed.contains(.click) && (70...889).contains(i.x) && (113...451).contains(i.y) {
                angle=atan2(i.y-y,i.x-x)
                putt(min(1,hypot(i.x-x,i.y-y)/420))
            } else if i.held.contains(.action) || i.pressed.contains(.action) {
                charging=true; power=min(1,power+0.012)
            } else if charging { putt(power) }
            return
        }
        for _ in 0..<3 {
            x += vx/3; y += vy/3
            if x<78 { x=78; vx=abs(vx)*0.84 }
            if x>883 { x=883; vx = -abs(vx)*0.84 }
            if y<120 { y=120; vy=abs(vy)*0.84 }
            if y>445 { y=445; vy = -abs(vy)*0.84 }
            for r in rails { bounce(r) }
            if ponds.contains(where:inside) {
                tone(123.47, 0.14, voice: 2)
                x=prevX; y=prevY; strokes+=1; stop()
                note="落水罚一杆，回原处重打"
                return
            }
            if hypot(x-cupX,y-cupY) < 12 && hypot(vx,vy)<4.4 {
                tone(987.77, 0.22)
                completed+=1; moving=false
                if completed==3 { outcome = .won }
                else if strokes >= budget { outcome = .lost }
                else { hole+=1; resetHole(); note="漂亮的推杆！下一洞"; grace=32 }
                return
            }
        }
        let friction = sand.contains(where:inside) ? 0.945 : 0.992
        vx *= friction; vy *= friction
        if hypot(vx,vy)<0.12 { stop() }
    }
    func ellipse(_ c:Canvas,_ r:Obstacle,_ color:UInt32) {
        c.context.setFillColor(c.color(color))
        c.context.fillEllipse(in:CGRect(x:r.x,y:r.y,width:r.w,height:r.h))
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x183e39)
        for j in 0..<14 {
            let px=Double(j)*76+15
            c.circle(px,93+Double(j%3)*5,17,0x24594d)
            c.circle(px-5,88+Double(j%3)*5,10,0x38705a)
        }
        c.rect(61,104,840,359,0x453d30)
        c.rect(65,108,832,351,0xc79359)
        c.rect(73,116,816,333,0x64a66c)
        for j in 0..<12 where j%2==0 { c.rect(73+Double(j)*68,116,68,333,0x74b175) }
        for r in sand {
            ellipse(c,r,0xac9b65)
            ellipse(c,Obstacle(r.x+2,r.y+3,r.w-4,r.h-5),0xeacd89)
            for j in 0..<14 {
                let t=Double(j)*2.4
                let xx=r.x+r.w*(0.5+0.37*cos(t)), yy=r.y+r.h*(0.5+0.33*sin(t*1.4))
                c.line(xx,yy,xx+4,yy-1,1,0xbe9e65)
            }
        }
        for r in ponds {
            ellipse(c,r,0x427855)
            ellipse(c,Obstacle(r.x+3,r.y+3,r.w-6,r.h-6),0x418d9a)
            for j in 0..<4 {
                let xx=r.x+r.w*(0.21+0.11*Double(j)), yy=r.y+r.h*(0.38+0.09*Double(j))
                c.line(xx,yy,xx+r.w*0.23,yy,2,0x82bdba)
            }
        }
        for r in rails {
            c.rect(r.x+3,r.y+4,r.w,r.h,0x457957)
            c.rect(r.x,r.y,r.w,r.h,0x946643)
            c.rect(r.x,r.y,r.w,4,0xedc189)
            c.rect(r.x,r.y,3,r.h,0xcc9b69)
        }
        c.circle(cupX,cupY+1,11,0xb5cf8e)
        c.circle(cupX,cupY,9,0x243e36)
        c.line(cupX,cupY,cupX,cupY-42,2,0xf5f1d4)
        for j in 0..<15 { c.line(cupX+1,cupY-41+Double(j),cupX+25-Double(j)*1.45,cupY-41+Double(j),1.4,0xef6755) }
        if !moving {
            for j in 1...8 {
                let d=Double(j)*10+12
                c.circle(x+cos(angle)*d,y+sin(angle)*d,1.7,0xffffdc)
            }
            c.line(x-cos(angle)*13,y-sin(angle)*13,x-cos(angle)*34,y-sin(angle)*34,3,0xd2bd8a)
        }
        c.circle(x+2,y+3,6,0x466e4f)
        c.circle(x,y,5.5,0xf8f6e5)
        c.circle(x-1.4,y-1.4,1.6,0xffffff)
        c.text(note,72,480,17,0xe9e1b1)
        c.text("力度",642,480,16,0xe9e1b1)
        c.rect(692,488,187,9,0x356354)
        c.rect(692,488,187*power,9,0xeac36e)
        p16HUD(c,"迷你高尔夫",level,score,"第 \(hole+1) 洞  ·  已用 \(strokes)/\(budget) 杆",0xe8c681)
        p16Result(c,outcome)
    }
}
