import Foundation
import OldGamesArcadeCore

final class PulseDoctor: Session20 {
    var treated = Set<Int>()
    var cycle: Int { period*7 }
    override func step(_ i: InputFrame) {
        guard outcome == .playing else { return }; tick += 1
        let lead = tick < 126, unit = lead ? 18 : period
        let elapsed = lead ? tick : tick-126
        let r = lead ? 0 : 1+elapsed/cycle, phase = elapsed%(unit*7), beat = phase/unit
        if r==4+level { finish(); return }
        if phase%unit==0 && (r<1 || level==1 || beat%3 != 2) { tone(beat==6 ? 390 : (beat%2==0 ? 184 : 226),0.07,2) }
        if ready(i) {
            let offset=phase-6*unit
            if abs(offset)<=13 && !treated.contains(r) { treated.insert(r); grade(offset); tone(784,0.18) }
            else { miss("OFF BEAT"); tone(90,0.07,1) }
        }
        if phase==6*unit+14 && !treated.contains(r) { miss() }
        progress=r
    }
    override func draw(_ c:Canvas) {
        backdrop(c,mint,"第七脉冲  ·  节奏医生","跟随六次脉冲，第七拍按下动作键")
        c.panel(47,115,865,293,25,0x172F38)
        for j in 0..<30 { c.line(72+Double(j)*28,135,72+Double(j)*28,384,1,mint,0.08) }
        for j in 0..<8 { c.line(67,148+Double(j)*32,887,148+Double(j)*32,1,mint,0.08) }
        let unit = tick < 126 ? 18 : period
        let phase = (tick < 126 ? tick : tick-126)%(unit*7), cursor=78.0+Double(phase)*794/Double(unit*7)
        func wave(_ x:Double)->Double {
            let f=(x-78)/794*7, v=f-floor(f)
            if v>0.15 && v<0.25 { return 17*sin((v-0.15)*Double.pi*10) }
            if v>0.29 && v<0.39 { return -83*sin((v-0.29)*Double.pi*10) }
            if v>0.40 && v<0.52 { return 34*sin((v-0.40)*Double.pi/0.12) }; return 0
        }
        var x=78.0
        while x<cursor { let end=min(x+3,cursor); c.line(x,254+wave(x),end,254+wave(end),3,mint); x=end }
        c.circle(cursor,254+wave(cursor),6,ivory)
        for j in 0..<7 { let px=115+Double(j)*114; c.circle(px,359,13,j==phase/unit ? (j==6 ? red : mint) : 0x33555A); c.text("\(j+1)",px-5,346,15,ivory) }
        c.text("病床 0\(min(progress+1,level+4))     /     0\(level+4)",57,421,18,mint)
    }
}

final class CircleClub: Session20 {
    struct Target { let start:Int, span:Int, p:CGPoint, q:CGPoint, mode:Int }
    var track = [Target](), active=false, samples=0, travel=0.0, lastAngle:Double?
    override var stateKey:String { super.stateKey+"|\(active)|\(samples)|\(Int(travel*10))" }
    override init(_ level:Int) {
        super.init(level); var t=54
        for j in 0..<(10+self.level*2) {
            let m=j%6==5 ? 2 : (j%4==2 ? 1 : 0)
            let x=240+Double((j*137)%450), y=178+Double((j*61)%146)
            let span=m==2 ? period*3 : period
            track.append(Target(start:t,span:m==0 ? 0 : span,p:CGPoint(x:x,y:y),q:CGPoint(x:x+(x>480 ? -140 : 140),y:y+(y>255 ? -58 : 58)),mode:m))
            t += (m==0 ? 0 : span)+period*2
        }
    }
    override func step(_ i:InputFrame) {
        guard outcome == .playing else { return }; tick+=1
        accentTrack([0,7,9,12,5,9,12,14],period/2,164.81,1)
        guard progress<track.count else { finish(); return }
        let t=track[progress], d=tick-t.start
        let hold=i.held.contains(.click) || i.pressed.contains(.click)
        func near(_ p:CGPoint,_ radius:Double)->Bool { hypot(i.x-p.x,i.y-p.y)<radius }
        if !active && i.pressed.contains(.click) && abs(d)<=16 && (t.mode==2 || near(t.p,39)) {
            tone(440+Double(progress%5)*65,0.11)
            if t.mode==0 { grade(d); progress+=1; return }
            active=true; samples=0; travel=0; lastAngle=nil; flash(t.mode==1 ? "FOLLOW" : "SPIN")
        } else if !active && i.pressed.contains(.click) { miss("AIM") }
        if active && hold {
            if t.mode==1 {
                let f=min(1,max(0,Double(d)/Double(t.span)))
                if near(CGPoint(x:t.p.x+(t.q.x-t.p.x)*f,y:t.p.y+(t.q.y-t.p.y)*f),48) { samples+=1 }
            } else if hypot(i.x-t.p.x,i.y-t.p.y)>15 {
                let a=atan2(i.y-t.p.y,i.x-t.p.x)
                if let last=lastAngle {
                    let delta = atan2(sin(a-last),cos(a-last))
                    if abs(delta) < 0.9 { travel += delta }
                }
                lastAngle=a
            }
        }
        if active && d>=t.span {
            if (t.mode==1 && Double(samples)>Double(t.span)*0.65) || (t.mode==2 && abs(travel)>Double.pi*2) { point("CLEAR",160) } else { miss() }
            active=false; progress+=1
        } else if !active && d>16 { miss(); progress+=1 }
    }
    override func draw(_ c:Canvas) {
        backdrop(c,lilac,"应援剧场  ·  押忍应援团","点中收缩外圈，拖动滑轨，或绕圆心转动")
        c.panel(45,104,870,331,25,0x28223C)
        for n in 0..<18 { let x=65+Double((n*137)%827), y=120+Double((n*77)%290); c.line(x-3,y,x+3,y,1,lilac,0.32); c.line(x,y-3,x,y+3,1,lilac,0.32) }
        guard progress<track.count else { return }
        for k in (progress..<min(track.count,progress+2)).reversed() {
            let t=track[k], ink=inks[k%4], alpha=k==progress ? 1.0 : 0.27
            if t.mode==1 { c.line(t.p.x,t.p.y,t.q.x,t.q.y,54,ivory,alpha); c.line(t.p.x,t.p.y,t.q.x,t.q.y,47,ink,alpha) }
            if t.mode==2 { c.ring(t.p.x,t.p.y,63,7,ink,alpha); let a=Double(tick)/15; c.line(t.p.x,t.p.y,t.p.x+cos(a)*48,t.p.y+sin(a)*48,7,ink,alpha) }
            c.circle(t.p.x,t.p.y,31,ink,alpha); c.ring(t.p.x,t.p.y,32,3,ivory,alpha); c.text("\(k+1)",t.p.x-10,t.p.y-14,23,ivory)
            if k==progress {
                let radius=32+min(85,max(0,Double(t.start-tick))*0.85); c.ring(t.p.x,t.p.y,radius,3,ivory,0.82)
                if active && t.mode==1 { let f=min(1,max(0,Double(tick-t.start)/Double(t.span))); c.ring(t.p.x+(t.q.x-t.p.x)*f,t.p.y+(t.q.y-t.p.y)*f,33,5,ivory) }
            }
        }
    }
}

final class DrumMarch: Session20 {
    let orders=[[0,0,0,1],[1,1,0,1],[2,2,0,1]]
    var entered=[Int](), distance=0, guardHP=4, soldiers=6, resolved = -1, word = "MARCH"
    override var stateKey:String { super.stateKey+"|\(entered)|\(distance)|\(guardHP)|\(soldiers)" }
    func position() -> (Int,Int) {
        let t=tick-45
        return (Int((Double(t)/Double(period)).rounded()), t-Int((Double(t)/Double(period)).rounded())*period)
    }
    override func step(_ i:InputFrame) {
        guard outcome == .playing else { return }; tick+=1
        let (beat,error)=position()
        if error==0 && beat>=0 { tone(beat%4==0 ? 126 : 86,0.065,2) }
        if let key=[Button.left,.right,.down].firstIndex(where:{i.pressed.contains($0)}) {
            tone([156.0,275,98][key],0.1,2)
            if beat>=0 && abs(error)<=13 && beat/4 != resolved && beat%4==entered.count {
                entered.append(key); flash(["PATA","PON","CHAKA"][key])
            } else { miss("OFF BEAT") }
        }
        if beat>=0 && beat%4==3 && error==14 && resolved != beat/4 {
            resolved=beat/4; let command=orders.firstIndex(of:entered); entered.removeAll()
            let threat=distance>=2 && guardHP>0
            switch command {
            case 0: if !threat { distance+=1; point("MARCH") } else { soldiers-=1; miss("BLOCKED") }; word="MARCH"
            case 1: if threat { guardHP-=1; point("STRIKE",130) } else { flash("OUT OF RANGE") }; word="STRIKE"
            case 2: point("GUARD",45); word="GUARD"
            default: miss("SCATTER"); word="WAIT"
            }
            if threat && guardHP>0 && resolved%3==2 && command != 2 { soldiers-=2; flash("HIT") }
            if guardHP<=0 && distance>=4 { outcome = .won }
            if soldiers<=0 || resolved>14+level*2 { outcome = .lost }
            progress=distance
        }
    }
    override init(_ level:Int) { super.init(level); guardHP=2+self.level }
    override func draw(_ c:Canvas) {
        backdrop(c,gold,"行军之歌  ·  啪嗒砰","行进 ←←←→      突击 →→←→      防守 ↓↓←→      每拍一个音")
        c.panel(39,101,882,330,19,0xD07B65); c.circle(745,163,41,gold)
        for k in 0..<9 { let x=Double(k*120)-Double(distance*18); c.poly([CGPoint(x:x-65,y:311),CGPoint(x:x+54,y:177+Double(k%3)*25),CGPoint(x:x+159,y:311)],0xA46264) }
        c.rect(39,310,882,120,0x543C4B)
        let bounce=abs(sin(Double(tick)/Double(period)*Double.pi))*11
        for k in 0..<max(0,soldiers) {
            let x=89+Double(k)*55+Double(distance)*23,y=299-bounce
            c.circle(x,y,23,night); c.circle(x+4,y-2,15,ivory); c.circle(x+8,y-2,6,night)
            c.line(x-4,y+20,x-12,y+35,4,night); c.line(x+7,y+19,x+15,y+30,4,night)
            c.line(x+20,y+15,x+32,y-42,3,night); c.poly([CGPoint(x:x+29,y:y-35),CGPoint(x:x+39,y:y-60),CGPoint(x:x+39,y:y-32)],night)
        }
        if guardHP>0 { c.panel(663,258,88,63,15,night); c.ring(705,273,22,8,red); c.text("×\(guardHP)",690,300,16,ivory) }
        for n in 0..<4 { let x=370.0+Double(n)*70; c.circle(x,378,21,n<entered.count ? inks[entered[n]] : 0x78505C); if n<entered.count { c.text(["←","→","↓"][entered[n]],x-9,361,19,ivory) } }
        c.text(word,74,370,17,ivory)
    }
}

final class PianoTiles20: Session20 {
    var row=0, shift=0.0
    func tile(_ n:Int)->Int { let v=n+level-1; return (v*7+v/3+v/7)%4 }
    override var stateKey:String { super.stateKey+"|\(row)" }
    override func step(_ i:InputFrame) {
        guard outcome == .playing else { return }; tick+=1
        shift+=0.36+Double(level)*0.14+Double(row)*0.006
        let j=tile(row)
        var selection=lanes.firstIndex(where:{ i.pressed.contains($0) })
        if i.pressed.contains(.click) {
            let targetY=371+shift
            if i.x>=240 && i.x<720 && abs(i.y-targetY)<33 { selection=Int((i.x-240)/120) }
            else { miss("WHITE TILE"); outcome = .lost; return }
        }
        if let selected=selection {
            if selected==j {
                point("NOTE",70); tone([261.63,329.63,392.0,523.25][j],0.22); row+=1; progress=row; shift=max(-112,shift-67)
                if row>=24+level*8 { outcome = .won }
            } else { miss("WHITE TILE"); outcome = .lost }
        }
        if shift>65 { miss(); outcome = .lost }
    }
    override func draw(_ c:Canvas) {
        backdrop(c,blue,"黑白键  ·  钢琴块","点最下方黑键，或使用对应方向键")
        c.panel(224,94,512,350,14,0x435169)
        c.context.saveGState(); c.context.clip(to:CGRect(x:240,y:104,width:480,height:329)); c.rect(240,104,480,329,ivory)
        for cidx in 0..<5 { c.line(240+Double(cidx)*120,104,240+Double(cidx)*120,433,1,0xB4AA94) }
        for k in 0..<8 {
            let y=371+shift-Double(k)*67, x=240+Double(tile(row+k))*120
            c.line(240,y+33,720,y+33,1,0xB4AA94); c.panel(x+3,y-31,114,61,6,k==0 ? 0x243756 : night)
            if k==0 { c.text(arrows[tile(row+k)],x+46,y-19,26,gold) }
        }
        c.context.restoreGState(); c.text("\(row)",80,230,43,ivory); c.text("NOTES",78,282,15,blue)
    }
}
