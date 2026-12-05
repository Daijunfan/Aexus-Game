import Foundation
import OldGamesArcadeCore

private let scales = [261.63,329.63,392.0,523.25,440.0,349.23,293.66,392.0]

final class Taiko: Session20 {
    struct Beat { var at: Int, kind: Int, end: Int, tapped = 0 }
    var beats: [Beat] = []
    override init(_ level: Int) {
        super.init(level)
        var t = 48
        for n in 0..<(21+self.level*5) {
            let k = n%7 == 5 ? 2 : [0,0,1,0,1,1,0,1][(n+self.level-1)%8]
            let length = k == 2 ? period : 0
            beats.append(Beat(at:t,kind:k,end:t+length))
            t += (n%4 == 1 ? period/2 : period) + length
        }
    }
    override func step(_ i: InputFrame) {
        guard outcome == .playing else { return }; tick += 1
        if tick % period == 0 { tone(88,0.06,2) }
        accentTrack([0,5,7,12,10,7,5,2],period,196,1)
        if progress >= beats.count { finish(); return }
        let b = beats[progress], d = tick-b.at
        let don = ready(i), ka = hitButton(i,.alt) || hitButton(i,.secondary)
        if don || ka {
            tone(don ? 115 : 466,don ? 0.14 : 0.05,don ? 2 : 1)
            if b.kind == 2 && tick >= b.at-11 && tick <= b.end+11 {
                beats[progress].tapped += 1; score += 14; flash("DRUMROLL")
            } else if b.kind < 2 && abs(d) <= 12 {
                if (b.kind == 0 && don) || (b.kind == 1 && ka) { grade(d) } else { miss("WRONG SIDE") }
                progress += 1
            }
        }
        if progress < beats.count && progress >= 0 && beats[progress].at == b.at && tick > b.end+12 {
            if b.kind == 2 && b.tapped >= 2 { point("ROLL ×\(b.tapped)") } else { miss() }; progress += 1
        }
    }
    override func draw(_ c: Canvas) {
        backdrop(c,gold,"祭囃子  ·  太鼓道场","DON  鼓面       KA  鼓边       金色长鼓可连续敲打")
        for k in 0..<11 { let x = Double(k*92+20); c.line(x,99,x,132,2,gold,0.4); c.panel(x-14,127,28,38,10,k%2==0 ? red : ivory); c.rect(x-10,164,20,4,gold) }
        c.panel(38,209,888,112,38,0x532D40); c.line(65,265,897,265,2,ivory,0.3)
        c.ring(168,265,37,5,ivory)
        for b in beats.dropFirst(progress) {
            let x = 168 + Double(b.at-tick)*3.55
            if x>935 { break }; let ink = b.kind==0 ? red : b.kind==1 ? blue : gold
            if b.kind==2 { c.panel(x,246,Double(b.end-b.at)*3.55,38,18,gold) }
            c.circle(x,265,27,ivory); c.circle(x,265,22,ink); c.circle(x-7,263,3,night); c.circle(x+7,263,3,night); c.line(x-4,273,x+4,273,2,night)
        }
        c.circle(117,382,50,0x723746); c.circle(109,374,48,red); c.ring(109,374,44,5,ivory)
        c.text("咚",93,349,34,ivory); c.text("谱面  \(min(progress+1,beats.count)) / \(beats.count)",203,365,23,ivory)
    }
}

final class EchoBirds: Session20 {
    var answered = Set<Int>()
    var rounds: Int { 3+level }
    func timing(_ t:Int)->(Int,Int,Int) {
        if t<144 { return (0,t,18) }; return (1+(t-144)/(period*8),(t-144)%(period*8),period)
    }
    func pattern(_ round: Int) -> [Int] {
        let all = [[0,2],[0,1,3],[0,2,3],[1,2],[0,1,2],[1,3]]
        return all[(round+level-1)%all.count]
    }
    override func step(_ i: InputFrame) {
        guard outcome == .playing else { return }; tick += 1
        let t = tick-30
        guard t>=0 else { return }
        let (r,local,unit)=timing(t); let p=pattern(r)
        if r>=rounds { finish(); return }
        if local%unit==0 {
            if local<unit*4 && p.contains(local/unit) { tone(scales[(local/unit+r)%8],0.12,0) }
            else { tone(90,0.035,2) }
        }
        if ready(i) {
            tone(580,0.08)
            let j = Int((Double(local)/Double(unit)).rounded())-4
            if (0..<4).contains(j), p.contains(j), abs(local-(j+4)*unit)<=13, !answered.contains(r*4+j) {
                answered.insert(r*4+j); grade(local-(j+4)*unit)
            } else { miss("LISTEN") }
        }
        for j in p where local==(j+4)*unit+14 && !answered.contains(r*4+j) { miss() }
        progress = r
    }
    override func draw(_ c: Canvas) {
        backdrop(c,mint,"回声岛  ·  节奏天国","前四拍听示范，后四拍照样回应")
        let (r,t,unit)=timing(max(0,tick-30)); let pos=t/unit, p=pattern(r)
        c.circle(748,176,48,gold); c.panel(35,346,890,83,36,0x284F52)
        for j in 0..<7 {
            let x=Double(j)*157; c.circle(x,358+Double(j%2)*12,66,0x27505A); c.circle(x+35,384,50,0x407A77)
        }
        for k in 0..<2 {
            let x=Double(275+k*397), singing = k==0 ? pos<4 && p.contains(pos) && t%unit<min(17,unit/2) : feedbackEnd>tick && feedbackEnd-tick>55
            let y=singing ? 284.0 : 298.0
            c.line(x-10,y+18,x-10,348,4,gold); c.line(x+8,y+18,x+8,348,4,gold)
            c.circle(x,y,36,k==0 ? blue : red); c.circle(x+22,y-19,25,k==0 ? blue : red)
            c.circle(x+31,y-23,4,night); c.poly([CGPoint(x:x+42,y:y-20),CGPoint(x:x+63,y:y-(singing ? 11 : 17)),CGPoint(x:x+42,y:y-11)],gold)
        }
        for j in 0..<8 { c.circle(Double(274+j*59),174,j==pos ? 16 : 8,j<4 ? blue : red) }
        c.text(pos<4 ? "听  ·  LISTEN" : "答  ·  ECHO",391,389,21,ivory)
    }
}

final class Audition: Session20 {
    var phrase = [Int](), entered = 0, round = 0
    override var stateKey: String { super.stateKey+"|\(entered)" }
    override init(_ level: Int) { super.init(level); next() }
    func next() { entered=0; phrase=(0..<(3+level)).map { ($0*$0+round*3+$0*level+level-1)%4 } }
    override func step(_ i: InputFrame) {
        guard outcome == .playing else { return }; tick+=1
        let width=period*6, local=(tick-1)%width
        if local%period==0 { tone(local==period*5 ? 523 : 157,0.08,2) }
        accentTrack([0,7,10,7,5,9,12,9],period/2,146.83,3)
        for (n,b) in lanes.enumerated() where i.pressed.contains(b) && entered<phrase.count {
            if phrase[entered]==n { entered+=1; tone(scales[n],0.075); flash("STEP") }
            else { entered=0; miss("RESET") }
        }
        if ready(i) && local>=period*4 {
            if abs(local-period*5)<=14 && entered==phrase.count { grade(local-period*5) } else { miss("TIMING") }
            tick += width-local-1
        }
        if (tick-1)%width==width-1 {
            if !ready(i) { miss() }; round+=1; progress=round
            if round>=4+level { finish() } else { next() }
        }
    }
    override func draw(_ c: Canvas) {
        backdrop(c,lilac,"舞池信号  ·  劲舞团","按箭头排好舞步，游标进入金框时按动作键")
        let local=(max(0,tick-1))%(period*6)
        for j in 0..<3 {
            let x=Double(250+j*225), y=245.0, phase=Double(tick)/Double(period)*Double.pi
            let swing=cos(phase+Double(j))*17
            c.circle(x,y-73,15,inks[j]); c.line(x,y-54,x+swing,y-9,11,inks[j])
            c.line(x,y-47,x-31,y-61+swing,7,inks[j]); c.line(x,y-43,x+34,y-24-swing,7,inks[j])
            c.line(x+swing,y-9,x-24,y+34,8,inks[j]); c.line(x+swing,y-9,x+21,y+34,8,inks[j])
        }
        let start=480.0-Double(phrase.count-1)*42
        for (k,n) in phrase.enumerated() { c.panel(start+Double(k)*84-30,306,60,61,13,k<entered ? 0x376455 : 0x303653); c.arrow(start+Double(k)*84,336,n,18,k<entered ? mint : inks[n]) }
        c.panel(126,406,708,12,6,0x353D60); c.panel(700,398,35,28,7,gold,0.55); c.circle(126+708*Double(local)/Double(period*6),412,10,ivory)
    }
}

struct LaneNote { let lane:Int, at:Int, length:Int; var started=false, done=false }
enum HighwayStyle { case guitar, dance, turntable }
final class Highway: Session20 {
    let style: HighwayStyle
    var notes = [LaneNote](), heldLane = -1, scratchFlip = false
    var charge = 0, powerEnd = 0, groove = 50
    var scratchAngle: Double?, scratchDelta = 0.0
    init(_ level:Int,_ style:HighwayStyle) {
        self.style=style; super.init(level)
        var t=50
        for k in 0..<(22+4*self.level) {
            let count=style == .turntable ? 5 : 4
            let lane=(k*3 + k/4 + self.level-1)%count
            let duration=k%6==3 && lane<4 ? period : 0
            notes.append(LaneNote(lane:lane,at:t,length:duration)); t += duration+(k%4==2 ? period/2 : period)
            if style == .dance && self.level>=2 && k%8==6 { notes.append(LaneNote(lane:(lane+2)%4,at:t-((k%4==2) ? period/2 : period),length:0)) }
        }
    }
    override var stateKey:String { super.stateKey+"|\(notes.filter{$0.started}.count)|\(heldLane)|\(charge)|\(groove)" }
    override func step(_ i: InputFrame) {
        guard outcome == .playing else { return }; tick+=1
        if tick%period==0 { tone(102,0.055,2) }
        switch style {
        case .guitar: accentTrack([0,0,7,0,3,5,7,5],period/2,98,1)
        case .dance: accentTrack([0,7,12,10,5,9,12,14],period/2,130.81,3)
        case .turntable: accentTrack([0,-1,3,0,7,5,-1,3],max(1,period/2),110,2)
        }
        heldLane=lanes.firstIndex(where:{i.held.contains($0)}) ?? -1
        let previousHits = hits, previousMisses = misses, previousScore = score
        if style == .guitar && charge >= 4 && i.pressed.contains(.alt) {
            powerEnd = tick+period*6; charge=0; flash("OVERDRIVE"); tone(880,0.18,3)
        }
        var scratching=false
        if style == .turntable && i.held.contains(.click) {
            let dx=i.x-100, dy=i.y-304, r=hypot(dx,dy)
            if r>12 && r<65 {
                let a=atan2(dy,dx)
                if let prior=scratchAngle {
                    let change=atan2(sin(a-prior),cos(a-prior))
                    if abs(change)<0.9 { scratchDelta+=change }
                    if abs(scratchDelta)>0.25 { scratching=true; scratchDelta=0 }
                }
                scratchAngle=a
            } else { scratchAngle=nil; scratchDelta=0 }
        } else { scratchAngle=nil; scratchDelta=0 }
        for n in notes.indices where !notes[n].done {
            let b=notes[n], delta=tick-b.at
            if delta < -14 { continue }
            let key: Button=b.lane==4 ? .alt : lanes[b.lane]
            let held = i.held.contains(key) || i.pressed.contains(key)
            if b.started {
                if !held && delta<b.length-8 { notes[n].done=true; miss("RELEASE") }
                else if delta>=b.length { notes[n].done=true; point("SUSTAIN",135) }
            } else {
                let trigger=style == .guitar ? (ready(i) && held) : (i.pressed.contains(key) || (b.lane==4 && scratching))
                if abs(delta)<=13 && trigger {
                    tone(b.lane==4 ? 135 : scales[b.lane], b.length>0 ? 0.33 : 0.13,style == .guitar ? 1 : 0)
                    if b.lane==4 { scratchFlip.toggle() }
                    if b.length>0 { notes[n].started=true; flash("HOLD") }
                    else { notes[n].done=true; grade(delta) }
                } else if delta>13 { notes[n].done=true; miss() }
            }
        }
        if style == .guitar && hits>previousHits {
            if powerEnd>tick { score += score-previousScore } else { charge=min(6,charge+1) }
        }
        if style == .turntable {
            groove = min(100,max(0,groove+4*(hits-previousHits)-13*(misses-previousMisses)))
        }
        progress=notes.filter{$0.done}.count
        let depleted=style == .turntable ? groove<=0 : misses>=8
        if depleted { outcome = .lost } else if progress==notes.count { finish() }
    }
    override func draw(_ c: Canvas) {
        let guitar=style == .guitar, ddr=style == .dance, count=style == .turntable ? 5 : 4
        backdrop(c,guitar ? gold : (ddr ? mint : lilac),guitar ? "失真公路  ·  吉他英雄" : (ddr ? "霓虹舞台  ·  跳舞机" : "唱针工房  ·  劲爆节拍"),guitar ? "按住对应方向品格，同时按动作键拨弦" : (ddr ? "箭头到达上沿时踩下方向键，长箭头须持续按住" : "方向键对应四键，第五轨按副键刮碟"))
        let left=208.0, gap=Double(546/count), line=ddr ? 148.0 : 396.0
        if guitar {
            c.circle(101,332,44,0xA8644E); c.circle(113,297,29,0xB77956)
            c.line(106,313,134,173,11,0x976A59); c.line(106,313,134,173,3,ivory,0.75)
            c.panel(124,150,22,38,6,0xAF835A); c.panel(82,324,30,10,4,night)
            for j in 0..<6 { c.panel(56+Double(j)*15,397,11,13,3,j<charge ? gold:0x38415B) }
            c.text(powerEnd>tick ? "POWER ×2" : "副键爆发",61,419,14,gold)
        } else if ddr {
            for j in 0..<4 {
                let x=108.0+[-39.0,0.0,0.0,39.0][j], y=291.0+[0.0,39.0,-39.0,0.0][j]
                c.panel(x-17,y-17,34,34,6,j==heldLane ? ivory:0x354456); c.arrow(x,y,j,10,inks[j])
            }
            c.text("DANCE PAD",63,375,14,mint)
        } else {
            c.circle(100,304,63,0x344052); c.circle(100,304,57,0x151C2F)
            for j in 0..<5 { c.ring(100,304,24+Double(j)*6,1,lilac,0.27) }
            c.circle(100,304,18,lilac)
            let angle=Double(tick)/40+(scratchFlip ? 1.6:0)
            c.line(100,304,100+cos(angle)*49,304+sin(angle)*49,3,ivory)
            c.line(146,223,161,252,5,gold); c.line(161,252,143,277,5,gold)
            c.text("SCRATCH",64,388,15,lilac)
        }
        c.panel(181,101,590,342,23,ddr ? 0x193443 : guitar ? 0x3D3241 : 0x232D49)
        for j in 0..<count {
            let x=left+Double(j)*gap+gap/2, ink=j==4 ? lilac : inks[j]
            c.line(x,116,x,428,2,ink,0.24)
            if ddr { c.arrow(x,line,j,23,ivory) }
            else if j==4 { c.circle(x,line,21,0x101827); c.ring(x,line,21,3,lilac); c.line(x,line,x+(scratchFlip ? 14 : -14),line-12,3,lilac) }
            else { c.panel(x-30,line-12,60,24,9,heldLane==j ? ivory : ink,0.75) }
            if !ddr { c.text(j==4 ? "SCR" : arrows[j],x-9,409,16,ivory) }
        }
        for b in notes where !b.done {
            let y=line+(ddr ? 1.0 : -1.0)*Double(b.at-tick)*2.15
            if y<95-Double(b.length)*2.15 || y>446+Double(b.length)*2.15 { continue }
            let x=left+Double(b.lane)*gap+gap/2, ink=b.lane==4 ? lilac : inks[b.lane]
            if b.length>0 { let end=y+(ddr ? 1 : -1)*Double(b.length)*2.15; c.line(x,min(430,max(105,y)),x,min(430,max(105,end)),12,ink,0.6) }
            if y>=106 && y<=432 {
                if ddr { c.arrow(x,y,b.lane,19,ink) } else { c.panel(x-29,y-7,58,14,7,ink); c.rect(x-15,y-4,30,3,ivory,0.85) }
            }
        }
        for k in 0..<8 { let on=style == .turntable ? groove > k*12 : k<8-misses; c.panel(823,398-Double(k)*23,49,13,4,on ? mint : 0x3B3C52) }
    }
}
