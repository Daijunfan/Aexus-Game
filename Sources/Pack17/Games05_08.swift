import Foundation
import CoreGraphics
import OldGamesArcadeCore

enum P17B {
    static let games: [Cartridge] = [
        Cartridge("pack17-05","公路赛车","Out Run","竞速与跑酷","↑/动作键加速，↓刹车，左右转向。避开车流，在检查点前选择左右路线。", make: { BRaceFinish($0) { BCoast($0) } }, demo: { t in
            InputFrame(held: t < 35 ? [.up] : t < 80 ? [.up,.left] : [.up,.right])
        }),
        Cartridge("pack17-06","摩托英豪","Excitebike","竞速与跑酷","动作键油门，X 键涡轮，上下换道。左右控制车身俯仰，与坡面同角落地。", make: { BRaceFinish($0) { BMoto($0) } }, demo: { t in
            InputFrame(held: t < 66 ? [.action,.alt] : [.action,.right], pressed: t == 30 ? [.up] : [])
        }),
        Cartridge("pack17-07","越野拉力","Sega Rally","竞速与跑酷","↑/动作键油门，↓脚刹，左右转向，X 键手刹。按领航提示调整入弯速度，通过各赛段。", make: { BRaceFinish($0) { BRally($0) } }, demo: { t in
            InputFrame(held: t < 54 ? [.up] : [.up,.right])
        }),
        Cartridge("pack17-08","微型机器","Micro Machines","竞速与跑酷","↑/动作键油门，左右转向，↓制动。沿餐桌标线依次通过旗门，跑完两圈并击败蓝车。", make: { BRaceFinish($0) { BTable($0) } }, demo: { t in
            InputFrame(held: t < 78 ? [.up] : [.up,.right])
        })
    ]
}

private let bdt = 1.0 / 120.0
private func bclip(_ v:Double,_ lo:Double,_ hi:Double)->Double { min(hi,max(lo,v)) }
private func bAxis(_ f:InputFrame)->Double {
    (f.held.contains(.right) ? 1.0 : 0.0) - (f.held.contains(.left) ? 1.0 : 0.0)
}
private func bGas(_ f:InputFrame)->Bool { f.held.contains(.up) || f.held.contains(.action) }
private func bPoly(_ c:Canvas,_ pts:[CGPoint],_ col:UInt32) {
    guard let first=pts.first else { return }
    let ctx=c.context
    ctx.setFillColor(c.color(col)); ctx.beginPath(); ctx.move(to:first)
    for p in pts.dropFirst(){ctx.addLine(to:p)}
    ctx.closePath();ctx.fillPath()
}
private func bp(_ x:Double,_ y:Double)->CGPoint { CGPoint(x:x,y:y) }
private func bHeader(_ c:Canvas,_ name:String,_ data:String,_ accent:UInt32){
    c.rect(0,0,960,47,0x12232b);c.rect(0,44,960,3,accent)
    c.text(name,23,9,21,0xfff4d7);c.text(data,405,13,16,0xe6eee1)
}

private final class BRaceFinish: ArcadeGame, ArcadeAudioSource {
    let inner:any ArcadeGame
    init(_ raw:Int,_ f:(Int)->any ArcadeGame){inner=f(min(3,max(1,raw)))}
    func drainAudioEvents()->[ArcadeTone]{(inner as? any ArcadeAudioSource)?.drainAudioEvents() ?? []}
    var score:Int{inner.score}
    var outcome:Outcome{inner.outcome}
    var stateKey:String{inner.stateKey}
    func step(_ input:InputFrame){
        if inner.outcome == .playing {inner.step(input)}
    }
    func draw(_ c:Canvas){
        inner.draw(c)
        if inner.outcome != .playing {
            c.rect(295,205,370,105,0x162638,0.95)
            c.text(inner.outcome == .won ? "FINISH  /  完赛" : "RACE OVER  /  未完赛",322,216,27,0xffcc6c)
            c.text("重新开始     SCORE  \(score)",322,264,17,0xfff6db)
        }
    }
}

// Out Run. Traffic has its own speed along the road; the two exits buy
// different amounts of time and lead into different scenery.
private final class BCoast: P17Sound, ArcadeGame {
    private struct Car {var d:Double;let x,v:Double;let paint:UInt32}
    private var traffic:[Car]=[]
    let level:Int
    var d=0.0, v=0.0, x=0.0, remaining=28.0
    var sector=0, route=0, combo=0, bonus=0, spawn=0, bump=0
    var outcome:Outcome = .playing
    var score:Int {Int(d)*3+bonus}
    var stateKey:String{"\(Int(d)):\(Int(x*150)):\(Int(v*4)):\(sector):\(route):\(bonus):\(outcome.rawValue)"}
    var length:Double {620+Double(level)*65}
    init(_ level:Int){self.level=level;route=level-1;remaining=31-Double(level);super.init();fill()}
    private func fill(){
        let colors:[UInt32]=[0xffbd49,0x53d3c4,0x948ee0,0xe4eace]
        while (traffic.last?.d ?? d)<d+525 {
            let laneno=(spawn*5+spawn/3+route)%5
            let gap=Double(52+((spawn*7+level)%8)*6-level*3)
            let dd=max(d+32,traffic.last?.d ?? d)+gap
            traffic.append(Car(d:dd,x:Double(laneno-2)*0.35,v:Double(10+spawn%4*3),paint:colors[spawn%4]))
            spawn+=1
        }
    }
    func step(_ f:InputFrame){
        let steer=bAxis(f), grass=abs(x)>0.96
        let a=(bGas(f) ? 17.0 : -7.5) - (f.held.contains(.down) ? 36.0 : 0) - (grass ? 22.0 : 0)
        v=bclip(v+a*bdt,0,54); x=bclip(x+steer*(1.0+v/36)*bdt-sin(d/106+Double(route))*v*v*bdt*0.00012,-1.23,1.23)
        if bGas(f) && Int(v/8) != Int(max(0,v-a*bdt)/8) {tone(92+v*2.0,0.09,0.14,2)}
        let old=d;d+=v*bdt;remaining-=bdt;bump=max(0,bump-1)
        for i in traffic.indices {
            let oldGap=traffic[i].d-old
            traffic[i].d+=traffic[i].v*bdt
            let gap=traffic[i].d-d, lateral=abs(traffic[i].x-x)
            if abs(gap)<5 && lateral<0.22 && bump==0{v*=0.37;combo=0;bump=95;tone(72,0.19,0.22,3)}
            if oldGap>=0 && gap<0 && lateral>=0.22 {combo+=1;bonus+=lateral<0.47 ? 80*min(combo,5) : 20}
        }
        traffic.removeAll{$0.d < d-18};fill()
        if d>=Double(sector+1)*length {
            sector+=1;tone(700+Double(sector)*90,0.19,0.22,0)
            if sector==3{outcome = .won}
            else {route=(route+(x<0 ? 1:2))%3;remaining+=x<0 ? 24:20;bonus+=x<0 ? 200:500}
        }
        if remaining<=0 && outcome == .playing{outcome = .lost}
    }
    private func center(_ k:Double)->Double {
        480-x*175*k+(1-k)*(1-k)*145*sin(d/106+Double(route))
    }
    private func car(_ c:Canvas,_ cx:Double,_ y:Double,_ s:Double,_ col:UInt32,_ open:Bool){
        c.rect(cx-43*s,y-14*s,86*s,17*s,0x282435)
        c.rect(cx-39*s,y-26*s,78*s,23*s,col)
        bPoly(c,[bp(cx-30*s,y-26*s),bp(cx-20*s,y-42*s),bp(cx+19*s,y-42*s),bp(cx+31*s,y-26*s)],0x244456)
        c.rect(cx-17*s,y-37*s,32*s,6*s,0x7fdbdd);if open{c.circle(cx-10*s,y-30*s,5*s,0xffbc85)}
        c.rect(cx-34*s,y-18*s,12*s,4*s,0xffef9f);c.rect(cx+22*s,y-18*s,12*s,4*s,0xffef9f)
        c.rect(cx-9*s,y-10*s,18*s,5*s,0xfff4ce)
    }
    func draw(_ c:Canvas){
        let skies:[UInt32]=[0x55cbd8,0xffa27c,0xa7ace7], ground:[UInt32]=[0x3ebaa0,0xe1a350,0x72789b]
        c.rect(0,0,960,540,skies[route]);c.circle(758,98,44,0xffdc8a)
        for j in 0..<7 {let a=Double(j)*170-75;bPoly(c,[bp(a,180),bp(a+100,104+Double(j%3)*13),bp(a+185,180)],0x72899d)}
        c.rect(0,179,960,361,ground[route])
        for j in 0..<84 {
            let k=Double(j)/84,k2=Double(j+1)/84
            let y=180+360*k*k, y2=180+360*k2*k2, hw=13+482*k
            let cx=center(k), stripe=(Int(d/3)+Int(50/(k+0.045)))%2==0
            c.rect(cx-hw-7*k,y,2*hw+14*k,y2-y+1,stripe ? 0xffefcb:0xd85654)
            c.rect(cx-hw,y,2*hw,y2-y+1,stripe ? 0x525768:0x555b6b)
            if stripe { for lane in [-0.5,0.0,0.5] {c.rect(cx+lane*hw,y,1+3*k,y2-y+1,0xffe9ac)} }
        }
        for j in (1...10).reversed(){
            let gap=(Double(j)*42-d.truncatingRemainder(dividingBy:42)), k=40/(gap+40), y=180+360*k*k
            let px=center(k)+(j%2==0 ? -1.0:1.0)*(22+550*k)
            c.line(px,y,px+5*k,y-100*k,7*k,0x875340)
            for a in [-2.5,-1.9,-0.75,-0.25,0.08]{c.line(px+5*k,y-100*k,px+5*k+cos(a)*52*k,y-96*k+sin(a)*30*k,8*k,0x196856)}
        }
        for t in traffic.sorted(by:{$0.d>$1.d}) where t.d>d-2 {
            let k=42/(max(0,t.d-d)+42)
            car(c,center(k)+t.x*(13+482*k),180+318*k*k,max(0.09,1.2*k),t.paint,false)
        }
        car(c,480+x*275,493,1.35,bump>0 && bump%12<6 ? 0xffbd7d:0xed4747,true)
        let near=length*Double(sector+1)-d
        if near < 140 && sector < 2 {c.rect(315,75,328,41,0x12655f);c.text("↖ 海岸 +24s         山路 +20s ↗",332,82,19,0xffffdf)}
        bHeader(c,"OUT RUN   /   COAST \(route+1)","\(Int(v*3.6)) km/h      TIME \(max(0,Int(ceil(remaining))))      GATE \(min(3,sector+1))/3",0xff8a74)
    }
}

// Excitebike. A jump is launched by the physical change of slope at a lip;
// both wheels need to be pointing along the ground on first contact.
private final class BMoto: P17Sound, ArcadeGame {
    let level:Int
    var lane=1, ticks=0, stun=0, lock=0, jumps=0, crashes=0
    var distance=0.0, speed=0.0, height=0.0, climb=0.0, pitch=0.0, heat=0.0
    var grounded=true, outcome:Outcome = .playing
    var score:Int{max(0,Int(distance)+jumps*150-crashes*90)}
    var finish:Double{3100+Double(level)*550}
    var limit:Double{34+Double(level)*2}
    var stateKey:String{"\(Int(distance)):\(lane):\(Int(height)):\(Int(pitch*100)):\(Int(heat)):\(lock):\(jumps):\(crashes):\(outcome.rawValue)"}
    init(_ level:Int){self.level=level}
    private func surface(_ x:Double,_ l:Int)->Double {
        let local=(x+Double(l)*62+Double(level-1)*34).truncatingRemainder(dividingBy:605)
        if local>146 && local<227{return (local-146)*0.57}
        if local>=227 && local<276{return (276-local)*0.94}
        if local>352 && local<450 {return (1-cos((local-352)*2*Double.pi/98))*(9+Double(level)*2)}
        if level>=2 && local>500 && local<579{return (1-cos((local-500)*2*Double.pi/79))*12}
        return 0
    }
    private func slope(_ x:Double,_ l:Int)->Double {(surface(x+1,l)-surface(x-1,l))*0.5}
    func step(_ f:InputFrame){
        ticks+=1;lock=max(0,lock-1)
        if stun>0{stun-=1}
        else {
            if grounded {
                if f.pressed.contains(.up){lane=max(0,lane-1)}
                if f.pressed.contains(.down){lane=min(2,lane+1)}
                height=surface(distance,lane)
            }
            let strip=(Int(distance+Double(lane)*67)%605) < 100
            let boost=f.held.contains(.alt) && lock==0
            heat=bclip(heat+(boost ? 26 : (strip ? -43:-15))*bdt,0,100)
            if heat>=99.99 && lock==0{lock=160;speed*=0.62;tone(88,0.28,0.21,3)}
            let cap=lock>0 ? 65.0:(boost ? 247.0:167.0)
            if boost && ticks%46==1{tone(77+speed*0.53,0.085,0.12,2)}
            let gas=f.held.contains(.action)||boost
            let wanted=gas ? cap:0.0
            speed+=bclip(wanted-speed,-80*bdt,(boost ? 156:105)*bdt)
            let prev=distance, oldSlope=slope(prev,lane)
            distance+=speed*bdt
            let floor=surface(distance,lane), grade=slope(distance,lane)
            if grounded && oldSlope>0.08 && oldSlope-grade>0.09 && speed>88{
                tone(380,0.07,0.16,1);grounded=false;climb=speed*oldSlope;pitch=atan(oldSlope)
            }
            if grounded {height=floor; pitch+=(atan(grade)-pitch)*0.28}
            else {
                let turn=bAxis(f)
                climb-=245*bdt;height+=climb*bdt
                pitch=bclip(pitch+(turn*2.4-0.32)*bdt,-1.8,1.8)
                if height<=floor && climb<=speed*grade {
                    grounded=true;height=floor
                    if abs(pitch-atan(grade))>0.68 {stun=72;crashes+=1;speed*=0.23;tone(69,0.18,0.18,3)}
                    else {jumps+=1;tone(490,0.07,0.14,1)}
                    pitch=atan(grade)
                }
            }
        }
        if distance>=finish{outcome = .won}
        else if Double(ticks)*bdt>limit{outcome = .lost}
    }
    private func bike(_ c:Canvas,_ x:Double,_ y:Double,_ tilt:Double,_ color:UInt32){
        func p(_ a:Double,_ b:Double)->CGPoint {bp(x+a*cos(tilt)+b*sin(tilt),y-a*sin(tilt)+b*cos(tilt))}
        func l(_ a:Double,_ b:Double,_ h:Double,_ j:Double,_ w:Double,_ col:UInt32){
            let m=p(a,b),n=p(h,j);c.line(m.x,m.y,n.x,n.y,w,col)
        }
        for i in [-19.0,19.0]{let w=p(i,0);c.circle(w.x,w.y,10,0x243346);c.circle(w.x,w.y,5,0xbad2d4)}
        l(-19,0,-6,-15,4,color);l(-6,-15,12,-11,6,color);l(12,-11,19,0,3,0xdfebe4)
        l(-5,-15,-1,-33,7,0x273957);l(-1,-33,14,-19,4,0xffae6d)
        let head=p(-1,-40);c.circle(head.x,head.y,7,color);c.rect(head.x,head.y-2,7,3,0x233648)
    }
    func draw(_ c:Canvas){
        c.rect(0,0,960,540,0xa4cdde);c.circle(808,103,35,0xffeb9d)
        for j in 0..<14 {let x=Double(j)*92-(distance*0.15).truncatingRemainder(dividingBy:92);c.rect(x,153,72,50,0x526c80);for i in 0..<5{c.rect(x+Double(i)*15,160+Double(i%2*7),9,6,0xf6b67d)}}
        c.rect(0,202,960,45,0x638f63);c.rect(0,247,960,293,0xa75b37)
        let cam=distance-180
        for l in 0..<3{
            let base=319+Double(l)*84
            for u in stride(from:0,to:961,by:7) {
                let x=Double(u), y=base-surface(cam+x,l)
                c.rect(x,y,7,62,l%2==0 ? 0xcd8651:0xd99761);c.rect(x,y,7,3,0xffcb82)
                if Int(max(0,cam+x)+Double(l)*67)%605<100{c.rect(x,y+15,5,5,0x77beb4)}
            }
            let flagX=finish-cam
            if flagX<990 && flagX > -10 {for j in 0..<6{c.rect(flagX,base+Double(j)*9,10,9,j%2==0 ? 0x252c37:0xffefd0)}}
            if lane==l {
                let py=base-height-9
                c.rect(154,base-surface(distance,l)+3,51,4,0x785339,0.65)
                bike(c,180,py,stun>0 ? -0.66:pitch,lock>0 ? 0x92aeb6:0xfa483e)
            }
        }
        c.rect(19,64,168,14,0x304759);c.rect(22,67,162*heat/100,8,heat>76 ? 0xff6354:0xe7b745)
        c.text(lock>0 ? "ENGINE COOLING" : "ENGINE HEAT",22,85,13,0x193244)
        bHeader(c,"EXCITEBIKE   /   MOTO \(level)","\(Int(distance)) / \(Int(finish)) m      \(Int(max(0,limit-Double(ticks)*bdt))) s     JUMPS \(jumps)",0xf19740)
    }
}

// Sega Rally. Each pacenote describes a separate piece of road. Lateral
// slip persists on gravel and ice; braking before the corner reduces it.
private final class BRally: P17Sound, ArcadeGame {
    private struct Note {
        let turn:Double, length:Double
        let surface:Int
        init(_ t:Double,_ n:Double,_ s:Int){turn=t;length=n;surface=s}
    }
    private let notes:[Note]
    let level:Int
    var part=0, splits=0
    var travel=0.0,inPart=0.0,velocity=0.0,side=0.0,slide=0.0,time=0.0,damage=0.0
    var outcome:Outcome = .playing
    var score:Int{max(0,Int(travel*3+Double(splits)*140-damage))}
    var stateKey:String{"\(part):\(Int(inPart)):\(Int(velocity)):\(Int(side*100)):\(Int(slide*100)):\(Int(damage)):\(outcome.rawValue)"}
    init(_ level:Int){
        self.level=level
        if level==1 {
            notes=[Note(0,105,0),Note(0.58,83,1),Note(-0.38,92,1),Note(0,94,0),Note(-0.66,80,1),Note(0.5,125,0),Note(0,74,0)]
        }else if level==2 {
            notes=[Note(0,91,1),Note(-0.85,86,1),Note(0.7,75,2),Note(0.24,125,2),Note(-0.92,95,0),Note(0.5,106,1),Note(0,112,1)]
        }else{
            notes=[Note(0,85,2),Note(0.74,91,2),Note(-0.9,89,2),Note(-0.3,133,1),Note(0.99,80,2),Note(-0.78,82,1),Note(0.4,110,0),Note(0,64,2)]
        }
        time=[31.0,33.0,36.0][level-1]
    }
    func step(_ f:InputFrame){
        let n=notes[part], grip=[1.0,0.71,0.44][n.surface], hand=f.held.contains(.alt)
        let off=abs(side)>0.87
        let a=(bGas(f) ? 13.0:-6.0) - (f.held.contains(.down) ? 35:0) - (hand ? 14:0) - (off ? min(22,velocity*0.85):0)
        let lastGear=Int(velocity/9)
        velocity=bclip(velocity+a*bdt,0,45-damage*0.05)
        if Int(velocity/9)>lastGear {tone(112+velocity*2.3,0.095,0.15,2)}
        let q=velocity/40, response=hand ? 1.65:1.0
        let target=bAxis(f)*min(1.0,velocity/9)*2.25*response - n.turn*q*q*(2.6-grip*0.5)
        slide+=(target-slide)*min(1,bdt*(hand ? 5.5:3.9*grip))
        side+=slide*bdt
        if abs(side)>1.18 {side=bclip(side,-1.18,1.18);velocity*=0.985;damage=min(100,damage+abs(slide)*0.07);slide*=0.65}
        travel+=velocity*bdt;inPart+=velocity*bdt;time-=bdt
        if inPart>=n.length {
            inPart-=n.length
            tone(340+Double(n.surface)*110,0.13,0.18,1)
            if abs(side)<0.7{splits+=1}
            if part+1>=notes.count {outcome = .won;return}
            part+=1
        }
        if time<=0{outcome = .lost}
    }
    private func road(_ ahead:Double)->Double{
        let n=notes[part], next=notes[min(part+1,notes.count-1)], t=ahead/400
        let mix=bclip((inPart+ahead*0.24-n.length)/35,0,1)
        return 448+t*t*200*(n.turn*(1-mix)+next.turn*mix)
    }
    func draw(_ c:Canvas){
        let n=notes[part], surfaceNames=["TARMAC","GRAVEL","SNOW"], verges:[UInt32]=[0x577f60,0xb37f4e,0xb5d6d7], soils:[UInt32]=[0x63727b,0xc4a179,0xe8eeee]
        c.rect(0,45,960,495,verges[n.surface])
        for j in 0..<65{
            let y=48+Double(j)*8,ahead=423-y,cx=road(ahead)
            c.rect(cx-132,y,264,9,soils[n.surface])
            let st=(Int(travel*4+y)/23)%2==0
            c.rect(cx-136,y,6,9,st ? 0xe57a4e:0xfff2d5);c.rect(cx+130,y,6,9,st ? 0xe57a4e:0xfff2d5)
            if j%3==0{c.rect(cx+Double((j*7)%145-73),y,3,2,0x8b9691)}
        }
        for j in 0..<12{
            let y=Double((j*47+Int(travel*4))%521)+40,cx=road(423-y)
            let tx=cx+(j%2==0 ? -1.0:1.0)*Double(165+(j*7)%85)
            c.circle(tx+2,y+5,13,0x425f59,0.42)
            bPoly(c,[bp(tx-16,y+5),bp(tx,y-24),bp(tx+16,y+5)],n.surface==2 ? 0x6b9692:0x3e7055)
        }
        let ctx=c.context, px=448+side*121
        ctx.saveGState();ctx.translateBy(x:px,y:423);ctx.rotate(by:slide*0.13)
        c.rect(-18,-31,36,65,0x213540);c.rect(-15,-33,30,62,0xeeeece);c.rect(-13,-17,26,13,0x244555)
        c.rect(-7,-32,7,57,0xf24f37);c.rect(-12,16,24,5,0x345366);c.rect(-19,25,38,5,0x222e39)
        c.rect(-13,-30,6,4,0xffda69);c.rect(7,-30,6,4,0xffda69)
        ctx.restoreGState()
        let next=notes[min(part+1,notes.count-1)], strength=abs(next.turn)
        c.rect(728,78,211,141,0x213542,0.94);c.text("CO-DRIVER",746,87,15,0xfec76a)
        let arrow = strength<0.1 ? "↑" : (next.turn<0 ? "←":"→")
        c.text(arrow,746,103,51,0xffffe5)
        c.text(strength<0.1 ? "FLAT" : (strength>0.7 ? "TIGHT":"FAST"),812,128,18,0xffdb95)
        c.text("IN \(max(0,Int(n.length-inPart))) m",746,175,18,0xd8e9db)
        bHeader(c,"SEGA RALLY   /   SS\(level)","\(surfaceNames[n.surface])     \(Int(velocity*3.6)) km/h      \(max(0,Int(ceil(time)))) s     \(part+1)/\(notes.count)",0xf6ba67)
    }
}

// Micro Machines. The tabletop is a continuous circuit. Crossing every gate
// in order prevents cutting through the crockery to count a short lap.
private final class BTable: P17Sound, ArcadeGame {
    private let path:[CGPoint]
    let level:Int
    var px=0.0,py=0.0,heading=0.0,speed=0.0,skid=0.0
    var aiX=0.0,aiY=0.0,aiAngle=0.0,aiEdge=0,aiTravel=0.0
    var target=1,gates=0,rivalGates=0,bumps=0,cool=0
    var outcome:Outcome = .playing
    var score:Int{max(0,gates*150+Int(speed)-bumps*10)}
    var stateKey:String{"\(Int(px)):\(Int(py)):\(Int(heading*100)):\(Int(speed)):\(gates):\(rivalGates):\(bumps):\(outcome.rawValue)"}
    init(_ level:Int){
        self.level=level
        switch level {
        case 1: path=[bp(190,155),bp(480,130),bp(754,158),bp(829,304),bp(731,422),bp(454,401),bp(254,445),bp(131,328)]
        case 2: path=[bp(147,184),bp(319,129),bp(481,224),bp(665,132),bp(822,211),bp(806,401),bp(591,415),bp(423,331),bp(242,436),bp(119,329)]
        default:path=[bp(144,161),bp(385,122),bp(539,209),bp(684,132),bp(830,153),bp(794,348),bp(858,429),bp(594,419),bp(450,304),bp(289,405),bp(125,375)]
        }
        let a=path[0],b=path[1],h=atan2(b.y-a.y,b.x-a.x)
        heading=h;aiAngle=h
        px=a.x-sin(h)*12;py=a.y+cos(h)*12
        aiX=a.x+sin(h)*12;aiY=a.y-cos(h)*12
    }
    private func nearest(_ x:Double,_ y:Double)->Double{
        var nearest=Double.infinity
        for i in path.indices{
            let a=path[i],b=path[(i+1)%path.count],dx=b.x-a.x,dy=b.y-a.y
            let t=bclip(((x-a.x)*dx+(y-a.y)*dy)/max(1,dx*dx+dy*dy),0,1)
            nearest=min(nearest,hypot(x-a.x-t*dx,y-a.y-t*dy))
        }
        return nearest
    }
    private func eraser(_ i:Int)->CGPoint{
        let a=path[i],b=path[(i+1)%path.count],dx=b.x-a.x,dy=b.y-a.y
        let len=max(1,hypot(dx,dy)),offset=i%2==0 ? 18.0:-18.0
        return bp((a.x+b.x)*0.5-dy/len*offset,(a.y+b.y)*0.5+dx/len*offset)
    }
    func step(_ f:InputFrame){
        let dist=nearest(px,py),loose=dist>33,gas=bGas(f),brake=f.held.contains(.down)
        let wanted=brake ? 0.0:(gas ? (loose ? 60.0:182.0):0)
        let gear=Int(speed/43)
        speed+=bclip(wanted-speed,-(brake ? 280:125)*bdt,115*bdt)
        if Int(speed/43)>gear {tone(170+speed,0.065,0.12,2)}
        skid+=(bAxis(f)-skid)*min(1,bdt*(loose ? 6:11))
        heading+=skid*bdt*(3.6-speed/158)*min(1,speed/19)
        px=bclip(px+cos(heading)*speed*bdt,21,939);py=bclip(py+sin(heading)*speed*bdt,66,518)
        var collides=hypot(px-aiX,py-aiY)<18
        for i in stride(from:2,to:path.count,by:3){let e=eraser(i);if hypot(px-e.x,py-e.y)<19 {collides=true}}
        cool=max(0,cool-1)
        if collides && cool==0{speed*=0.38;bumps+=1;cool=75;tone(185,0.065,0.17,3)}
        if hypot(px-path[target].x,py-path[target].y)<36 {gates+=1;target=(target+1)%path.count;tone(target==1 ? 830:620,0.09,0.16,0)}
        let a=path[aiEdge],b=path[(aiEdge+1)%path.count],dx=b.x-a.x,dy=b.y-a.y,len=max(1,hypot(dx,dy))
        aiTravel+=bdt*(72+Double(level)*13)
        let t=bclip(aiTravel/len,0,1)
        aiAngle=atan2(dy,dx);aiX=a.x+dx*t+sin(aiAngle)*12;aiY=a.y+dy*t-cos(aiAngle)*12
        if aiTravel>=len {aiTravel-=len;aiEdge=(aiEdge+1)%path.count;rivalGates+=1}
        if gates>=2*path.count{outcome = .won}
        else if rivalGates>=2*path.count{outcome = .lost}
    }
    private func toy(_ c:Canvas,_ x:Double,_ y:Double,_ angle:Double,_ paint:UInt32){
        let ctx=c.context;ctx.saveGState();ctx.translateBy(x:x,y:y);ctx.rotate(by:angle)
        c.rect(-14,-9,28,20,0x533c35,0.35)
        for k in [-10.0,7.0]{c.rect(k,-11,6,22,0x23303b)}
        c.rect(-14,-8,29,16,paint);c.rect(-6,-7,12,14,0x273e47);c.rect(-4,-7,6,14,paint)
        c.rect(9,-6,4,4,0xffed9e);c.rect(9,2,4,4,0xffed9e);ctx.restoreGState()
    }
    func draw(_ c:Canvas){
        let woods:[UInt32]=[0xe0ae72,0xd79b69,0xc89970]
        c.rect(0,47,960,493,woods[level-1])
        for i in 0..<9{let y=Double(i)*68+52;c.line(0,y,960,y,2,0xad774f);for j in 0..<6{let x=Double(j*174+(i%2)*22);c.line(x,y+22,x+87,y+20,1,0xc08d5c)}}
        for i in path.indices{
            let a=path[i],b=path[(i+1)%path.count];c.line(a.x,a.y,b.x,b.y,74,0xf8da9a)
        }
        for i in path.indices{
            let a=path[i],b=path[(i+1)%path.count];c.line(a.x,a.y,b.x,b.y,64,0x677a78)
            let dx=b.x-a.x,dy=b.y-a.y
            for k in 0..<6{let t=Double(k)/6;c.line(a.x+t*dx,a.y+t*dy,a.x+(t+0.065)*dx,a.y+(t+0.065)*dy,2,0xb8c5b1)}
        }
        // A porcelain cup, handle and spoon in the breakfast-table infield.
        c.circle(481,276,45,0xbc8a62);c.circle(477,271,44,0xf6e5c4);c.circle(516,266,14,0xfff1d8);c.circle(516,266,8,woods[level-1])
        c.circle(477,267,33,0xfff3d9);c.circle(477,267,27,0x7d4933);c.circle(468,259,8,0xac7449)
        c.line(348,257,391,282,5,0xe8d7b9);c.circle(396,284,8,0xd6c7a8)
        for i in stride(from:2,to:path.count,by:3){let e=eraser(i);c.rect(e.x-14,e.y-7,28,15,0x4c6564);c.rect(e.x-15,e.y-9,28,14,0xe79b9c);c.rect(e.x-3,e.y-9,15,14,0x88b3c1)}
        let g=path[target]
        c.circle(g.x,g.y,24,0xfad982,0.25);c.line(g.x,g.y-7,g.x,g.y-29,2,0x283d41)
        bPoly(c,[bp(g.x,g.y-30),bp(g.x+17,g.y-25),bp(g.x,g.y-19)],0xffce55)
        toy(c,aiX,aiY,aiAngle,0x7acef3);toy(c,px,py,heading,0xff6654)
        bHeader(c,"MICRO MACHINES   /   TABLE \(level)","LAP \(min(2,gates/path.count+1))/2      GATE \(gates%path.count)/\(path.count)       RIVAL \(rivalGates)/\(2*path.count)",0xffcd70)
    }
}
