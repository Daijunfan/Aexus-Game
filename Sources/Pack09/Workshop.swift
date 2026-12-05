import Foundation
import OldGamesArcadeCore

final class Machine: StudioGame {
    // Slots are rearranged per blueprint. The belt conveys, the pulley lifts and the fan sends the ball to the basket.
    private var slots=[0,0,0],selection=1,ball=Orb(V()),running=false,phase=0,clock=0,attempts=3
    private var stations:[V]{[V(260,365),V(488+Double(level%3)*18,365),V(620,206-Double(level%3)*12)]}
    private var bin:V{V(813+Double(level%4)*12,321)}
    override init(_ l:Int){super.init(l);ball=Orb(stations[0]+V(-43,-18))}
    override var stateKey:String{"\(slots):\(running):\(ball.p.key):\(phase)"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        if !running {
            if i.pressed.contains(.alt){selection=selection%3+1}
            if i.drag && i.pressed.contains(.click) {
                if i.y>459 {selection=max(1,min(3,Int((i.x-240)/146)+1))}
                else if let j=stations.firstIndex(where:{($0-i.mouse).length<80}){cue(324+Double(selection)*93,0.075,2);slots[j]=selection;selection=selection%3+1}
                else if i.x>755 && i.y<117 {running=true}
            }
            if i.pressed.contains(.action) {running=true}
            if i.pressed.contains(.left) || i.pressed.contains(.right){let j=slots.firstIndex(of:0) ?? 0;cue(324+Double(selection)*93,0.075,2);slots[j]=selection;selection=selection%3+1}
            guard running else{return}
        }
        clock+=1
        let s=stations
        if phase==0 && slots[0]==1 {
            ball.p.x+=1.9;if ball.p.x>=s[1].x{phase=1}
        }else if phase==1 && slots[1]==2 {
            ball.p.y-=2.1;if ball.p.y<=s[2].y-17{phase=2;ball.v=V(2.0,0)}
        }else if phase==2 && slots[2]==3 {
            ball.p.x+=2.5
            if ball.p.x>=s[2].x {
                phase=3
                let flight=(2.44+sqrt(2.44*2.44+0.24*(bin.y-ball.p.y)))/0.12
                ball.v=V((bin.x-ball.p.x)/flight,-2.5)
            }
        }else{
            ball.fall(0.12)
            if phase==3 && abs(ball.p.x-bin.x)<43 && abs(ball.p.y-bin.y)<11{outcome = .won;score=300+attempts*40;return}
            if ball.p.y>479 || ball.p.x>975 {attempts-=1;phase=0;running=false;ball=Orb(stations[0]+V(-43,-18));if attempts==0{outcome = .lost}}
        }
    }
    private func icon(_ c:Canvas,_ p:V,_ n:Int){
        switch n {
        case 1:c.stroke(p+V(-39,0),p+V(39,0),17,0x365263);for j in -3...3{c.disc(p+V(Double(j)*11,0),3,0xe2bb80)}
        case 2:c.stroke(p+V(-9,-21),p+V(-9,17),3,0x786343);c.stroke(p+V(10,-21),p+V(10,12),3,0x786343);c.disc(p+V(0,-20),11,0x738d93);c.rect(p.x+1,p.y+8,18,16,0xc38351)
        case 3:c.disc(p,18,0x536f77);for j in 0..<3{let a=Double(j)*2.09+Double(clock)*0.09;c.stroke(p,p+V(cos(a),sin(a))*14,7,0xafd0ca)}
        default:c.ring(p,20,2,0x8c9994);c.stroke(p+V(-6,0),p+V(6,0),2,0x8c9994);c.stroke(p+V(0,-6),p+V(0,6),2,0x8c9994)
        }
    }
    override func draw(_ c:Canvas){
        c.rect(0,0,960,540,0xd8d7bd);for j in 0..<24{c.rect(Double(j)*42,0,1,540,0xc3c6af)};for j in 0..<14{c.rect(0,Double(j)*42,960,1,0xc3c6af)}
        let s=stations;c.stroke(s[0]+V(-66,17),s[1]+V(23,17),6,0x869081);c.stroke(s[1]+V(0,-130),s[2]+V(29,2),5,0x8b9687)
        for j in 0..<3{let p=s[j];c.rect(p.x-49,p.y-27,98,54,0xbac4b4);icon(c,p,slots[j])}
        c.stroke(bin+V(-37,-12),bin+V(-30,20),7,0x9c7650);c.stroke(bin+V(-30,20),bin+V(30,20),7,0x9c7650);c.stroke(bin+V(30,20),bin+V(37,-12),7,0x9c7650);c.disc(ball.p,11,0xad633f)
        for j in 1...3{let x=250+Double(j-1)*146;c.rect(x,463,131,50,selection==j ? 0xe9c88d:0xc1c8b9);icon(c,V(x+62,488),j)}
        c.rect(766,30,145,47,0x3e695e);c.text("▶  RUN",797,42,19,0xffedc5)
        plate(c,"Machine shop / bench","传送 · 起重 · 送风",0xe6c691)
    }
}
final class Crayons: StudioGame {
    private struct Bar {var a,b:V;var dy=0.0;var set=false}
    private var bars:[Bar]=[],start:V?,aim=V(),ball=Orb(V(165,251)),running=false,ink=4,time=0
    private var goal:V{V(804,359-Double(level%3)*16)}
    private var ledges:[(V,V)] {
        let launch=(V(74,282),V(254,307))
        let landing=(V(620,410-Double(level%3)*16),V(886,377-Double(level%3)*16))
        switch (level-1)%3 {
        case 1:return [launch,(V(409,329),V(476,347)),landing]
        case 2:return [launch,(V(337,306),V(392,314)),(V(523,352),V(561,354)),landing]
        default:return [launch,landing]
        }
    }
    private var maxStroke:Double { [900.0,272.0,196.0][(level-1)%3] }
    override var stateKey:String{"\(bars.count):\(start?.key ?? ""):\(ball.p.key):\(running)"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        if i.drag && ink>0{if start==nil{start=i.mouse};if let a=start{let d=i.mouse-a;aim=a+d.unit*min(maxStroke,d.length)}}
        else if let a=start{if (aim-a).length>12 {cue(412,0.043,3,0.08);bars.append(Bar(a:a,b:aim));ink-=1};start=nil}
        if i.pressed.contains(.action) || i.pressed.contains(.alt){running=true}
        guard running else{return};time+=1
        for j in bars.indices where !bars[j].set{
            bars[j].dy+=0.048;let d=V(0,bars[j].dy)
            let stops=ledges+bars.enumerated().filter{$0.offset != j && $0.element.set}.map{($0.element.a,$0.element.b)}
            let a=bars[j].a,b=bars[j].b
            if stops.contains(where:{u,v in (0...12).contains{ n in let p=a+(b-a)*(Double(n)/12)+d;return (p-nearest(p,u,v)).length<8}}){bars[j].set=true}
            else {bars[j].a=a+d;bars[j].b=b+d}
        }
        ball.fall(0.091)
        for (a,b) in ledges+bars.map({($0.a,$0.b)}){_ = ball.hit(a,b,14,0.08)}
        if (ball.p-goal).length<32{outcome = .won;score=300+ink*70}
        else if ball.p.y>565 || ball.p.x < -20 || time>120*85 {outcome = .lost}
    }
    override func draw(_ c:Canvas){
        c.rect(0,0,960,540,0xeee3c7);for j in 0..<15{c.rect(0,Double(j)*39,960,1,0xded4b9)};c.rect(60,0,2,540,0xd8a99e)
        for (a,b) in ledges{c.stroke(a,b,6,0x708d6e);for j in 0..<14{let p=a+(b-a)*(Double(j)/14);c.stroke(p,p+V(-7,10),2,0x8ba386)}}
        for b in bars{c.stroke(b.a,b.b,7,0x536f95);c.stroke(b.a+V(0,3),b.b+V(2,2),1,0x9aa7ac)}
        if let s=start{c.stroke(s,aim,3,0x708ca8)}
        c.disc(ball.p,13,0xc87967);c.ring(ball.p,14,2,0x96564c)
        let star=(0..<10).map{j in let a=Double(j)*Double.pi/5-Double.pi/2;return goal+V(cos(a),sin(a))*(j%2==0 ? 20:9)};c.poly(star,0xce9f4d)
        plate(c,"Drawing book / gravity","蜡笔  "+String(ink)+"      空格开始",0xe3be87)
    }
}
final class Sleeper: StudioGame {
    private var center=V(),angle=0.0,spin=0.0,masses:[Double]=[],box=Orb(V()),tumbling=false,tries=3,running=false,ticks=0,aim=0.0
    private var arm:V{V(cos(angle),sin(angle))}
    private var layout:Int {(level-1)%3}
    private var crateDistance:Double {[-100.0,-57.0,64.0][layout]}
    private var fixedWeight:Double {[0.0,35.0,-112.0][layout]}
    private var landingSide:Int {layout==0 ? 0:(layout==1 ? -1:1)}
    override init(_ l:Int){super.init(l);center=V(472,292-Double(level%4)*9);box=Orb(center+V(crateDistance,-22))}
    override var stateKey:String{"\(masses):\(Int(angle*100)):\(box.p.key)"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        if i.mouse.x != 480 || i.mouse.y != 270{aim=clamp((i.mouse-center).dot(arm),-149,149)}else{aim=clamp(aim+i.dx*2,-149,149)}
        if i.fire && tries>0{masses.append(aim);tries-=1;running=true}
        guard running else{return};ticks+=1
        let torque=masses.reduce(0,+)+fixedWeight+(tumbling ? 0:crateDistance*0.62)
        spin=(spin+torque*0.000005-angle*0.00044)*0.983
        angle=clamp(angle+spin,-0.97,0.97)
        if !tumbling{let previous=box.p;box.p=center+arm*crateDistance+V(sin(angle),-cos(angle))*22;box.v=box.p-previous
            if abs(angle)>0.54{cue(172,0.13,1);tumbling=true;box.v.x+=angle>0 ? 2.1:-2.1;box.v.y-=1.4}
        }else{box.fall(0.094);if box.p.y>=443 {
            cue(86,0.18,3);let targetHit=landingSide==0 || Double(landingSide)*(box.p.x-center.x)>40
            outcome=targetHit ? .won:.lost;score=targetHit ? 180+tries*65:0
        }}
        if !tumbling && tries==0 && ticks>560 {outcome = .lost}
    }
    override func draw(_ c:Canvas){
        hills(c,0xdad1b6,0xc5bb9f,0xb0ad90);c.rect(0,461,960,79,0x918265)
        if landingSide != 0 {let x=landingSide<0 ? 96.0:center.x+40;let w=landingSide<0 ? center.x-136:345;c.rect(x,453,w,9,0x9bb785);c.text(landingSide<0 ? "← LAND HERE":"LAND HERE →",x+w*0.32,470,15,0xffddae)}
        c.poly([center+V(-45,168),center+V(45,168),center+V(0,-5)],0x896c50)
        c.wood(center-arm*158,center+arm*158,15);c.disc(center,9,0x584f43)
        if fixedWeight != 0 {let p=center+arm*fixedWeight+V(-5,-8);c.rect(p.x-10,p.y-10,20,20,0x66675c);c.ring(p,5,2,0xbcb69a)}
        for m in masses{let p=center+arm*m+V(sin(angle),-cos(angle))*16;c.disc(p,16,0x957653);c.ring(p,12,2,0xbe9f6f)}
        c.rect(box.p.x-19,box.p.y-18,38,36,0xb98247);c.rect(box.p.x-16,box.p.y-15,32,30,0xe5b571)
        for dx in [-8.0,7.0]{c.stroke(box.p+V(dx-3,-2),box.p+V(dx+3,-2),2,0x674f40)}
        if !tumbling {c.text("z",box.p.x+17,box.p.y-37,14,0x726a60);c.text("Z",box.p.x+29,box.p.y-51,17,0x726a60)}
        c.ring(center+arm*aim+V(0,-18),14,2,0xf9d89a);plate(c,"Sleep lab / balance","砝码 "+String(tries)+(landingSide==0 ? "":(landingSide<0 ? "   /  落在左垫":"   /  落在右垫")),0xe2bd85)
    }
}
