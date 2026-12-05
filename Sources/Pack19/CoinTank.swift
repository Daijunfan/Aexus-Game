import Foundation
import OldGamesArcadeCore

final class CoinTank: ArcadeGame, ArcadeAudioSource {
    private var notes: [ArcadeTone] = []
    func drainAudioEvents() -> [ArcadeTone] {
        defer { notes.removeAll(keepingCapacity: true) }
        return notes
    }
    private func tone(_ hz: Double, _ voice: Int = 0) {
        if notes.count < 8 { notes.append(ArcadeTone(hz, 0.09, 0.16, voice)) }
    }

    private struct Guppy {
        var x, y, vx, vy: Double
        var age=0, fullness=2400, meals=0, lastCoin=0
    }
    private struct Drop { var x, y: Double; var value, life: Int }
    private struct Intruder { var x, y: Double; var health: Int }
    private var fish: [Guppy] = [], food: [Drop] = [], coins: [Drop] = []
    private var cursorX=270.0, cursorY=205.0, padActive=false
    private var monster: Intruder?
    private var frame=0, money=40, pieces=0, feedGrade=1, tool=0, bolts=0, alarm=0
    private var swordsman=false, swordX=120.0, swordY=220.0
    private var flashX=0.0, flashY=0.0, flash=0
    private var notice="投喂会长大并掉落金币；点击金币收入钱箱。"
    private let level: Int
    private let waterTop=82.0, sand=415.0
    var outcome = Outcome.playing
    var score: Int { money+pieces*130+bolts*2 }
    var stateKey: String {
        let stock=fish.map { "\(Int($0.x)),\(Int($0.y)),\($0.meals),\($0.fullness/100)" }.joined(separator:"|")
        return "\(stock):\(money):\(pieces):\(food.count):\(coins.count):\(feedGrade):\(swordsman):\(monster?.health ?? 0):\(outcome.rawValue)"
    }
    init(_ rawLevel: Int) {level=min(3,max(1,rawLevel)); reset()}
    private func reset() {
        fish=[Guppy(x:263,y:232,vx:0.35,vy:0),Guppy(x:365,y:280,vx:-0.38,vy:0)]
        food=[]; coins=[]; monster=nil; frame=0; pieces=0; feedGrade=1; money=40
        cursorX=270;cursorY=205;padActive=false;bolts=0; alarm=0; swordsman=false; swordX=120; swordY=220; flash=0
        notice="水族店开张。点鱼上方喂食，鱼吃得越好，产币越快。"; outcome = .playing
    }
    private var eggPrice: Int {90+level*15+pieces*30}
    private func shop() {
        let costs=[28,42,80,eggPrice], cost=costs[tool]
        guard money>=cost else {notice="还差 $\(cost-money)，收集下沉的金币。"; return}
        switch tool {
        case 0:
            guard fish.count<16 else {notice="鱼缸满员。"; return}
            fish.append(Guppy(x:110+Double((frame*7)%700),y:134,vx:0.4,vy:0)); notice="小鱼苗入缸。"
        case 1:
            guard feedGrade<3 else {notice="饲料已升至最高级。"; return}
            feedGrade+=1; notice="饲料升级，一粒可以维持更久。"
        case 2:
            guard !swordsman else {notice="剑鱼正在巡逻。";return}
            swordsman=true; notice="剑鱼加入守卫。"
        default:
            pieces+=1; notice="收好第 \(pieces) 块蛋片。"
            if pieces==3 {outcome = .won}
        }
        money-=cost; tone(tool==3 ? 890 : 490, 2)
    }
    private func tap(_ x: Double,_ y: Double) {
        if y>=453 && y<513 && x>=24 && x<936 {tool=Int((x-24)/228); shop();return}
        guard y>=waterTop && y<=sand+15 else {return}
        if var m=monster, hypot(x-m.x,y-m.y)<48 {
            tone(124, 3); m.health-=1; m.x+=x>=m.x ? -9:9; bolts+=1; flash=12; flashX=x; flashY=y
            if m.health<=0 {monster=nil; money+=12; notice="入侵结束！守卫奖励 $12。"} else {monster=m}
            return
        }
        if let k=coins.indices.min(by:{hypot(x-coins[$0].x,y-coins[$0].y)<hypot(x-coins[$1].x,y-coins[$1].y)}),
           hypot(x-coins[k].x,y-coins[k].y)<28 {
            let v=coins.remove(at:k).value; money+=v; tone(820, 1); notice="已收 $\(v)。";return
        }
        if money>=1 && food.count<8 {
            money-=1; tone(330); food.append(Drop(x:min(932,max(28,x)),y:y,value:feedGrade,life:900))
        }
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.action) || i.pressed.contains(.click) { reset() }; return
        }
        frame+=1; flash=max(0,flash-1); alarm=max(0,alarm-1)
        if i.pressed.contains(.click) {
            padActive=false
            if i.x.isFinite && i.y.isFinite {cursorX=i.x;cursorY=i.y;tap(i.x,i.y)}
        } else {
            let dx=(i.held.contains(.right) ? 1.0 : 0.0)-(i.held.contains(.left) ? 1.0 : 0.0)
            let dy=(i.held.contains(.down) ? 1.0 : 0.0)-(i.held.contains(.up) ? 1.0 : 0.0)
            if dx != 0 || dy != 0 || i.pressed.contains(.action) {padActive=true}
            cursorX=min(940,max(20,cursorX+dx*2.8));cursorY=min(514,max(79,cursorY+dy*2.8))
            if i.pressed.contains(.action) {tap(cursorX,cursorY)}
            if i.pressed.contains(.alt) {
                padActive=true;tool=(tool+1)%4;cursorX=120+228*Double(tool);cursorY=476
            }
        }
        guard outcome == .playing else {return}
        for j in food.indices {food[j].y=min(sand,food[j].y+0.29);food[j].life-=1}
        for j in coins.indices {coins[j].y=min(sand,coins[j].y+0.33);coins[j].life-=1}
        food.removeAll{$0.life<=0}; coins.removeAll{$0.life<=0}
        for j in fish.indices {
            var f=fish[j]; f.age+=1; f.fullness-=1; f.lastCoin+=1
            var tx=f.x+f.vx*90, ty=f.y+sin(Double(frame+j*240)/104)*18
            if f.x<80 {tx=175}; if f.x>880 {tx=785}
            if let k=food.indices.min(by:{ hypot(f.x-food[$0].x,f.y-food[$0].y)<hypot(f.x-food[$1].x,f.y-food[$1].y) }),
               f.fullness<3000 {
                tx=food[k].x; ty=food[k].y
                if hypot(tx-f.x,ty-f.y)<17 {
                    let bite=food.remove(at:k); f.fullness=min(4800,f.fullness+1350*bite.value); f.meals+=1
                }
            }
            if let m=monster, hypot(f.x-m.x,f.y-m.y)<110 {tx=f.x+(f.x-m.x)*2; ty=f.y+(f.y-m.y)*2}
            let dx=tx-f.x, dy=ty-f.y, norm=max(1,hypot(dx,dy))
            f.vx=0.96*f.vx+0.04*dx/norm*0.94
            f.vy=0.96*f.vy+0.04*dy/norm*0.88
            f.x=min(928,max(32,f.x+f.vx)); f.y=min(sand-9,max(waterTop+18,f.y+f.vy))
            if f.fullness>0 && f.lastCoin>=max(260,610-min(5,f.meals)*65) {
                f.lastCoin=0; coins.append(Drop(x:f.x,y:f.y+9,value:f.meals<2 ? 6 : (f.meals<5 ? 13 : 22),life:1060))
            }
            fish[j]=f
        }
        fish.removeAll{$0.fullness<=0}
        if monster==nil && frame%(2950-level*380)==0 {
            monster=Intruder(x:(frame/(2950-level*380))%2==0 ? 20:940,y:170,health:4+level*2)
            alarm=240; notice="入侵警报！连续点怪物，将它赶出水族箱。"
        }
        if var m=monster, let j=fish.indices.min(by:{ hypot(fish[$0].x-m.x,fish[$0].y-m.y)<hypot(fish[$1].x-m.x,fish[$1].y-m.y) }) {
            let dx=fish[j].x-m.x,dy=fish[j].y-m.y,n=max(1,hypot(dx,dy))
            m.x+=dx/n*(0.40+Double(level)*0.13);m.y+=dy/n*(0.40+Double(level)*0.13)
            if n<19 && frame%75==0 {fish.remove(at:j)}
            if swordsman && hypot(swordX-m.x,swordY-m.y)<55 && frame%54==0 {m.health-=1}
            monster=m.health>0 ? m:nil
        }
        if swordsman {
            let tx=monster?.x ?? (480+cos(Double(frame)/270)*290)
            let ty=monster?.y ?? (230+sin(Double(frame)/160)*63)
            let n=max(1,hypot(tx-swordX,ty-swordY)); swordX+=(tx-swordX)/n*1.7; swordY+=(ty-swordY)/n*1.7
        }
        if fish.isEmpty {outcome = .lost}
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x163642)
        c.text("珍珠湾  /  水族箱 \(level)",24,18,25,0xffe49c)
        c.text("钱箱 $\(money)       饲料 \(feedGrade)级       蛋片 \(pieces) / 3",438,19,21,0xe5f4e7)
        for j in 0..<18 {
            let f=Double(j)/17
            let col=UInt32(22-Int(f*12))*65536+UInt32(142-Int(f*64))*256+UInt32(157-Int(f*52))
            c.rect(9,67+Double(j)*20,942,21,col)
        }
        for j in 0..<22 {
            let x=Double((j*109)%932)+12
            let y=410-Double((frame/3+j*67)%315)
            c.circle(x,y,Double(2+j%4),0xb6efe6,0.33)
        }
        c.rect(9,416,942,21,0xc6ad78)
        for j in 0..<33 {
            let x=Double((j*97)%929)+12, h=Double(22+j*17%49)
            c.line(x,419,x-4,419-h/2,5,0x34715e)
            c.line(x-4,419-h/2,x+sin(Double(frame)/110+Double(j))*8,419-h,4,0x5ba778)
        }
        for f in fish {
            let side=f.vx<0 ? -1.0 : 1.0, r=Double(11+min(6,f.meals))
            let tint:UInt32=f.fullness<620 ? 0xada8a0 : (f.meals<3 ? 0xf8bf54 : 0xfa8652)
            c.line(f.x-side*r*0.65,f.y,f.x-side*r*1.7,f.y-r*0.60,r*0.55,tint)
            c.line(f.x-side*r*0.65,f.y,f.x-side*r*1.7,f.y+r*0.60,r*0.55,tint)
            c.line(f.x-r*0.43,f.y,f.x+r*0.43,f.y,r*1.54,tint)
            c.circle(f.x+side*r*0.65,f.y-2,r*0.24,0xfff7d9)
            c.circle(f.x+side*r*0.70,f.y-2,r*0.11,0x203f41)
        }
        for f in food { c.circle(f.x,f.y,4+Double(f.value),0xdf9a68); c.circle(f.x-1,f.y-2,1.7,0xffdb91) }
        for coin in coins {
            c.circle(coin.x,coin.y,10,0xbb7731);c.circle(coin.x,coin.y-1,8,0xffda68)
            c.line(coin.x,coin.y-6,coin.x,coin.y+3,2,0xb58036)
        }
        if swordsman {
            c.line(swordX-13,swordY+3,swordX+12,swordY-2,12,0x9ecbd5)
            c.line(swordX+10,swordY-2,swordX+39,swordY-7,3,0xecf7e9)
        }
        if let m=monster {
            for k in 0..<6 {let a=Double(k)*1.047; c.line(m.x+cos(a)*16,m.y+sin(a)*16,m.x+cos(a)*31,m.y+sin(a)*29,7,0xda7591)}
            c.circle(m.x,m.y,23,0x914c72); c.circle(m.x,m.y-3,11,0xfde6c6);c.circle(m.x,m.y-3,5,0x442840)
            c.rect(m.x-22,m.y-36,44,4,0x343147);c.rect(m.x-22,m.y-36,44*Double(m.health)/Double(4+level*2),4,0xe98476)
        }
        if flash>0 {c.circle(flashX,flashY,32-Double(flash),0xffce8b,Double(flash)/30)}
        let names=["鱼苗  $28","饲料  $42","剑鱼  $80","蛋片  $\(eggPrice)"]
        for j in names.indices {
            let x=24+Double(j)*228
            c.rect(x,453,218,47,j==tool ? 0xd4af60 : 0x547773)
            c.rect(x+3,456,212,41,0x234951);c.text(names[j],x+18,463,21,0xffebbd)
        }
        if padActive {
            c.line(cursorX-8,cursorY,cursorX+8,cursorY,2,0xffefd0)
            c.line(cursorX,cursorY-8,cursorX,cursorY+8,2,0xffefd0)
        }
        c.text(notice,25,508,15,0xbddfce)
        if outcome != .playing {
            c.rect(238,173,484,100,0x123843,0.94)
            c.text(outcome == .won ? "三片合一 · 金蛋孵化！" : "鱼群消失 · 本次闭馆",294,188,28,0xffe79b)
            c.text("按 R 键重新开始，再养一缸鱼",319,236,17,0xd5f1de)
        }
    }
}
