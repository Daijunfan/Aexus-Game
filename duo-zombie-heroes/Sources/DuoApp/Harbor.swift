import Foundation

struct V: Equatable {
    var x: Double, y: Double
    init(_ x: Double, _ y: Double) { self.x=x; self.y=y }
    static func + (l: V, r: V) -> V { V(l.x+r.x,l.y+r.y) }
    static func - (l: V, r: V) -> V { V(l.x-r.x,l.y-r.y) }
    static func * (l: V, r: Double) -> V { V(l.x*r,l.y*r) }
    var length: Double { hypot(x,y) }
    var unit: V { length > 0.001 ? self*(1/length) : V(0,0) }
}
struct Stage {
    let name: String, district: String, code: String, horizon: String, light: String
    static let all = [
        Stage(name:"渡轮码头",district:"FERRY TERMINAL",code:"01",horizon:"48606F",light:"FED082"),
        Stage(name:"冷藏仓库",district:"COLD STORAGE",code:"02",horizon:"405978",light:"85CFE6"),
        Stage(name:"旧城高架",district:"EAST VIADUCT",code:"03",horizon:"795567",light:"FFAD92"),
        Stage(name:"泵站围场",district:"PUMP STATION",code:"04",horizon:"3D716C",light:"99E3B4"),
        Stage(name:"北岸船坞",district:"NORTH SHIPYARD",code:"05",horizon:"67597F",light:"CEC8FF"),
        Stage(name:"黎明灯塔",district:"DAWN LIGHTHOUSE",code:"06",horizon:"9D7374",light:"FFE0A1")]
}
enum PlayPhase { case lobby, combat, shop, fallen, rescued }
struct Gun {
    let title: String, code: String, price: Int, clip: Int, cadence: Double, power: Int, pellets: Int
    static let all = [
        Gun(title:"巡警手枪",code:"P9",price:0,clip:12,cadence:0.26,power:23,pellets:1),
        Gun(title:"泵动霰弹枪",code:"S12",price:100,clip:6,cadence:0.58,power:21,pellets:5),
        Gun(title:"紧凑冲锋枪",code:"M9",price:155,clip:32,cadence:0.095,power:16,pellets:1),
        Gun(title:"巡防步枪",code:"R4",price:235,clip:22,cadence:0.16,power:44,pellets:1)]
}
struct Survivor {
    var pos: V, face=1.0, hp=100.0, grace=0.0, revive=0.0, cooldown=0.0, reload=0.0, flash=0.0, stride=0.0
    var gun=0, owns=[true,false,false,false], rounds=Gun.all.map(\.clip), damage=0, armor=0
    var shots=0
}
struct Walker {
    var pos:V, kind:Int, hp:Double, id:Int, wound=0.0
}
struct Bolt { var p:V, v:V, ttl:Double, damage:Double, team:Int }
struct Fleck { var p:V, v:V, ttl:Double, tone:Int }
struct Assist { var life=false, cash=false, ammo=false }
final class Harbor {
    static let step=1.0/120.0
    var phase=PlayPhase.lobby, stage=0, wallet=0, kills=0, totalKills=0, ticks=0, run=0
    var heroes=[Survivor(pos:V(465,425)),Survivor(pos:V(635,430))]
    var walkers=[Walker](), bolts=[Bolt](), flecks=[Fleck](), assist=Assist()
    var spawn=0, quota=0, spawnTime=0.0, serial=0, masks=[0,0], last=[0,0]
    var seed:UInt64=112384
    var shopPlayer=0, notice="", noticeTime=0.0
    func random()->Double { seed=seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed>>33)/2147483648 }
    func start(_ level:Int=0) {
        run+=1; wallet=50; totalKills=0; ticks=0; serial=0; seed=112384
        heroes=[Survivor(pos:V(465,425)),Survivor(pos:V(635,430))]
        enter(level)
    }
    func enter(_ level:Int) {
        stage=max(0,min(Stage.all.count-1,level)); phase = .combat
        kills=0; spawn=0; quota=9+stage*4; spawnTime=0.15; walkers=[]; bolts=[]; flecks=[]
        for i in heroes.indices {
            heroes[i].pos=V(465+Double(i)*165,425+Double(i)*22)
            heroes[i].hp=max(heroes[i].hp,60); heroes[i].revive=0; heroes[i].grace=1
            heroes[i].reload=0; heroes[i].rounds=Gun.all.map(\.clip)
        }
        last=masks; notice=""
    }
    func message(_ s:String){ notice=s;noticeTime=2 }
    func purchase(_ item:Int)->Bool {
        guard phase == .shop, (0...5).contains(item) else { return false }
        let i=shopPlayer
        if item<4,heroes[i].owns[item] { heroes[i].gun=item;heroes[i].reload=0;message("已装备 "+Gun.all[item].title);return true }
        let rank=item==4 ? heroes[i].damage : heroes[i].armor
        if item>=4 && rank>=3 {message("强化已满级");return false}
        let price=item<4 ? Gun.all[item].price : (70+rank*55)
        guard assist.cash || wallet>=price else {message("小队资金不足");return false}
        if !assist.cash {wallet-=price}
        if item<4 {heroes[i].owns[item]=true;heroes[i].gun=item;heroes[i].reload=0}
        else if item==4 {heroes[i].damage+=1}
        else {heroes[i].armor+=1;heroes[i].hp=100}
        message("已交付给 P"+String(i+1));return true
    }
    func advance(){guard phase == .shop else{return}; if stage==5{phase = .rescued}else{enter(stage+1)}}
    func cycle(_ i:Int,_ direction:Int){
        for n in 1...4 { let g=(heroes[i].gun+direction*n+16)%4
            if heroes[i].owns[g]{heroes[i].gun=g;heroes[i].reload=0;return}
        }
    }
    func fire(_ i:Int){
        let h=heroes[i],gun=Gun.all[h.gun]
        guard h.cooldown<=0 && (assist.ammo || h.reload<=0) else{return}
        if !assist.ammo && h.rounds[h.gun]<=0 {heroes[i].reload=1.05;return}
        let muzzle=h.pos+V(h.face*14,-17)
        var aim=V(h.face,0)
        if let target=walkers.min(by:{($0.pos-h.pos).length<($1.pos-h.pos).length}) {
            aim=(target.pos+V(0,-15)-muzzle).unit
            if abs(aim.x)>0.05 {heroes[i].face=aim.x<0 ? -1:1}
        }
        for pellet in 0..<gun.pellets {
            let angle=atan2(aim.y,aim.x)+(Double(pellet)-Double(gun.pellets-1)/2)*0.062
            bolts.append(Bolt(p:muzzle,v:V(cos(angle),sin(angle))*790,ttl:1.48,damage:Double(gun.power)*(1+0.32*Double(h.damage)),team:i))
        }
        if !assist.ammo {heroes[i].rounds[h.gun]-=1}
        heroes[i].cooldown=gun.cadence;heroes[i].shots+=1;heroes[i].flash=0.075
    }
    func tick(){
        let dt=Self.step; ticks+=1;noticeTime-=dt
        defer{last=masks}
        guard phase == .combat else{return}
        for i in heroes.indices {
            heroes[i].grace-=dt;heroes[i].flash-=dt;heroes[i].cooldown-=dt
            if heroes[i].reload>0 {
                heroes[i].reload-=dt
                if heroes[i].reload<=0 {let g=heroes[i].gun;heroes[i].rounds[g]=Gun.all[g].clip}
            }
            if assist.life && heroes[i].hp<=0 {heroes[i].hp=100}
            if heroes[i].hp<=0 {
                if heroes[1-i].hp>0 && (heroes[1-i].pos-heroes[i].pos).length<65 {
                    heroes[i].revive+=dt
                    if heroes[i].revive>=1.4 {heroes[i].hp=55;heroes[i].grace=2;heroes[i].revive=0}
                }else{heroes[i].revive=0}
                continue
            }
            let m=masks[i],edge=m & ~last[i]
            if edge&32 != 0 {cycle(i,-1)};if edge&64 != 0 {cycle(i,1)}
            let move=V(Double((m>>1&1)-(m&1)),Double((m>>3&1)-(m>>2&1))).unit
            let p=heroes[i].pos+move*(193*dt)
            heroes[i].pos=V(min(1087,max(32,p.x)),min(535,max(259,p.y)))
            if move.length>0 {heroes[i].stride+=dt*11;if move.x != 0 {heroes[i].face=move.x>0 ? 1 : -1}}
            if m&16 != 0 {fire(i)}
        }
        spawnTime-=dt
        if spawn<quota && spawnTime<=0 {
            let side=spawn%2,kind=stage>0 && spawn%5==4 ? 2 : (spawn%3==2 ? 1:0)
            serial+=1;walkers.append(Walker(pos:V(side==0 ? -15:1135,264+random()*258),kind:kind,hp:Double([48,30,142][kind]+stage*7),id:serial))
            spawn+=1;spawnTime=max(0.43,0.99-Double(stage)*0.076)
        }
        for j in walkers.indices {
            walkers[j].wound-=dt
            let i=heroes[0].hp<=0 ? 1 : (heroes[1].hp<=0 || (heroes[0].pos-walkers[j].pos).length < (heroes[1].pos-walkers[j].pos).length ? 0:1)
            let d=heroes[i].pos-walkers[j].pos
            if d.length>18 { walkers[j].pos=walkers[j].pos+d.unit*(dt*Double([46,84,32][walkers[j].kind]+stage*3)) }
            else if heroes[i].grace<=0 && !assist.life {heroes[i].hp=max(0,heroes[i].hp-Double(16-heroes[i].armor*3));heroes[i].grace=0.65}
        }
        for k in bolts.indices {
            bolts[k].p=bolts[k].p+bolts[k].v*dt;bolts[k].ttl-=dt
            if let j=walkers.firstIndex(where:{$0.hp>0 && ($0.pos+V(0,-15)-bolts[k].p).length<19}){
                walkers[j].hp-=bolts[k].damage;walkers[j].wound=0.08;bolts[k].ttl=0
                for _ in 0..<4 {flecks.append(Fleck(p:bolts[k].p,v:V(random()*150-75,-random()*82),ttl:0.25+random()*0.15,tone:bolts[k].team))}
            }
        }
        let dead=walkers.filter{$0.hp<=0}.count
        kills+=dead;totalKills+=dead;wallet+=dead*9
        walkers.removeAll{$0.hp<=0};bolts.removeAll{$0.ttl<=0}
        for k in flecks.indices {flecks[k].p=flecks[k].p+flecks[k].v*dt;flecks[k].v.y+=dt*200;flecks[k].ttl-=dt}
        flecks.removeAll{$0.ttl<=0}
        if heroes.allSatisfy({$0.hp<=0}) {phase = .fallen}
        else if kills==quota {wallet+=55+stage*15;phase = .shop;shopPlayer=0}
    }
}
