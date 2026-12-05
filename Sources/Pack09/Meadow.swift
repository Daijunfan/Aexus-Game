import Foundation
import OldGamesArcadeCore

private struct Timber { var x,y,w,h: Double; var velocity=0.0; var dead=false }
final class Slingshot: StudioGame {
    private let sling=V(165,330)
    private var bird=Orb(V(165,330)), timbers:[Timber]=[], pigs:[Orb]=[], drag=false, flying=false, rounds=5
    private var trail:[V]=[]
    private var pull=V(-70,10)
    override init(_ l:Int) {
        super.init(l)
        for j in 0..<min(1+(level-1)/2,3) {
            let x=570+Double(j)*140+Double(level%3)*15
            timbers += [Timber(x:x,y:382,w:19,h:68),Timber(x:x+88,y:382,w:19,h:68),Timber(x:x-5,y:366,w:119,h:16)]
            pigs += [Orb(V(x+49,430)),Orb(V(x+49,348))]
        }
    }
    override var stateKey:String { "\(bird.p.key):\(rounds):\(pigs.count):\(timbers.filter{$0.dead}.count)" }
    private func shoot(_ pos:V){ cue(312,0.095,1);bird=Orb(pos,(sling-pos)*0.175); flying=true; rounds-=1;trail=[] }
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        if !flying {
            if !i.drag && !drag {
                pull.x=clamp(pull.x-i.dx*0.42,-93,-28)
                pull.y=clamp(pull.y-i.dy*0.36,-12,52)
                bird.p=sling+pull
            }
            if i.drag { drag=true; let d=i.mouse-sling;bird.p=sling+d.unit*min(98,d.length) }
            if drag && !i.drag { drag=false;shoot(bird.p) }
            else if i.pressed.contains(.action){shoot(sling+pull)}
        } else {
            bird.fall(0.115);trail.append(bird.p);if trail.count>30 { trail.removeFirst() }
            for j in timbers.indices where !timbers[j].dead {
                let b=timbers[j]
                if abs(bird.p.x-clamp(bird.p.x,b.x,b.x+b.w))<14 && abs(bird.p.y-clamp(bird.p.y,b.y,b.y+b.h))<14 {
                    cue(116,0.07,3);timbers[j].dead=true;bird.v=bird.v*0.66;score+=35
                }
            }
            let n=pigs.count
            pigs.removeAll{($0.p-bird.p).length<32};score+=(n-pigs.count)*200
            if bird.p.y>464 || bird.p.x>990 || bird.p.x < -40 { flying=false;bird=Orb(sling) }
        }
        for j in timbers.indices where !timbers[j].dead {
            let b=timbers[j]
            let supported = timbers.indices.contains{k in let s=timbers[k];return k != j && !s.dead && abs(b.y+b.h-s.y)<3 && b.x<s.x+s.w && b.x+b.w>s.x}
            if b.y+b.h<450 && !supported {timbers[j].velocity+=0.14;timbers[j].y=min(450-b.h,b.y+timbers[j].velocity)}
        }
        for j in pigs.indices {
            let old=pigs[j].p.y
            pigs[j].fall(0.11)
            let y=timbers.filter{!$0.dead && pigs[j].p.x >= $0.x && pigs[j].p.x <= $0.x+$0.w && $0.y>=old+14}.map{$0.y}.min() ?? 450
            if pigs[j].p.y>=y-16 { if pigs[j].v.y>3.3 {pigs[j].p.x = -200;score+=200}; pigs[j].p.y=y-16;pigs[j].v.y=0 }
        }
        pigs.removeAll{$0.p.x < 0}
        if pigs.isEmpty { outcome = .won } else if rounds==0 && !flying { outcome = .lost }
    }
    override func draw(_ c:Canvas) {
        hills(c,0x9edbd5,0x85bcbc,0x669594);c.cloud(V(465,108),20,0xe8f1dd);c.circle(846,88,39,0xfce4a0)
        c.rect(0,450,960,90,0x846241);c.rect(0,448,960,11,0x93ad5a)
        c.wood(V(161,449),sling+V(-12,1),16);c.wood(V(160,375),sling+V(17,-4),12)
        if !flying { c.stroke(sling+V(-12,1),bird.p,6,0x4e3840);c.stroke(bird.p,sling+V(17,-4),6,0x4e3840) }
        for b in timbers where !b.dead {c.rect(b.x,b.y,b.w,b.h,0xa46841);c.rect(b.x+3,b.y+3,max(1,b.w-6),max(1,b.h-7),0xe5b570);c.circle(b.x+6,b.y+6,2,0x6e4c38)}
        for p in pigs { c.disc(p.p+V(-9,-13),5,0x507a3b);c.disc(p.p+V(9,-13),5,0x507a3b);c.disc(p.p,16,0x89ae55);c.disc(p.p+V(-5,-4),2,0x1c392d);c.disc(p.p+V(5,-4),2,0x1c392d);c.disc(p.p+V(0,5),6,0xb4ce76) }
        if !flying { let velocity=(sling-bird.p)*0.175
            for j in 1...9 {let dt=Double(j)*4;let p=bird.p+velocity*dt+V(0,0.0575*dt*(dt+1));c.disc(p,2,0xf4efcc)}
        }
        for p in trail.enumerated() where p.offset%5==0 { c.disc(p.element,2,0xffffff) }
        c.disc(bird.p,14,0xbd4d40);c.poly([bird.p+V(9,-4),bird.p+V(25,1),bird.p+V(9,6)],0xe8ab4d);c.disc(bird.p+V(6,-6),3,0xfff4d3)
        plate(c,"Orchard / Sling","剩余弹丸  "+String(rounds),0xeabc82)
    }
}

final class Candy: StudioGame {
    private var candy=Orb(V(465,240)),anchors:[V]=[],lengths:[Double]=[],ropes:[Bool]=[], last:V?, bubble=true, lifted=false
    private var target=V(),bubbleAt=V()
    override init(_ l:Int){
        super.init(l)
        anchors=[V(340,110),V(610,110)]
        if level>=3 {anchors.append(V(460,67))}
        lengths=anchors.map{($0-candy.p).length};ropes=anchors.map{_ in true}
        target=V(590+Double(level%3)*16,415);bubbleAt=V(520,323)
    }
    override var stateKey:String { "\(ropes):\(candy.p.key):\(lifted)" }
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        if i.drag {
            for j in ropes.indices where ropes[j] {
                let test=(0...10).contains{ n in let p=(last ?? i.mouse)+(i.mouse-(last ?? i.mouse))*(Double(n)/10);return (p-nearest(p,anchors[j],candy.p)).length<14 }
                if test {cue(520+Double(j)*95,0.055,1);ropes[j]=false;score+=20}
            }
            if lifted && (i.mouse-candy.p).length<32 {lifted=false;bubble=false}
            last=i.mouse
        }else{last=nil}
        if i.pressed.contains(.action),let j=ropes.firstIndex(of:true){cue(520+Double(j)*95,0.055,1);ropes[j]=false;score+=20}
        if i.pressed.contains(.alt){lifted=false;bubble=false}
        let prev=candy.p;candy.fall(lifted ? -0.038 : 0.071)
        for _ in 0..<3 {for j in ropes.indices where ropes[j] {
            let d=candy.p-anchors[j];if d.length>lengths[j]{ candy.p=anchors[j]+d.unit*lengths[j] }
        }}
        candy.v=(candy.p-prev)*0.999
        if bubble && !lifted && (candy.p-bubbleAt).length<32{lifted=true}
        if (candy.p-target).length<43{score+=300;outcome = .won}
        else if candy.p.y>565 || candy.p.y < -40 || candy.p.x<0 || candy.p.x>960{outcome = .lost}
    }
    override func draw(_ c:Canvas){
        c.rect(0,0,960,540,0x344d51);for j in 0..<10{c.rect(Double(j)*100,0,94,540,j%2==0 ? 0x365457 : 0x38575a)}
        c.rect(0,475,960,65,0x9d7455);c.rect(0,471,960,8,0xdbc293)
        for j in anchors.indices { c.disc(anchors[j],11,0xe9cc88);c.disc(anchors[j],5,0x71543d);if ropes[j]{c.stroke(anchors[j],candy.p,4,0xffd788)} }
        c.disc(target+V(0,14),40,0x7ea857);c.disc(target+V(-16,-11),14,0xf3efd6);c.disc(target+V(12,-14),15,0xf3efd6);c.disc(target+V(-13,-10),6,0x283e35);c.disc(target+V(10,-14),6,0x283e35);c.stroke(target+V(-14,16),target+V(16,16),10,0x4a4035)
        if bubble { c.ring(lifted ? candy.p:bubbleAt,26,3,0x97e8dd) }
        c.disc(candy.p,16,0xf3d9b8);for j in 0..<4{let a=Double(j)*1.571;c.stroke(candy.p,candy.p+V(cos(a),sin(a))*12,5,0xdf6865)}
        plate(c,"Sweet workshop","割绳送糖",0xf5ca8c)
    }
}

final class Miner: StudioGame {
    private let winch=V(467,103)
    private var angle=0.0,tick=0,extensionLength=18.0,mode=0,grab: Int?,items:[(V,Double,Bool)]=[],endTick=0
    private var tip: V { winch+V(sin(angle),cos(angle))*extensionLength }
    private var goal:Int { 210+level*35 }
    override init(_ l:Int){super.init(l);endTick=120*(55-level);for j in 0..<14 {let x=100+Double((j*163+level*19)%756),y=192+Double((j*71)%277); items.append((V(x,y),Double(11+j%5*3),j%4 != 0))}}
    override var stateKey:String{"\(mode):\(Int(extensionLength)):\(items.count):\(score)"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return};tick+=1
        if mode==0 {angle=sin(Double(tick)*0.014)*1.19;if i.fire{cue(162,0.09,3);mode=1}}
        else if mode==1 { extensionLength+=3.1
            if let idx=items.firstIndex(where:{($0.0-tip).length<$0.1+7}){cue(items[idx].2 ? 680:137,0.10,items[idx].2 ? 0:3);grab=idx;mode=2}
            if tip.x<28 || tip.x>932 || tip.y>498 {mode=2}
        }else{extensionLength-=grab.map{max(0.65,2.8-items[$0].1*0.069)} ?? 3.4
            if extensionLength<=18 {if let g=grab {let it=items.remove(at:g);score+=it.2 ? Int(it.1*3):8};grab=nil;mode=0;extensionLength=18}
        }
        if score>=goal {outcome = .won}else if tick>endTick || items.isEmpty{outcome = .lost}
    }
    override func draw(_ c:Canvas){
        c.rect(0,0,960,540,0x88b7af);c.rect(0,127,960,413,0x58473e)
        for j in 0..<7 { let y=Double(j)*60+151;c.poly([V(0,y),V(257,y+10),V(584,y-11),V(960,y+4),V(960,y+11),V(584,y-4),V(257,y+17),V(0,y+6)],0x6f5744) }
        for j in items.indices { let it=items[j],p=grab==j ? tip:it.0;if it.2{c.jewel(p,it.1,0xf4b84b)}else{c.poly([p+V(-17,6),p+V(-9,-12),p+V(10,-13),p+V(18,6),p+V(3,15)],0x99908b)} }
        c.wood(V(434,125),V(450,72),10);c.wood(V(488,125),V(472,72),10);c.disc(winch,18,0x503f38);c.ring(winch,14,3,0xc59962);c.stroke(winch,tip,2,0xf2cd92)
        for s in [-1.0,1.0]{c.stroke(tip,tip+V(s*9,6),4,0xb8c6b8);c.stroke(tip+V(s*9,6),tip+V(s*7,13),3,0xb8c6b8)}
        plate(c,"Copper gulch / "+String(max(0,endTick-tick)/120)+"s","矿值  "+String(score)+" / "+String(goal),0xffcf74)
    }
}
