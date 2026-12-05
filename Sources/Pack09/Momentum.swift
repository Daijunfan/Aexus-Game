import Foundation
import OldGamesArcadeCore

final class Siege: StudioGame {
    private let pivot=V(185,356)
    private var arm=2.36,phase=0,shots=4,stone=Orb(V()),walls:[(V,Double,Double)]=[],guards:[V]=[],timer=0
    private var tip:V{pivot+V(cos(arm),sin(arm))*106}
    override init(_ l:Int){super.init(l);let start=541+Double(level)*11
        for j in 0..<(2+min(2,level/2)){let x=start+Double(j)*82
            for k in 0..<3 {walls.append((V(x,428-Double(k)*35),56,34))}
            guards.append(V(x,332))
        }
        stone=Orb(tip)
    }
    override var stateKey:String{"\(phase):\(Int(arm*50)):\(stone.p.key):\(guards.count):\(walls.count)"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        switch phase {
        case 0:if i.fire {phase=1;timer=0}
        case 1:
            arm+=0.035;timer+=1
            if i.fire || arm>5.93 {
                cue(121,0.17,3);stone=Orb(tip,V(-sin(arm),cos(arm))*(8.6+min(5.8,Double(timer)*0.055)));phase=2;shots-=1
            }
        default:
            stone.fall(0.108)
            if let id=walls.firstIndex(where:{abs($0.0.x-stone.p.x)<$0.1/2+10 && abs($0.0.y-stone.p.y)<$0.2/2+10}){
                walls.remove(at:id);stone.v=stone.v*0.79;score+=25
            }
            let before=guards.count;guards.removeAll{($0-stone.p).length<24};score+=(before-guards.count)*130
            if stone.p.y>462 || stone.p.x>992 || stone.p.x < -30{arm=2.36;stone=Orb(tip);phase=0}
        }
        for j in walls.indices.sorted(by:{walls[$0].0.y>walls[$1].0.y}){
            let p=walls[j].0,limit=walls.filter{$0.0.y>p.y && abs($0.0.x-p.x)<20}.map{$0.0.y-35}.min() ?? 428
            walls[j].0.y=min(limit,p.y+2.5)
        }
        for j in guards.indices{let p=guards[j],support=walls.filter{$0.0.y>p.y && abs($0.0.x-p.x)<29}.map{$0.0.y-29}.min() ?? 434
            if support-p.y>38 {guards[j].y=999;score+=130}else{guards[j].y=min(support,p.y+2)}
        }
        guards.removeAll{$0.y>540}
        if guards.isEmpty{outcome = .won}else if shots==0 && phase==0{outcome = .lost}
    }
    override func draw(_ c:Canvas){
        hills(c,0xb6bac5,0x9a9bad,0x808698);c.rect(0,445,960,95,0x6a7461);c.rect(0,447,960,3,0x938f76)
        for w in walls{c.rect(w.0.x-w.1/2,w.0.y-w.2/2,w.1,w.2,0x656575);c.rect(w.0.x-w.1/2+3,w.0.y-w.2/2+2,w.1-6,w.2-5,0xa3a3ad)}
        for p in guards{c.rect(p.x-7,p.y-2,14,17,0x9a4352);c.disc(p+V(0,-8),8,0xb1bdc4);c.stroke(p+V(9,-13),p+V(9,14),2,0x554837)}
        c.wood(V(135,443),pivot,12);c.wood(V(217,443),pivot,12);c.wood(V(126,437),V(226,437),11)
        let other=pivot-(tip-pivot)*0.4;c.wood(other,tip,10);c.rect(other.x-13,other.y-5,25,24,0x6f6a69);c.disc(phase==2 ? stone.p:tip,11,0x434853)
        plate(c,"Siege / Counterweight",phase==1 ? "再次按键释放":"投石  "+String(shots)+"   守军  "+String(guards.count),0xd6ac9c)
    }
}
final class Sprinter: StudioGame {
    private var hip=Orb(V(180,356)),thigh=[0.39,-0.42],shin=[0.68,0.2],lean=0.0,rotation=0.0
    private var feet=[V(),V()],planted=[false,false],ticks=0
    private var finish: Double{470+Double(level)*170}
    private func knee(_ j:Int)->V{hip.p+V(sin(thigh[j]),cos(thigh[j]))*48}
    private func foot(_ j:Int)->V{knee(j)+V(sin(thigh[j]-shin[j]),cos(thigh[j]-shin[j]))*48}
    override init(_ l:Int){super.init(l);feet=[foot(0),foot(1)]}
    override var stateKey:String{"\(hip.p.key):\(Int(thigh[0]*80)):\(Int(shin[1]*80)):\(Int(lean*100))"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return};ticks+=1
        for j in 0..<2 {
            let push=i.held.contains(j==0 ? .left:.right),bend=i.held.contains(j==0 ? .up:.down)
            thigh[j]+=((push ? 0.96:-0.54)-thigh[j])*0.057
            shin[j]+=((bend ? 1.85:0.15)-shin[j])*0.066
        }
        hip.fall(0.082);var support=0,force=0.0
        for j in 0..<2 {let f=foot(j)
            if f.y>=448 {
                if !planted[j]{cue(j==0 ? 104:122,0.04,3,0.07)}
                if planted[j]{hip.p.x+=clamp(feet[j].x-f.x,-3.5,3.5)*0.58}
                hip.p.y-=max(0,f.y-448)*0.91;hip.v.y=min(0.2,hip.v.y)*0.35
                planted[j]=true;support+=1;force+=(hip.p.x-f.x)/130
            }else{planted[j]=false}
            feet[j]=foot(j)
        }
        hip.v.x*=0.97
        rotation=(rotation+force*0.0006-lean*(support>0 ? 0.0019:0.0005)+((i.held.contains(.up) ? 1.0:0.0)-(i.held.contains(.down) ? 1.0:0.0))*0.00036)*0.966
        lean+=rotation;hip.p.x=max(86,hip.p.x);score=max(score,Int((hip.p.x-180)/6))
        if hip.p.x>=finish{outcome = .won}else if abs(lean)>1.18 || ticks>120*180 {outcome = .lost}
    }
    override func draw(_ c:Canvas){
        c.rect(0,0,960,540,0xd4e0d8);c.rect(0,225,960,137,0x718b90)
        let cam=max(0,hip.p.x-280)
        for j in 0..<25 {let x=Double(j)*45-cam.truncatingRemainder(dividingBy:45);c.rect(x,237,34,38,0x91a6a2);c.rect(x,286,34,38,0xa8b5a8)}
        c.rect(0,355,960,185,0xba6951);for y in [401.0,450,510]{c.rect(0,y,960,3,0xf4dec3)}
        let x=finish-cam;for j in 0..<5{c.rect(x+Double(j%2)*9,391+Double(j)*22,10,21,0xf9e4bf)}
        let off=V(cam,0),h=hip.p-off,ch=h+V(sin(lean),-cos(lean))*43
        for j in 0..<2{let k=knee(j)-off,f=foot(j)-off;let ink:UInt32=j==0 ? 0x87564c:0xd09271;c.stroke(h,k,12,ink);c.stroke(k,f,8,ink);c.stroke(f,f+V(11,-1),6,0x3e484b)}
        c.stroke(h,ch,21,0x256977);c.disc(ch+V(2,-15),12,0xc78a69)
        c.stroke(ch,ch+V(-18,13),7,0xc98a69);c.stroke(ch+V(-18,13),ch+V(-12,27),6,0xc98a69)
        plate(c,"Field club / four joints","赛道  "+String(score)+" m",0xf0b390)
    }
}
final class TrialBike: StudioGame {
    private var center=Orb(V(125,350)),tilt = -0.08,spin=0.0,travel=0.0
    private func floorY(_ x:Double)->Double{ 386-38*sin(x/99)-Double(11+level*5)*sin(x/43)-max(0,sin(x/190))*24 }
    private var axle:V{V(cos(tilt),sin(tilt))*30}
    override var stateKey:String{"\(center.p.key):\(Int(tilt*100))"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return};let drive=i.held.contains(.action) || i.held.contains(.up)
        center.fall(0.12);spin+=i.dx*0.0018
        let endpoints=[center.p-axle,center.p+axle]
        for (j,w) in endpoints.enumerated(){let f=floorY(w.x)-15
            if w.y>=f {if center.v.y>2.6{cue(119+Double(j)*39,0.06,3,0.09)};let crush=min(15,w.y-f);center.p.y-=crush*0.69
                center.v.y=min(center.v.y,0.2);spin+=(j==0 ? 1.0:-1.0)*crush*0.0034
                center.v.x+=(drive ? 0.058:-0.006)-(floorY(w.x-1)-floorY(w.x+1))*0.010
            }
        }
        if i.held.contains(.down){center.v.x*=0.95}
        center.v.x=clamp(center.v.x*0.993,-1.0,4.0);center.p.x=max(55,center.p.x);spin*=0.94;tilt+=spin;travel+=center.v.x/15
        score=max(score,Int((center.p.x-100)/10))
        if abs(tilt)>1.72{outcome = .lost}else if center.p.x>1040+Double(level)*280{outcome = .won}
    }
    override func draw(_ c:Canvas){
        hills(c,0xbdd3d3,0x9eb8be,0x8a9c9b);let cam=max(0,center.p.x-300)
        var line:[V]=[];for x in stride(from:-10,through:980,by:9){line.append(V(Double(x),floorY(Double(x)+cam)))}
        c.poly(line+[V(980,540),V(-10,540)],0x736d5e);for j in 1..<line.count {c.stroke(line[j-1],line[j],4,0xa8b282)}
        let off=V(cam,0),p=center.p-off,a=p-axle,b=p+axle,up=V(sin(tilt),-cos(tilt)),seat=p+up*19
        for w in [a,b]{c.disc(w,15,0x39454a);c.ring(w,11,2,0xb6c5bf);for j in 0..<4{let ang=travel+Double(j)*1.57;c.stroke(w,w+V(cos(ang),sin(ang))*11,1,0x91a6a7)}}
        c.stroke(a,seat,5,0xc36c40);c.stroke(seat,b,5,0xc36c40);c.stroke(b,b+up*28,3,0x425358);c.stroke(seat,seat+up*17,10,0x306c72);c.disc(seat+up*31,9,0xd6aa77)
        plate(c,"Trials / Ridge","山径  "+String(score)+" m",0xb7d7b1)
    }
}
