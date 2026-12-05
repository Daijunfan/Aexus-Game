import Foundation
import OldGamesArcadeCore

final class StandDefense: ArcadeGame, ArcadeAudioSource {
    let sound = CampaignSound()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    struct Walker {
        var x: Double
        let y: Double
        let pace: Double
        var life: Int
        let kind: Int
        var stagger = 0
    }
    struct Shot {
        let x: Double, y: Double, hit: Bool
        var frames = 13
    }
    var level = 1, night = 1, wall = 100, crew = 0, armory = 0
    var weapon = 0, rounds = 8, reloading = 0, cooldown = 0, allyClock = 0
    var pending = 0, serial = 0, spawn = 0, kills = 0, tick = 0
    var daylight = false, plan = [0,0,0], choice = 0
    var gunParts = 0, search = 0
    var aim = CampaignPoint(359,286)
    var walkers: [Walker] = [], shots: [Shot] = []
    var outcome = Outcome.playing
    var capacity: Int { [8,5,18][weapon] }
    var score: Int { kills*80 + crew*100 + (outcome == .won ? wall*5 : 0) }
    var stateKey: String { "\(night)|\(wall)|\(crew)|\(weapon)|\(rounds)|\(gunParts)|\(plan)|\(Int(aim.x)),\(Int(aim.y))|\(walkers.map { Int($0.x) })|\(kills)" }
    init(_ stage: Int) { reset(stage) }
    func reset(_ stage: Int) {
        level=max(1,min(3,stage)); night=1; wall=100; crew=0; armory=0; weapon=0
        rounds=capacity; reloading=0; cooldown=0; allyClock=90; kills=0; tick=0
        daylight=false; plan=[0,0,0]; choice=0; gunParts=0; search=0; outcome = .playing
        serial=0; aim = .init(359,286); shots.removeAll(); walkers.removeAll()
        beginNight()
        walkers.append(.init(x:120,y:335,pace:0.68,life:3,kind:0))
    }
    func beginNight() {
        daylight=false; pending=6+night*2+level; spawn=45; rounds=capacity; reloading=0
    }
    func allocate(_ index: Int) {
        guard plan.indices.contains(index), plan.reduce(0,+)<6 else { return }
        plan[index]+=1
    }
    func depart() {
        gunParts+=plan[0]; armory=min(2,gunParts/3)
        search+=plan[1]; crew=min(3,search/3); wall=min(100,wall+plan[2]*13)
        sound.cue(412,0.16,0.13,1); weapon=armory; night+=1; plan=[0,0,0]; beginNight()
    }
    func fire() {
        guard cooldown==0, reloading==0 else { return }
        guard rounds>0 else { reloading=125; return }
        sound.cue([154,88,203][weapon],weapon==1 ? 0.12:0.055,0.16,3)
        rounds-=1; cooldown=[25,72,12][weapon]
        let radius = weapon==1 ? 55.0 : 25.0
        let candidates=walkers.indices.filter { i in
            let w=walkers[i]
            return hypot((w.x-aim.x)*0.95,(w.y-20-aim.y)*0.72)<radius
        }.sorted { walkers[$0].x > walkers[$1].x }
        for i in candidates.prefix(weapon==1 ? 4 : 1) {
            let headshot = hypot(walkers[i].x-aim.x,walkers[i].y-36-aim.y)<12
            walkers[i].life -= headshot ? 4 : (weapon==1 ? 3 : 2); walkers[i].stagger=20
        }
        shots.append(.init(x:aim.x,y:aim.y,hit:!candidates.isEmpty))
        if rounds==0 { reloading=weapon==1 ? 160 : 115 }
    }
    func step(_ input: InputFrame) {
        let keys=input.pressed, held=input.held
        guard outcome == .playing else {
            if keys.contains(.action) { reset(outcome == .won ? level%3+1 : level) }
            return
        }
        if daylight {
            if keys.contains(.left) { choice=(choice+2)%3 }
            if keys.contains(.right) { choice=(choice+1)%3 }
            if keys.contains(.alt) { plan[choice]=max(0,plan[choice]-1) }
            if keys.contains(.action) { allocate(choice) }
            if keys.contains(.click) {
                if input.y>=227 && input.y<=333, input.x>=126 && input.x<834 {
                    choice=Int((input.x-126)/236); allocate(choice)
                } else if input.y>=360 && input.y<=409 && input.x>=303 && input.x<=656 { depart() }
            } else if keys.contains(.up) { depart() }
            return
        }
        tick+=1
        if held.contains(.left) { aim.x-=3.3 }
        if held.contains(.right) { aim.x+=3.3 }
        if held.contains(.up) { aim.y-=2.4 }
        if held.contains(.down) { aim.y+=2.4 }
        let mouse = held.contains(.click) || keys.contains(.click)
        if mouse && input.x.isFinite && input.y.isFinite { aim = .init(input.x,input.y) }
        aim.x=min(827,max(8,aim.x)); aim.y=min(418,max(185,aim.y))
        cooldown=max(0,cooldown-1)
        if reloading>0 { reloading-=1; if reloading==0 { rounds=capacity; sound.cue(780,0.04,0.09,0) } }
        if keys.contains(.secondary) && armory>0 { weapon=(weapon+1)%(armory+1); reloading=100; rounds=0 }
        if keys.contains(.alt) && reloading==0 && rounds<capacity { reloading=110 }
        if mouse || keys.contains(.action) || held.contains(.action) { fire() }
        spawn-=1
        if pending>0 && spawn<=0 {
            let kind=(serial+night+level)%4, row=(serial*5+night*3+level)%7
            let pace=[0.70,0.91,1.40,0.6][kind] + Double(level-1)*0.09
            walkers.append(.init(x:serial == 0 ? 150 : 5,y:235+Double(row*25),pace:pace,life:kind==3 ? 6:3,kind:kind))
            pending-=1; serial+=1; spawn=max(61,155-night*14-level*8)
        }
        allyClock-=1
        if crew>0 && allyClock<=0, let i=walkers.indices.max(by:{ walkers[$0].x<walkers[$1].x }) {
            walkers[i].life-=1+crew; allyClock=max(55,155-crew*20)
        }
        for i in walkers.indices.reversed() {
            if walkers[i].life<=0 { walkers.remove(at:i); kills+=1; continue }
            if walkers[i].stagger>0 { walkers[i].stagger-=1; continue }
            if walkers[i].x<751 {
                let w=walkers[i]
                let inWreckage = level==2 && (353...533).contains(w.x) && w.y>304
                let inWater = level==3 && (296...603).contains(w.x) && w.y<318
                let terrain = inWreckage ? (w.kind==2 ? 1.2:0.54) : (inWater ? 0.64:1.0)
                walkers[i].x+=w.pace*terrain
            }
            else if tick%45==0 { wall=max(0,wall-(walkers[i].kind==3 ? 5:3)) }
        }
        for i in shots.indices.reversed() { shots[i].frames-=1; if shots[i].frames<=0 { shots.remove(at:i) } }
        if wall==0 { outcome = .lost }
        else if pending==0 && walkers.isEmpty { if night==3 { outcome = .won } else { daylight=true; choice=0 } }
    }
    func draw(_ c: Canvas) {
        let sky: [UInt32]=[0x171e32,0x21253a,0x333042,0x513c49,0x6a474f,0x895958]
        for (i,color) in sky.enumerated() { c.rect(0,Double(i*37),960,38,color) }
        c.circle(685,109,36,0xdec28e); c.circle(678,97,33,0x333042)
        for i in 0..<26 {
            let x=Double(i*41), top=Double(124+(17*i)%68)
            c.rect(x,top,39,221-top,0x272a38)
            if i%4==0 { c.rect(x+8,top-14,7,16,0x272a38) }
            if i%3==0 { c.rect(x+22,top+13,5,9,0xae8166) }
        }
        c.rect(0,215,960,208,0x463c41)
        for i in 0..<55 {
            let x=Double((i*173)%953), y=Double(224+(i*47)%190)
            c.line(x,y,x+10+Double(i%13),y-1,2,0x5d4f4c)
        }
        if level==2 {
            for j in 0..<9 {
                let x=355+Double((j*53)%170), y=319+Double((j*25)%66)
                c.rect(x,y,24,9,0x6b5751); c.line(x+2,y+6,x+17,y-5,3,0x907662)
            }
            c.rect(346,207,85,23,0x635351)
            c.rect(365,193,37,16,0x59545b)
            c.circle(362,230,9,0x272832); c.circle(417,230,9,0x272832)
        } else if level==3 {
            c.rect(296,222,307,94,0x374957)
            for j in 0..<18 {
                let x=305+Double((j*53)%267), y=230+Double((j*21)%76)
                c.line(x,y,x+19,y,2,0x66727b)
            }
            for j in 0..<12 { c.rect(293+Double(j*26),323,22,66,0x615450) }
        }
        for j in 0..<11 {
            let y=203+Double(j*19)
            c.line(753,y,798,y+5,13,0x977356); c.circle(759,y,2,0x3b3635)
        }
        c.line(768,208,781,405,9,0x50403a)
        for j in 0...crew {
            let y=247+Double(j*39)
            c.circle(812,y-19,8,0xd1a381); c.rect(803,y-12,20,22,0x596d67)
            c.line(813,y-8,783,y-12,5,0xc2c4ad)
        }
        for w in walkers.sorted(by:{ $0.y<$1.y }) {
            let x=w.x, y=w.y, lean=w.kind==2 ? 6.0 : 1.0
            let stride=sin(w.x*0.15)*6, coat: [UInt32]=[0x667859,0x916750,0x8b5353,0x576e77]
            c.line(x-4,y-14,x-6-stride,y,5,0x272935); c.line(x+3,y-15,x+4+stride,y,5,0x272935)
            CampaignArt.polygon(c,[.init(x-10,y-12),.init(x-6+lean,y-30),.init(x+6+lean,y-31),.init(x+11,y-12)],coat[w.kind])
            c.circle(x+lean,y-35,7,0xa8ab83); c.rect(x+lean+2,y-37,4,2,0xffd28f)
            c.line(x+4,y-24,x+20,y-23+stride,4,coat[w.kind])
        }
        for shot in shots {
            c.line(783,235,shot.x,shot.y,2,0xffcc74,Double(shot.frames)/15)
            if shot.hit { c.line(shot.x-8,shot.y-6,shot.x+8,shot.y+6,3,0xf19c77) }
        }
        c.line(aim.x-14,aim.y,aim.x-4,aim.y,2,0xf8ddad); c.line(aim.x+4,aim.y,aim.x+14,aim.y,2,0xf8ddad)
        c.line(aim.x,aim.y-14,aim.x,aim.y-4,2,0xf8ddad); c.line(aim.x,aim.y+4,aim.x,aim.y+14,2,0xf8ddad)
        c.rect(0,0,960,61,0x1a202a); c.text("最后的防线",23,12,26,0xf5dfb6)
        c.text(["郊区车站","焦土公路","隔离码头"][level-1],210,21,15,0xcab7a9)
        c.text("第 \(night) 夜   /   3",782,16,19,0xf3d6a1)
        c.rect(0,423,960,117,0x21232a)
        c.text("路障  \(wall)%",26,445,18,0xf2d6b3); CampaignArt.meter(c,x:26,y:478,width:168,value:Double(wall)/100,color:0xd59769)
        c.text(["手枪","霰弹枪","冲锋枪"][weapon],243,446,18,0xf4d2a0)
        c.text(reloading>0 ? "换弹中" : "\(rounds) / \(capacity)",350,446,18,0xffeec8)
        c.text("守卫  \(crew)     ·     剩余敌人  \(pending+walkers.count)",580,446,16,0xddc8b2)
        c.text("点按或按住瞄准射击   ·   方向键移动准星   ·   行动键射击   ·   副键换弹   ·   右键换枪",26,501,14,0xc1b6b1)
        if daylight {
            c.rect(0,61,960,362,0x121721,0.94)
            c.text("天亮了，分配六小时再出发",126,117,28,0xffdfa2)
            c.text("剩余 \(6-plan.reduce(0,+)) 小时     ·     ← → 选工作，行动键加时，副键撤回，↑ 出发",126,178,15,0xd2c4ad)
            for i in 0..<3 {
                let x=126+Double(i*236); c.rect(x,227,223,103,choice==i ? 0x584c43:0x33353b)
                c.text(["搜寻武器","寻找同伴","维修路障"][i],x+13,239,20,0xf7d5a4)
                c.text(["3 小时解锁一把","3 小时招募一人","每小时修复 13%"][i],x+13,270,14,0xdbccba)
                c.text("\(plan[i]) 小时",x+13,299,15,0xffe6a6)
            }
            c.rect(303,360,353,49,0x745945); c.text("结束白昼，迎战下一夜",365,372,18,0xffe8bb)
        }
        CampaignArt.screen(c,outcome,"黎明，救援抵达","路障失守")
    }
}
