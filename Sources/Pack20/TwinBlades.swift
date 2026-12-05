import Foundation
import OldGamesArcadeCore

final class TwinBlades: Session20 {
    struct Hero {var x:Double, y:Double,hp:Int=12,side:Double=1,guarding=false,attack=0,cool=0,invincible=0,grapple:Int? = nil,combo=0}
    struct Foe {var id:Int,x:Double,y:Double,hp:Int,cool:Int,delay=0,move=0,kx=0.0,hit=0,side = -1.0}
    var heroes=[Hero(x:219,y:333)], foes=[Foe](), wave=0, serial=0
    override init(_ level:Int){super.init(level);spawn()}
    override var stateKey:String {
        super.stateKey+"|"+heroes.map{"\(Int($0.x)),\(Int($0.y)),\($0.hp),\($0.attack),\($0.grapple ?? -1)"}.joined(separator:"/")+"|"+foes.map{"\($0.id),\($0.hp)"}.joined(separator:"/")
    }
    func spawn() {
        wave+=1
        let count=wave==3 ? 1 : level+wave
        for k in 0..<count {serial+=1;foes.append(Foe(id:serial,x:Double(666+k*45),y:Double(313+k%3*31),hp:wave==3 ? 12+level*3 : 3+level,cool:55+k*11))}
    }
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}; tick+=1
        accentTrack([0,7,0,3,5,0,8,7],wave==3 ? 25:37,98,1,0.055)
        if heroes.count==1 && !i.held.union(i.pressed).isDisjoint(with:[.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]) { heroes.append(Hero(x:163,y:365)); flash("CO-OP") }
        for n in heroes.indices {
            guard heroes[n].hp>0 else{continue}
            var h=heroes[n]
            let keys:[Button]=n==0 ? [.left,.right,.up,.down,.action,.alt] : [.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]
            let dx=(i.held.contains(keys[1]) ? 1.0:0)-(i.held.contains(keys[0]) ? 1.0:0)
            let dy=(i.held.contains(keys[3]) ? 1.0:0)-(i.held.contains(keys[2]) ? 1.0:0)
            let defense=i.held.contains(keys[5]); let action=i.pressed.contains(keys[4]) || (n==0 && ready(i))
            h.guarding=defense && h.grapple==nil;h.cool=max(0,h.cool-1);h.attack=max(0,h.attack-1);h.invincible=max(0,h.invincible-1)
            if dx != 0 {h.side=dx}
            let speed:Double=h.guarding ? 0.62 : (h.grapple == nil ? 2.25:1.15)
            h.x=min(880,max(76,h.x+dx*speed));h.y=min(397,max(279,h.y+dy*speed*0.73))
            if let id=h.grapple,let enemy=foes.firstIndex(where:{$0.id==id}) {
                foes[enemy].x=h.x+h.side*28;foes[enemy].y=h.y
                if action || !defense {
                    foes[enemy].kx=h.side*7;foes[enemy].hp-=3;foes[enemy].hit=24;foes[enemy].delay=0
                    for j in foes.indices where j != enemy && abs(foes[j].y-h.y)<38 && (foes[j].x-h.x)*h.side>0 && abs(foes[j].x-h.x)<149 {foes[j].hp-=2;foes[j].kx=h.side*3}
                    h.grapple=nil;h.cool=24;point("THROW",65);tone(145,0.11,2)
                }
            } else {
                h.grapple=nil
                if i.pressed.contains(keys[5]),wave<3,let j=foes.firstIndex(where:{abs($0.x-h.x)<51 && abs($0.y-h.y)<32 && $0.hp>0}) {
                    h.grapple=foes[j].id;foes[j].delay=0;flash("GRAB")
                } else if action && h.cool==0 {
                    h.combo=h.combo%3+1;h.attack=16;h.cool=h.combo==3 ? 33 : 20;h.guarding=false;let range=h.combo==3 ? 91.0 : 77.0
                    for j in foes.indices where abs(foes[j].y-h.y)<34 && (foes[j].x-h.x)*h.side > -14 && (foes[j].x-h.x)*h.side<range {
                        foes[j].hp-=h.combo==3 ? 3 : 2;foes[j].hit=14;foes[j].kx=h.side*(h.combo==3 ? 3.1:1.4)
                        if wave != 3 {foes[j].delay=0};point("STRIKE",25)
                    }
                    tone(250+Double(h.combo)*70,0.045,2)
                }
            }
            heroes[n]=h
        }
        for k in foes.indices {
            var f=foes[k];guard f.hp>0 && !heroes.contains(where:{$0.grapple==f.id}) else{continue}
            guard let target=heroes.indices.filter({heroes[$0].hp>0}).min(by:{abs(heroes[$0].x-f.x)+abs(heroes[$0].y-f.y)<abs(heroes[$1].x-f.x)+abs(heroes[$1].y-f.y)}) else{break}
            let dx=heroes[target].x-f.x,dy=heroes[target].y-f.y
            f.hit=max(0,f.hit-1);f.x=min(898,max(64,f.x+f.kx));f.kx*=0.88;f.cool-=1
            if f.delay>0 {
                f.delay-=1
                if f.delay==0 {
                    for n in heroes.indices where heroes[n].hp>0 && heroes[n].invincible<=0 && abs(heroes[n].y-f.y)<(f.move==2 ? 63:36) && abs(heroes[n].x-f.x)<(f.move==1 ? 134 : 82) {
                        if heroes[n].guarding && (f.x-heroes[n].x)*heroes[n].side >= -10 && f.move != 2 {flash("BLOCK");tone(162,0.05,1)}
                        else {heroes[n].hp-=wave==3 ? 2:1;heroes[n].invincible=50;miss("HIT")}
                    }
                    f.cool=wave==3 ? 56 : 90
                }
            } else if f.hit==0 {
                f.side=dx>=0 ? 1 : -1
                if abs(dx)>46 {f.x+=f.side*(wave==3 ? 1.23:1.03)};if abs(dy)>6 {f.y+=dy>0 ? 0.85 : -0.85}
                if abs(dx)<71 && abs(dy)<28 && f.cool<=0 {f.delay=wave==3 ? 36 : 27;f.move=wave==3 ? (tick/73)%3 : 0}
            }
            foes[k]=f
        }
        let vanquished=foes.filter{$0.hp<=0}.count;progress+=vanquished;score+=vanquished*160
        foes.removeAll{$0.hp<=0}
        if heroes.allSatisfy({$0.hp<=0}) {outcome = .lost}
        else if foes.isEmpty {if wave==3 {outcome = .won} else {spawn();for n in heroes.indices where heroes[n].hp>0{heroes[n].hp=min(12,heroes[n].hp+2)}}}
    }
    override func drawFooter(_ c:Canvas,_ accent:UInt32) {
        let vitality=heroes.enumerated().map { "P\($0.offset+1)  \(max(0,$0.element.hp))/12" }.joined(separator:"   ")
        let target=wave==3 ? "首领耐力" : "待击退敌人"
        let targetValue=wave==3 ? "\(max(0,foes.first?.hp ?? 0))" : "\(foes.count)"
        counters(c,[("竞技场波次","\(wave) / 3",gold),("战士体力",vitality,mint),(target,targetValue,red),("累计击退","\(progress)",ivory)])
    }
    func soldier(_ c:Canvas,_ x:Double,_ y:Double,_ side:Double,_ ink:UInt32,_ shield:Bool,_ swing:Bool,_ boss:Bool,_ alert:Bool){
        let v=boss ? 1.48:1.0
        c.context.saveGState();c.context.translateBy(x:x,y:y);c.context.scaleBy(x:side*v,y:v)
        c.panel(-19,-5,42,10,5,night,0.24);c.line(-8,-20,-13,0,7,0x403947);c.line(6,-20,12,0,7,0x403947)
        c.poly([CGPoint(x:-13,y:-42),CGPoint(x:11,y:-44),CGPoint(x:15,y:-15),CGPoint(x:-13,y:-17)],ink)
        c.circle(1,-51,12,0xDBA477);c.panel(-11,-65,25,15,5,boss ? gold:0xC4A46A);c.rect(2,-55,12,3,night)
        c.line(-11,-63,-17,-72,5,ink);c.line(-17,-72,-30,-69,6,ink)
        if boss {c.line(-10,-62,-22,-77,5,ivory);c.line(8,-64,18,-79,5,ivory)}
        if swing {c.line(8,-32,57,-46,5,ivory);c.line(12,-24,7,-38,4,gold)}
        else {c.line(13,-31,26,-58,4,ivory)}
        if shield {c.circle(15,-31,16,0x8C784F);c.ring(15,-31,15,3,gold);c.circle(15,-31,4,gold)}
        if alert {c.text("!",-4,-99,20,red)}
        c.context.restoreGState()
    }
    override func draw(_ c:Canvas) {
        backdrop(c,gold,"双刃战士  ·  青铜竞技场","动作键挥砍，副键挡盾。近身按副键擒敌，再按攻击或松开即可投掷。")
        c.panel(35,101,890,338,17,0xADB7A9);c.circle(725,163,39,0xFFE0A5)
        for k in 0..<9 {let x=51.0+Double(k)*105;c.rect(x,150,24,122,0xC6C5B1);c.rect(x-7,143,38,10,ivory);c.rect(x-7,261,38,9,0xE1D5B8)}
        c.rect(36,271,888,165,0xC49574)
        for k in 0..<4 {c.line(37,282+Double(k)*43,922,282+Double(k)*43,2,0xAD7E68)}
        for (n,h) in heroes.enumerated() where h.hp>0 {soldier(c,h.x,h.y,h.side,n==0 ? 0x32767B:0x9B534F,h.guarding,h.attack>0,false,false)}
        for f in foes {soldier(c,f.x,f.y,f.side,f.hit>0 ? ivory:red,false,f.delay>0 && f.delay<10,wave==3,f.delay>0)}
        for (j,h) in heroes.enumerated(){let x=60.0+Double(j)*172;c.panel(x,117,139,11,5,night,0.65);c.panel(x,117,max(0,139*Double(h.hp)/12),11,5,mint)}
        let location = ["港口回廊","铜盾广场","独眼王座"][min(2,max(0,wave-1))]
        c.text(location,757,117,16,night)
    }
}
