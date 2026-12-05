import Foundation
import OldGamesArcadeCore

final class Marble: StudioGame {
    private var ball=Orb(V(130,411)),tilt=V(),coins:[V]=[],holes:[V]=[],walls:[(V,V)]=[],time=0
    private let exit=V(848,148)
    override init(_ l:Int){
        super.init(l);let off=Double((level-1)%4)*18
        walls=[(V(301,145),V(301,340+off)),(V(497,259-off),V(497,451)),(V(701,107),V(701,305+off))]
        holes=[V(381,192),V(620,388-off),V(788,343)]
        if level>1{holes.append(V(178,185+off))}
        coins=[V(185,219),V(375,385),V(550,179+off),V(784,414-off)]
    }
    override var stateKey:String{"\(ball.p.key):\(coins.count):\(tilt.key)"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        let target=i.drag ? (i.mouse-V(480,279))*0.004:V(i.dx,i.dy)
        tilt=tilt*0.91+target*0.09;ball.v=(ball.v+tilt*0.072)*0.986;ball.p=ball.p+ball.v
        for (a,b) in walls{_=ball.hit(a,b,17,0.37)}
        if ball.p.x<91 || ball.p.x>870 {ball.v.x *= -0.58;ball.p.x=clamp(ball.p.x,91,870)}
        if ball.p.y<120 || ball.p.y>456 {ball.v.y *= -0.58;ball.p.y=clamp(ball.p.y,120,456)}
        let n=coins.count;coins.removeAll{($0-ball.p).length<23};if n>coins.count {cue(620+Double(4-coins.count)*85,0.12,0)};score+=(n-coins.count)*50;time+=1
        if coins.isEmpty && (ball.p-exit).length<25{outcome = .won}
        else if holes.contains(where:{($0-ball.p).length<16}) || time>120*100{outcome = .lost}
    }
    override func draw(_ c:Canvas){
        c.rect(0,0,960,540,0x293d46);c.rect(70,95,820,384,0x865f45);c.rect(79,104,802,367,0xc49d6c)
        for j in 0..<9{c.rect(80,105+Double(j)*42,801,2,0xad875f)}
        for (a,b) in walls{c.wood(a,b,10)}
        for p in holes{c.disc(p+V(0,2),22,0xdeba84);c.disc(p,21,0x615243);c.disc(p+V(0,1),16,0x323c38)}
        c.ring(exit,24,5,coins.isEmpty ? 0x6eb39a:0x897a64);c.text("OUT",exit.x-12,exit.y-6,10,0x463f35)
        for p in coins{c.disc(p,10,0x987949);c.disc(p+V(-1,-2),8,0xf4d077);c.ring(p+V(-1,-2),5,1,0xbe934e)}
        c.disc(ball.p+V(3,5),14,0x8e795f);c.disc(ball.p,13,0x728c91);c.disc(ball.p+V(-3,-4),8,0xb1c7c3);c.disc(ball.p+V(-5,-6),3,0xf2f0d7)
        plate(c,"Marble works / tilt","剩余金币  "+String(coins.count),0xe1c18e)
    }
}
final class Pegboard: StudioGame {
    private let gun=V(480,108)
    private var aim=0.0,pegs:[(V,Bool)]=[],ball=Orb(V(480,108)),active=false,shots=10,ticks=0,combo=0
    private var binX:Double{480+sin(Double(ticks)*0.011)*306}
    override init(_ l:Int){super.init(l)
        for y in 0..<6{for x in 0..<10 {let p=V(173+Double(x)*64+Double(y%2)*31,189+Double(y)*41+sin(Double(x+level))*8)
            pegs.append((p,(x*3+y+level)%8==0))}}
    }
    override var stateKey:String{"\(pegs.count):\(ball.p.key):\(shots):\(Int(aim*100))"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return};ticks+=1
        if !active{
            if i.dx != 0{aim=clamp(aim+i.dx*0.015,-1.12,1.12)}
            else if i.mouse.x != 480 || i.mouse.y != 270{aim=clamp(atan2(i.x-gun.x,max(1,i.y-gun.y)),-1.12,1.12)}
            if i.fire{ball=Orb(gun,V(sin(aim),cos(aim))*4.2);shots-=1;active=true;combo=0}
            return
        }
        ball.fall(0.055)
        if ball.p.x<110 || ball.p.x>850 {ball.v.x *= -0.91;ball.p.x=clamp(ball.p.x,110,850)}
        if let j=pegs.firstIndex(where:{($0.0-ball.p).length<18}){
            let peg=pegs.remove(at:j),n=(ball.p-peg.0).unit
            ball.p=peg.0+n*18.5;let v=ball.v.dot(n);if v<0{ball.v=ball.v-n*(1.76*v)}
            combo+=1;cue((peg.1 ? 595.0:312.0)+Double(combo%9)*37,0.11,peg.1 ? 0:1);score+=combo*(peg.1 ? 100:15)
        }
        if !pegs.contains(where:{$0.1}) {outcome = .won}
        else if ball.p.y>471 {if abs(ball.p.x-binX)<46{shots+=1;score+=50};active=false;ball=Orb(gun);if shots<=0{outcome = .lost}}
    }
    override func draw(_ c:Canvas){
        c.rect(0,0,960,540,0x293050);c.rect(91,85,779,405,0x585776);c.rect(101,94,759,384,0x393e61)
        for j in 0..<80{let x=110+Double((j*197)%738),y=99+Double((j*143)%365);c.circle(x,y,Double(j%2+1),0x676589)}
        for (p,orange) in pegs{c.disc(p+V(0,2),10,0x292d49);c.disc(p,9,orange ? 0xe7a158:0x74aaba);c.disc(p+V(-2,-3),3,orange ? 0xffdda1:0xa6d2d7)}
        let g=gun+V(sin(aim),cos(aim))*30;c.stroke(gun,g,13,0xbdb2a5);c.disc(gun,17,0x8f8797)
        c.stroke(V(binX-44,459),V(binX-39,477),7,0xe1bd7c);c.stroke(V(binX-39,477),V(binX+39,477),7,0xe1bd7c);c.stroke(V(binX+39,477),V(binX+44,459),7,0xe1bd7c)
        c.disc(active ? ball.p:g,7,0xffefce);plate(c,"Pin hall / cascade","弹珠 "+String(shots)+"    橙钉 "+String(pegs.filter{$0.1}.count),0xf3c489)
    }
}
final class Sled: StudioGame {
    private var rails:[(V,V)]=[(V(70,168),V(228,203))],last:V?,sled=Orb(V(116,139)),rolling=false,ticks=0,ink=0.0,tilt=0.0
    private var finish:V{V(818,386+Double(level%4)*14)}
    private var gates:[V] {
        switch (level-1)%3 {
        case 1: return [V(491,291)]
        case 2: return [V(372,284),V(624,323)]
        default: return []
        }
    }
    private var passed=0
    override var stateKey:String{"\(rails.count):\(sled.p.key):\(rolling)"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        if !rolling {
            if i.drag {if let prev=last{
                let d=i.mouse-prev;if d.length>=4 && ink+d.length<1250 {rails.append((prev,i.mouse));ink+=d.length;last=i.mouse}
            }else{last=i.mouse}}else{last=nil}
            if i.pressed.contains(.action) || i.pressed.contains(.alt){cue(226,0.065,3);rolling=true;sled.v=V(1.4,0)}
            return
        }
        ticks+=1;sled.fall(0.095)
        for (a,b) in rails{
            let q=nearest(sled.p,a,b)
            if q.y>=sled.p.y-2 && sled.hit(a,b,10,0.03){let d=b-a;tilt=atan2(d.y,d.x);if tilt>Double.pi/2{tilt-=Double.pi};if tilt < -Double.pi/2{tilt+=Double.pi};sled.v=sled.v*0.999}
        }
        if passed<gates.count && (sled.p-gates[passed]).length<34 { cue(620+Double(passed)*154,0.12,0);passed+=1;score+=80 }
        if (sled.p-finish).length<39{outcome=passed==gates.count ? .won:.lost;if outcome == .won {score+=Int(max(0,1250-ink))+100}}
        else if sled.p.y>559 || sled.p.x>985 || ticks>120*60{outcome = .lost}
    }
    override func draw(_ c:Canvas){
        hills(c,0xe1e9e4,0xcbd9d5,0xb4c8c4)
        for j in 0..<9{let x=Double(j)*123+16;c.poly([V(x,394),V(x+16,346+Double(j%3)*9),V(x+32,394)],0x9fb8ad)}
        c.rect(0,468,960,72,0xd4e0d9);let f=finish;c.stroke(f+V(0,-35),f+V(0,25),3,0x526b68);c.poly([f+V(0,-35),f+V(29,-26),f+V(0,-14)],0xce7663)
        for (idx,g) in gates.enumerated(){c.ring(g,30,3,idx<passed ? 0x77a88e:0xc28f67);c.text(String(idx+1),g.x-4,g.y-9,14,0x67796f)}
        for (a,b) in rails{c.stroke(a,b,4,0x4b6468)}
        let p=sled.p,dir=V(cos(tilt),sin(tilt)),up=V(sin(tilt),-cos(tilt))
        c.stroke(p-dir*14,p+dir*16,4,0xa25b4c);c.stroke(p+dir*16,p+dir*20+up*4,3,0xa25b4c);c.disc(p+up*14,7,0x3b595c);c.stroke(p+up*20,p-dir*10+up*26,4,0xce7965);c.disc(p+up*25,5,0xd1a180)
        plate(c,"Alpine sketch / sled",rolling ? "滑行中":(gates.isEmpty ? "画轨道后按空格出发":"穿过编号旗门后抵达终点"),0xc5ddd4)
    }
}
