import Foundation
import OldGamesArcadeCore

// Thumbstick motion, field marks and bitmap-style figures shared by the four cartridges.
private struct C18Point {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func delta(to p: Self) -> Self { Self(p.x-x, p.y-y) }
    var length: Double { hypot(x,y) }
    var unit: Self { let n = max(0.001,length); return Self(x/n,y/n) }
    func advanced(_ v: Self, _ n: Double) -> Self { Self(x+v.x*n, y+v.y*n) }
    func confined(_ lowX: Double, _ highX: Double, _ lowY: Double, _ highY: Double) -> Self {
        Self(max(lowX,min(highX,x)),max(lowY,min(highY,y)))
    }
}
private func c18Stick(_ f: InputFrame, _ second: Bool = false) -> C18Point {
    let x = (f.held.contains(second ? .p2Right : .right) ? 1.0 : 0) - (f.held.contains(second ? .p2Left : .left) ? 1.0 : 0)
    let y = (f.held.contains(second ? .p2Down : .down) ? 1.0 : 0) - (f.held.contains(second ? .p2Up : .up) ? 1.0 : 0)
    return C18Point(x,y).unit
}
private func c18Bar(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ fraction: Double, _ color: UInt32) {
    c.rect(x,y,w,8,0x132031); c.rect(x,y,w*max(0,min(1,fraction)),8,color)
}
private func c18Panel(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ border: UInt32, _ fill: UInt32) {
    c.rect(x,y,w,h,border); c.rect(x+2,y+2,w-4,h-4,fill)
}
private struct C18RNG {
    var seed: UInt64
    mutating func grab(_ bound: Int) -> Int {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Int((seed >> 33) % UInt64(max(1,bound)))
    }
}
private final class C18ToneQueue {
    private var events: [ArcadeTone] = []
    func add(_ hz: Double, _ duration: Double, _ volume: Double, _ voice: Int) {
        if events.count >= 12 { events.removeFirst() }
        events.append(ArcadeTone(hz, duration, volume, voice))
    }
    func drain() -> [ArcadeTone] {
        let batch = events
        events.removeAll(keepingCapacity: true)
        return batch
    }
}
private protocol C18SoundGame: ArcadeGame, ArcadeAudioSource {
    var tones: C18ToneQueue { get }
}
extension C18SoundGame {
    func drainAudioEvents() -> [ArcadeTone] { tones.drain() }
}
private final class C18Replay: ArcadeGame, ArcadeAudioSource {
    let game: any C18SoundGame
    init(_ game: any C18SoundGame) { self.game = game }
    func drainAudioEvents() -> [ArcadeTone] { game.drainAudioEvents() }
    var score: Int { game.score }
    var outcome: Outcome { game.outcome }
    var stateKey: String { game.stateKey }
    func step(_ f: InputFrame) {
        if game.outcome == .playing { game.step(f) }
    }
    func draw(_ c: Canvas) {
        game.draw(c)
        if game.outcome != .playing {
            c18Panel(c,233,190,494,118,0xe1c78c,0x151b24)
            c.text(game.outcome == .won ? "挑战完成" : "冒险结束",389,204,29,0xffe6af)
            c.text("得分 \(game.score)     ·     按 R 重开本关",324,259,18,0xf9f4da)
        }
    }
}

enum P18C {
    static let games: [Cartridge] = [
        Cartridge("pack18-09","以撒的结合","The Binding of Isaac","地牢与角色扮演","方向移动，行动键连续发射，二号方向键或按住鼠标独立瞄准。副键炸弹。清房后从左右门取道具，北门通首领。",make:{ n in C18Replay(C18Cellar(n)) },demo:{ t in
            InputFrame(held: t < 75 ? [.right,.p2Up] : [.down,.action],pressed:t == 90 ? [.alt] : [])
        }),
        Cartridge("pack18-10","吸血鬼幸存者","Vampire Survivors","地牢与角色扮演","移动躲避尸潮，武器自动攻击。拾取经验晶，升级时左右选择、行动键确认。活到午夜并消灭死神。",make:{ n in C18Replay(C18Vesper(n)) },demo:{ t in
            InputFrame(held:t < 80 ? [.left,.up] : [.down])
        }),
        Cartridge("pack18-11","勇者斗恶龙","Dragon Quest","地牢与角色扮演","上下选择，行动键确认，鼠标可直接点选。整备后出城，利用攻击、火咒、回复和防御轮流迎战，夺回纹章。",make:{ n in C18Replay(C18Quest(n)) },demo:{ t in
            InputFrame(pressed: [8,55,104].contains(t) ? [.action] : [])
        }),
        Cartridge("pack18-12","宝可梦红绿","Pokémon Red and Green","地牢与角色扮演","上下选令、行动键确认或鼠标点选。削弱野生宝可梦再投球，交换队首利用属性优势，挑战馆主。",make:{ n in C18Replay(C18League(n)) },demo:{ t in
            InputFrame(pressed: [8,54,106].contains(t) ? [.action] : [])
        })
    ]
}

private final class C18Cellar: C18SoundGame {
    let tones = C18ToneQueue()
    struct Foe { var p: C18Point; var hp: Int; let kind: Int; var beat: Int; var drift = C18Point(1,0) }
    struct Drop { var p: C18Point; let dir: C18Point; var time: Int; let enemy: Bool }
    let tier: Int
    var score = 0, outcome = Outcome.playing
    var p = C18Point(480,356), face = C18Point(0,-1), hp = 7, bombs = 2, shield = 0, wait = 0
    var room = 0, cleared = Set<Int>(), items = Set<Int>(), foes: [Foe] = [], drops: [Drop] = []
    var clock = 0, blast = 0, blastCenter = C18Point(480,270)
    init(_ n: Int) { tier = max(1,min(3,n)); enter(0,at:C18Point(480,356)) }
    var stateKey: String { "\(room):\(Int(p.x)):\(Int(p.y)):\(hp):\(bombs):\(items.sorted()):\(foes.map{$0.hp}):\(score)" }
    func enter(_ id: Int, at spot: C18Point) {
        room = id; p = spot; foes.removeAll(); drops.removeAll(); shield = 70
        guard !cleared.contains(id) else { return }
        let points = [C18Point(310,152),C18Point(666,186),C18Point(510,132),C18Point(225,280),C18Point(736,314)]
        if id == 3 { foes.append(Foe(p:C18Point(485,191),hp:22+tier*5,kind:3,beat:0)) }
        let number = id == 3 ? tier-1 : min(5,1+tier+(id == 0 ? 0 : 1))
        for i in 0..<number { foes.append(Foe(p:points[i],hp:2+(i+id)%3,kind:(i+id)%3,beat:45*i)) }
    }
    func damage() {
        guard shield == 0 else { return }; hp -= 1; shield = 110; tones.add(116, 0.14, 0.18, 1)
        if hp <= 0 { outcome = .lost }
    }
    func step(_ f: InputFrame) {
        clock += 1; shield = max(0,shield-1); wait = max(0,wait-1); blast = max(0,blast-1)
        let dir = c18Stick(f)
        if dir.length > 0.2 { face = abs(dir.x) >= abs(dir.y) ? C18Point(dir.x > 0 ? 1 : -1,0) : C18Point(0,dir.y > 0 ? 1 : -1) }
        p = p.advanced(dir,1.74).confined(77,883,96,461)
        var aim = c18Stick(f,true)
        if f.held.contains(.click) { aim = p.delta(to:C18Point(f.x,f.y)).unit }
        if aim.length < 0.1 && f.held.contains(.action) { aim = face }
        if aim.length > 0.1 && wait == 0 {
            tones.add(items.contains(2) ? 720 : 510, 0.045, 0.10, 2)
            let angles = items.contains(1) ? [-0.14,0.14] : [0.0]
            for angle in angles {
                let v = C18Point(aim.x*cos(angle)-aim.y*sin(angle),aim.x*sin(angle)+aim.y*cos(angle))
                drops.append(Drop(p:p,dir:v,time:104,enemy:false))
            }; wait = items.contains(2) ? 17 : 25
        }
        if f.pressed.contains(.alt) && bombs > 0 {
            tones.add(62, 0.24, 0.21, 3)
            bombs -= 1; blast = 28; blastCenter = p
            for i in foes.indices where p.delta(to:foes[i].p).length < 160 { foes[i].hp -= 9 }
            drops.removeAll { $0.enemy && p.delta(to:$0.p).length < 160 }
        }
        for i in foes.indices {
            var e = foes[i]; guard e.hp > 0 else { continue }; e.beat += 1
            let aim = e.p.delta(to:p).unit
            switch e.kind {
            case 0: e.p = e.p.advanced(aim,0.43+0.07*Double(tier))
            case 1:
                if e.beat % 132 == 36 { e.drift = aim }
                if (36..<75).contains(e.beat%132) { e.p = e.p.advanced(e.drift,2.6) }
            case 2:
                e.p = e.p.advanced(aim,e.p.delta(to:p).length > 235 ? 0.5 : -0.24)
                if e.beat%170 == 0 { drops.append(Drop(p:e.p,dir:aim,time:275,enemy:true)) }
            default:
                e.p = e.p.advanced(aim,0.47)
                if e.beat%156 == 0 {
                    for k in 0..<8 { let a = Double(k)*Double.pi/4 + Double(e.beat/156%2)*0.18
                        drops.append(Drop(p:e.p,dir:C18Point(cos(a),sin(a)),time:240,enemy:true))
                    }
                }
            }
            e.p = e.p.confined(81,879,101,454); foes[i] = e
            if e.p.delta(to:p).length < (e.kind == 3 ? 41 : 25) { damage() }
        }
        for i in drops.indices {
            var b = drops[i]; b.p = b.p.advanced(b.dir,b.enemy ? 1.5 : 4.8); b.time -= 1
            if b.enemy { if b.p.delta(to:p).length < 15 { damage(); b.time = 0 } }
            else if let j = foes.firstIndex(where:{ $0.hp > 0 && $0.p.delta(to:b.p).length < ($0.kind == 3 ? 34 : 19) }) {
                foes[j].hp -= items.contains(2) ? 2 : 1; b.time = 0
            }
            drops[i] = b
        }
        score += 25*foes.filter{$0.hp <= 0}.count; foes.removeAll{$0.hp <= 0}
        drops.removeAll{$0.time <= 0 || $0.p.x < 63 || $0.p.x > 897 || $0.p.y < 88 || $0.p.y > 468}
        guard foes.isEmpty, outcome == .playing else { return }
        cleared.insert(room)
        if room == 3 { score += hp*90; outcome = .won; return }
        if room == 0 {
            if abs(p.y-271)<47 && p.x<85 { enter(1,at:C18Point(828,272)) }
            else if abs(p.y-271)<47 && p.x>875 { enter(2,at:C18Point(134,272)) }
            else if abs(p.x-480)<55 && p.y<104 && !items.isEmpty { enter(3,at:C18Point(480,426)) }
        } else {
            if p.delta(to:C18Point(480,258)).length<40 && !items.contains(room) {
                tones.add(room == 1 ? 880 : 1046, 0.20, 0.16, 0)
                items.insert(room); score += 100; bombs += 1; hp = min(8,hp+2)
            }
            if (room == 1 && p.x>875 || room == 2 && p.x<85) && abs(p.y-271)<47 {
                enter(0,at:C18Point(room == 1 ? 127 : 833,271))
            }
        }
    }
    func draw(_ c: Canvas) {
        let walls: [UInt32] = [0x634339,0x49485b,0x475849,0x6e3440]
        c.rect(0,0,960,540,0x201c22); c.rect(50,70,860,421,walls[room]); c.rect(68,90,824,377,0x443635)
        for i in 0..<65 { let x = 78.0+Double((i*157+room*31)%800), y = 107.0+Double((i*71)%350)
            c.line(x,y,x+9,y+2,2,0x594644); c.rect(x+4,y+5,4,2,0x302629)
        }
        func door(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ open: Bool) {
            c18Panel(c,x,y,w,h,open ? 0xd3ae6e : 0x7c6562,open ? 0x191922 : 0x44363b)
            if !open { c.line(x+4,y+4,x+w-4,y+h-4,3,0xa37b6e) }
        }
        if room == 0 || room == 2 { door(50,239,30,62,foes.isEmpty) }
        if room == 0 || room == 1 { door(880,239,30,62,foes.isEmpty) }
        if room == 0 { door(438,69,84,28,foes.isEmpty && !items.isEmpty) }
        if (room == 1 || room == 2) && foes.isEmpty && !items.contains(room) {
            c.circle(480,265,24,0x776650); c.circle(480,250,13,room == 1 ? 0x9ce6ef : 0xe3b75f); c.circle(476,245,4,0xffffff)
        }
        for e in foes {
            let boss = e.kind == 3, radius = boss ? 33.0 : 15.0
            let palette: [UInt32] = [0xcc8274,0xd6a4bc,0x90a886,0xd27583]
            c.circle(e.p.x,e.p.y+7,radius,0x34252a)
            if e.kind == 1 { c.circle(e.p.x-12,e.p.y-10,9,0xdec5bd); c.circle(e.p.x+11,e.p.y-10,9,0xdec5bd) }
            c.circle(e.p.x,e.p.y,radius,palette[e.kind])
            for side in [-1.0,1.0] { c.circle(e.p.x+side*radius*0.45,e.p.y-2,boss ? 6 : 3.5,0x321d29) }
            c.rect(e.p.x-radius*0.32,e.p.y+5,radius*0.64,boss ? 7 : 3,0x82404b)
            if boss { c18Bar(c,e.p.x-37,e.p.y-46,74,Double(e.hp)/Double(22+tier*5),0xf19386) }
        }
        if shield%14 < 8 || shield == 0 {
            c.circle(p.x,p.y+9,10,0xc3a3a3); c.circle(p.x,p.y-4,15,0xefb6a0)
            for d in [-1.0,1.0] { c.circle(p.x+d*6,p.y-5,3,0x33252e); c.rect(p.x+d*6-1,p.y-1,3,7,0x80d7eb) }
        }
        for b in drops { c.circle(b.p.x,b.p.y,b.enemy ? 6 : 5,b.enemy ? 0xec7772 : 0x9fe6ef); c.circle(b.p.x-1,b.p.y-2,2,0xffffff) }
        if blast>0 { c.circle(blastCenter.x,blastCenter.y,160*Double(29-blast)/28,0xffdc93,Double(blast)/60) }
        c.text(["蓄水地窖","左翼 · 泪泉","右翼 · 灰烬","北翼 · 血室"][room],50,18,24,0xf3dfbc)
        c.text("生命 \(hp)     炸弹 \(bombs)     遗物 \(items.count)/2     \(score)",515,24,17,0xf3dfbc)
        let tip = !foes.isEmpty ? "封门中  ·  清除房间内的敌人" : (room == 0 ? "左 / 右为遗物室   ·   持任一遗物可入北门" : "走到中央拾取遗物，再原路返回")
        c.text(tip,66,502,17,0xcbb5ae)
    }
}

private final class C18Vesper: C18SoundGame {
    let tones = C18ToneQueue()
    struct Mob { var p: C18Point; var hp: Int; let form: Int; var stun = 0 }
    struct Crystal { var p: C18Point; let xp: Int }
    struct Spark { let a: C18Point; let b: C18Point; var age: Int }
    let tier: Int
    var p = C18Point(480,279), mobs: [Mob] = [], gems: [Crystal] = [], sparks: [Spark] = []
    var rng: C18RNG, score = 0, outcome = Outcome.playing, tick = 0, life = 6, immunity = 0, xp = 0, rank = 1
    var wand = 1, knives = 0, bell = 0, choosing = false, choice = 0, swing = 0, chime = 0
    var bossEntered = false
    var deadline: Int { 4800 + tier*900 }
    init(_ n: Int) { tier = max(1,min(3,n)); rng = C18RNG(seed:UInt64(tier+111)); gems = [Crystal(p:C18Point(408,207),xp:3)] }
    var stateKey: String { "\(Int(p.x))|\(Int(p.y))|\(life)|\(xp)|\(rank)|\(wand),\(knives),\(bell)|\(score)|\(mobs.map{$0.hp})" }
    func spawn(_ form: Int) {
        let a = Double(rng.grab(360))*Double.pi/180
        let v = C18Point(cos(a),sin(a))
        let point = p.advanced(v,345).confined(36,924,80,478)
        if point.delta(to:p).length < 150 {
            mobs.append(Mob(p:C18Point(p.x<480 ? 928 : 32,Double(100+rng.grab(360))),hp:form == 3 ? 42+tier*8 : form+1,form:form))
        } else { mobs.append(Mob(p:point,hp:form == 3 ? 42+tier*8 : form+1,form:form)) }
    }
    func step(_ f: InputFrame) {
        if choosing {
            if f.pressed.contains(.left) { choice=(choice+2)%3 }; if f.pressed.contains(.right) { choice=(choice+1)%3 }
            let clicked = f.pressed.contains(.click) && f.y>=236 && f.y<=318 && f.x>=150 && f.x<810
            if clicked { choice=min(2,Int((f.x-150)/220)) }
            if f.pressed.contains(.action) || clicked {
                switch choice { case 0: wand += 1; case 1: knives += 1; default: bell += 1 }
                tones.add([587,784,1047][choice], 0.15, 0.14, 0)
                choosing=false; life=min(8,life+1)
            }; return
        }
        tick += 1; immunity=max(0,immunity-1); swing=max(0,swing-1); chime=max(0,chime-1)
        p=p.advanced(c18Stick(f),1.58).confined(40,920,83,474)
        let interval = max(30,100-tier*8-tick/170)
        if tick%interval == 1 && mobs.count<80 { spawn(tick>deadline/2 && tick%3==0 ? 2 : (tick/interval)%2) }
        if tick>=deadline && !bossEntered { bossEntered=true; spawn(3) }
        if tick%max(20,76-8*wand) == 1 {
            let nearest = mobs.indices.sorted{ mobs[$0].p.delta(to:p).length < mobs[$1].p.delta(to:p).length }
            if let first = nearest.first, mobs[first].p.delta(to:p).length < 300 { tones.add(659, 0.065, 0.10, 2) }
            for i in nearest.prefix(min(3,1+wand/3)) where mobs[i].p.delta(to:p).length<300 {
                mobs[i].hp -= 1+wand/2; mobs[i].stun=9; sparks.append(Spark(a:p,b:mobs[i].p,age:13))
            }
        }
        if knives>0 && tick%max(36,95-7*knives) == 0 {
            swing=26; tones.add(148, 0.06, 0.10, 3)
            for i in mobs.indices where mobs[i].p.delta(to:p).length < 72+Double(knives*7) {
                mobs[i].hp -= 1+knives; mobs[i].p=mobs[i].p.advanced(p.delta(to:mobs[i].p).unit,22)
            }
        }
        if bell>0 && tick%max(80,240-18*bell)==0 {
            chime=36; tones.add(392, 0.28, 0.15, 0)
            let radius = Double(110+bell*20+(knives>1 ? 40 : 0))
            for i in mobs.indices where mobs[i].p.delta(to:p).length < radius { mobs[i].hp -= bell+1; mobs[i].stun=50 }
        }
        for i in mobs.indices {
            var m=mobs[i]; if m.hp<=0 { continue }
            let dir=m.p.delta(to:p).unit
            if m.stun>0 { m.stun -= 1 }
            else { m.p=m.p.advanced(dir,[0.61,0.81,0.43,0.97][m.form]+Double(tier)*0.03) }
            if m.p.delta(to:p).length < (m.form==3 ? 31 : 18) && immunity==0 {
                life -= m.form==3 ? 2 : 1; immunity=95; m.p=m.p.advanced(dir,-33)
                if life<=0 { outcome = .lost }
            }
            mobs[i]=m
        }
        for m in mobs where m.hp<=0 {
            score += (m.form+1)*10; gems.append(Crystal(p:m.p,xp:m.form+1))
            if m.form==3 && outcome == .playing { outcome = .won; score += 500 }
        }
        mobs.removeAll{$0.hp<=0}
        for i in gems.indices {
            let d=gems[i].p.delta(to:p)
            if d.length < Double(55+rank*3) { gems[i].p=gems[i].p.advanced(d.unit,min(3.4,d.length)) }
        }
        xp += gems.filter{$0.p.delta(to:p).length<15}.reduce(0){$0+$1.xp}
        gems.removeAll{$0.p.delta(to:p).length<15}
        if xp>=rank+2 { tones.add(932, 0.21, 0.16, 2); xp -= rank+2; rank += 1; choosing=true; choice=0 }
        for i in sparks.indices { sparks[i].age -= 1 }; sparks.removeAll{$0.age<=0}
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x101b27); c.rect(25,69,910,425,0x263e39)
        for row in 0..<7 { for col in 0..<12 {
            let x=Double(42+col*78+(row%2)*16), y=Double(86+row*61)
            if x<918 { c.line(x,y,x+3,y-5,2,0x406153); c.line(x+3,y-1,x+7,y-4,2,0x406153) }
        } }
        for i in 0..<8 { let x=Double(80+i*114), y=Double(126+(i*87)%305)
            c.circle(x,y,10,0x394a4a); c.rect(x-10,y,20,17,0x394a4a); c.line(x,y-5,x,y+8,2,0x23383c); c.line(x-4,y,x+4,y,2,0x23383c)
        }
        for g in gems { c.circle(g.p.x,g.p.y,5,0x74dad2); c.line(g.p.x,g.p.y-7,g.p.x+3,g.p.y,3,0xc3ffe7) }
        for m in mobs {
            let x=m.p.x,y=m.p.y
            switch m.form {
            case 0:
                c.circle(x,y,7,0x8f789a); c.line(x-14,y-5,x-6,y+2,5,0x967c9b); c.line(x+6,y+2,x+14,y-5,5,0x967c9b)
            case 1: c.rect(x-6,y-2,12,15,0x929a8b); c.circle(x,y-6,8,0xcbd3b8); c.rect(x-5,y-8,3,4,0x2a2938); c.rect(x+2,y-8,3,4,0x2a2938)
            case 2: c.circle(x,y+3,15,0x7b6849); c.circle(x,y-8,9,0xa8ae60); c.line(x-12,y,x-21,y-3,5,0x7b6849)
            default: c.circle(x,y,25,0x39233f); c.circle(x,y-10,15,0xe3d2ab); c.rect(x-8,y-12,16,5,0x3e2939); c.line(x+24,y+17,x+24,y-29,4,0xcab794); c.line(x+24,y-29,x+8,y-35,5,0xe5ead8)
            }
        }
        if chime>0 { c.circle(p.x,p.y,Double(37-chime)*Double(110+bell*20+(knives>1 ? 40 : 0))/36,0xf2cc7a,Double(chime)/105) }
        if swing>0 { for i in 0..<5 { let a=Double(i)*1.2566+Double(swing)*0.14
            let v=C18Point(cos(a),sin(a)), u=p.advanced(v,53), w=p.advanced(v,70+Double(knives*7))
            c.line(u.x,u.y,w.x,w.y,4,0xcce9ed)
        } }
        if immunity==0 || immunity%16<9 {
            c.circle(p.x,p.y+4,12,0x7b3648); c.circle(p.x,p.y-6,8,0xe6bc88); c.rect(p.x-8,p.y-13,15,5,0x342932)
            c.line(p.x+8,p.y+8,p.x+17,p.y-13,3,0xe6c276); c.circle(p.x+17,p.y-14,4,0x9cf6e2)
        }
        for s in sparks { c.line(s.a.x,s.a.y,s.b.x,s.b.y,3,0xcbf7df,Double(s.age)/13) }
        c.text("晚祷墓园",28,16,24,0xe1ddb5); c.text("午夜倒计时 \(max(0,(deadline-tick+119)/120))     生命 \(max(0,life))     等级 \(rank)     击破 \(score/10)",395,24,17,0xe1ddb5)
        c18Bar(c,28,53,904,Double(xp)/Double(rank+2),0x67cfc8)
        c.text("月杖 \(wand)     飞刃 \(knives)     圣钟 \(bell)",35,504,17,0xd5ddbf)
        if choosing {
            c18Panel(c,126,172,708,170,0xd4b587,0x232a3c); c.text("升级  ·  选择一件武器",315,183,23,0xffe8ad)
            let heads=["月杖","飞刃","圣钟"], subs=["追踪  ·  连锁","环斩  ·  击退","声波  ·  眩晕"]
            for i in 0..<3 { let x=Double(150+220*i)
                c18Panel(c,x,236,211,82,i==choice ? 0xfad184 : 0x556675,0x27383e)
                c.text(heads[i],x+14,244,21,0xf4e5bd); c.text(subs[i],x+14,278,15,0xc8d7c6)
            }
        }
    }
}

private final class C18Quest: C18SoundGame {
    let tones = C18ToneQueue()
    let tier: Int
    var score=0, outcome=Outcome.playing, hp=42, mp=12, gold=6, xp=0, blade=0, kills=0, cursor=0
    var inTown=true, enemyHP=0, enemyMax=1, enemy=0, turn=0, guardNext=false, cooldown=0, flash=0
    var note="王印失落在龙穴深处。出城沿王道追踪。"
    var rng: C18RNG
    var rank: Int { 1+xp/8 }
    var maxHP: Int { 38+4*rank }
    var maxMP: Int { 10+2*rank }
    var target: Int { 3+tier }
    let names=["蓝史莱姆","石甲兵","夜鸮巫师","赤焰龙王"]
    var stateKey: String { "\(inTown)|\(hp)|\(mp)|\(gold)|\(kills)|\(rank)|\(enemyHP)|\(blade)|\(cursor)|\(turn)" }
    init(_ n:Int) { tier=max(1,min(3,n)); rng=C18RNG(seed:UInt64(tier*17)) }
    func encounter() {
        tones.add(196, 0.18, 0.15, 1)
        inTown=false; enemy = kills>=target ? 3 : kills%3
        enemyMax = (enemy==3 ? 40+5*tier : [13,19,15][enemy]+kills*2+tier)
        enemyHP=enemyMax; cursor=0; turn=0; guardNext=false
        note=names[enemy]+" 出现了！"; cooldown=13
    }
    func step(_ f:InputFrame) {
        cooldown=max(0,cooldown-1); flash=max(0,flash-1)
        guard cooldown==0 else { return }
        if f.pressed.contains(.up) || f.pressed.contains(.left) { cursor=(cursor+3)%4 }
        if f.pressed.contains(.down) || f.pressed.contains(.right) { cursor=(cursor+1)%4 }
        let click = f.pressed.contains(.click) && f.x>=602 && f.x<925 && f.y>=292 && f.y<476
        if click { cursor=Int((f.y-292)/46) }
        guard f.pressed.contains(.action) || click else { return }
        cooldown=16
        if inTown {
            switch cursor {
            case 0: encounter()
            case 1:
                if gold>=3 { tones.add(523, 0.22, 0.13, 0); gold -= 3; hp=maxHP; mp=maxMP; note="旅店灯火正暖。体力、法力全部恢复。" }
                else { hp=min(maxHP,hp+6); mp=min(maxMP,mp+2); note="村民送来热汤。体力 +6，法力 +2。" }
            case 2:
                let cost=8+blade*5
                if gold>=cost { gold -= cost; blade += 1; note="锻造成功。永久提升普通攻击。" }
                else { note="铁匠需要 \(cost) 枚金币。" }
            default: note="青焰可穿透石甲。敌人蓄力时防御，能恢复法力。"
            }; return
        }
        var damage=0, log="", blocking=false
        switch cursor {
        case 0:
            damage=max(1,5+rank+blade*3+rng.grab(3)-(enemy==1 ? 3 : 0)); log="斩击造成 \(damage) 点伤害。"
        case 1:
            guard mp>=3 else { note="法力不足。防御或回旅店补充。"; return }
            mp -= 3; damage=9+rank*2+(enemy==1 ? 5 : 0); log="青焰造成 \(damage) 点伤害。"
        case 2:
            guard mp>=3 else { note="回复咒需要 3 点法力。"; return }
            mp -= 3; hp=min(maxHP,hp+15+rank); log="回复咒治愈伤口。"
        default: blocking=true; mp=min(maxMP,mp+2); log="举盾，法力 +2。"
        }
        tones.add([196,698,880,294][cursor], cursor == 0 ? 0.08 : 0.16, 0.16, cursor == 0 ? 3 : 2)
        enemyHP=max(0,enemyHP-damage); flash=damage>0 ? 18 : 0
        if enemyHP==0 {
            let bounty=5+enemy*2; score+=bounty*10; gold+=bounty; kills+=1
            let before=rank; xp+=4+enemy*2
            if rank>before { hp=min(maxHP,hp+12); mp=min(maxMP,mp+4) }
            tones.add(784, 0.20, 0.17, 1)
            if enemy==3 { outcome = .won; return }
            inTown=true; cursor=0; note="击败 \(names[enemy])，金币 +\(bounty)。已返回营地。"; return
        }
        turn+=1
        if turn%3==2 && !guardNext { guardNext=true; note=log+" 对手正在蓄力。"; return }
        let base=2+enemy+tier+rng.grab(3)+(guardNext ? 5+enemy : 0)
        let dmg=blocking ? max(1,base/3) : base
        guardNext=false; hp=max(0,hp-dmg); note=log+" 受到 \(dmg) 点伤害。"
        if hp==0 { outcome = .lost }
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x162131); c18Panel(c,29,62,902,213,0xa49c82,0x586f87)
        for i in 0..<22 { let x=Double(32+i*43), y=132.0+25*cos(Double(i)*0.71)
            c.rect(x,y,min(46,896-Double(i*43)),273-y,0x405d6a)
        }
        c.rect(31,226,898,47,0x596745); c.circle(798,109,22,0xe4cc9a)
        if inTown {
            for i in 0..<5 { let x=Double(137+i*128), y=Double(148+i%2*22)
                c.rect(x,y,72,225-y,0xb9ae8a); c.rect(x+29,y+19,12,225-y-18,0x574b48)
                for j in 0..<9 { c.rect(x-8+Double(j)*5,y-Double(j)*3,88-Double(j)*10,4,0x824c48) }
            }
        } else {
            let x=480.0+Double(flash%3)*2,y=184.0
            switch enemy {
            case 0:
                c.circle(x,y+9,36,0x4db0cf); c.circle(x,y-10,20,0x4db0cf); c.line(x,y-36,x-6,y-17,8,0x4db0cf)
                c.circle(x-12,y+4,7,0xfaf8da); c.circle(x+12,y+4,7,0xfaf8da); c.circle(x-11,y+6,3,0x2d4252); c.circle(x+11,y+6,3,0x2d4252); c.line(x-8,y+21,x+8,y+21,3,0x963e56)
            case 1:
                c.rect(x-26,y-12,52,42,0x929c97); c.rect(x-18,y-38,36,28,0xb2b6a9); c.rect(x-13,y-27,26,6,0x423e45)
                for side in [-1.0,1.0] { c.rect(x+side*34-8,y-6,16,35,0x7f8682); c.rect(x+side*15-8,y+30,16,15,0x697878) }
            case 2:
                c.circle(x,y+1,32,0x86678b); c.line(x-25,y+2,x-55,y-22,15,0x796484); c.line(x+25,y+2,x+55,y-22,15,0x796484)
                for side in [-1.0,1.0] { c.circle(x+side*12,y-9,10,0xe5cb93); c.circle(x+side*12,y-8,5,0x423546) }
            default:
                c.circle(x,y+4,34,0xad504b); c.circle(x+27,y-23,21,0xc66551); c.rect(x+37,y-24,30,12,0xda8962)
                c.line(x-15,y-8,x-53,y-45,15,0xa74149); c.line(x-53,y-45,x-70,y-10,7,0x943e45); c.line(x-20,y+17,x-76,y+24,13,0xb6584d)
                c.circle(x+34,y-30,4,0xffe68f)
            }
            c18Bar(c,405,248,150,Double(enemyHP)/Double(enemyMax),0xe99c77)
            if guardNext { c.text("蓄力",548,139,18,0xffdf92) }
        }
        c.text(inTown ? "王道纪行  /  城下町" : "王道纪行  /  "+names[enemy],31,15,25,0xffe9be)
        c.text("道路 \(min(kills,target))/\(target)     等级 \(rank)     金币 \(gold)",579,24,17,0xe9d6b4)
        c18Panel(c,29,289,556,193,0xc0b7a1,0x202c40); c.text("勇者",51,305,22,0xf2d6a6)
        c.text("体力 \(hp)/\(maxHP)       法力 \(mp)/\(maxMP)       锻造 +\(blade)",52,348,18,0xeae6cd)
        c18Bar(c,53,388,230,Double(hp)/Double(maxHP),0x90c198); c18Bar(c,312,388,230,Double(mp)/Double(maxMP),0x7db4dc)
        c.text("下一站   " + (kills>=target ? names[3] : names[kills%3]),53,426,17,0xe5d9bc)
        let actions=inTown ? ["出城冒险","旅店   3 金","锻造   \(8+blade*5) 金","打听传闻"] : ["攻击","青焰   3 MP","回复   3 MP","防御   +2 MP"]
        for i in actions.indices { let y=292.0+Double(i)*46
            c18Panel(c,602,y,323,42,i==cursor ? 0xe3c38f : 0x647381,i==cursor ? 0x514738 : 0x233046)
            c.text((i==cursor ? "▶  " : "    ")+actions[i],619,y+8,19,0xffe8be)
        }; c.text(note,35,499,18,0xded6b9)
    }
}

private final class C18League: C18SoundGame {
    let tones = C18ToneQueue()
    struct Pet {
        let id: Int; var hp: Int; var pp: Int
        var maxHP: Int { [29,28,31,38,36,41][id] }
        var element: Int { id%3 }
        init(_ id:Int) { self.id=id; hp=[29,28,31,38,36,41][id]; pp=8 }
    }
    let tier: Int
    let names=["小火龙","杰尼龟","妙蛙种子","火恐龙","卡咪龟","妙蛙草"]
    let elements=["火","水","草"], moves=["火花","水枪","藤鞭"]
    var party:[Pet], rival:Pet, rng:C18RNG, lead=0, cursor=0, score=0, outcome=Outcome.playing
    var caught=0, wins=0, balls=5, mode=0, cooldown=0, turn=0, bossWins=0
    var log="草丛里有动静。先派队首上阵。"
    var boss=false
    init(_ n:Int) {
        let t=max(1,min(3,n)); tier=t; party=[Pet((t-1)%3)]; rival=Pet(t%3); rng=C18RNG(seed:UInt64(707+t))
    }
    var stateKey:String { "\(mode)/\(party.map{$0.id})/\(party.map{$0.hp})/\(party.map{$0.pp})/\(lead)/\(rival.id)/\(rival.hp)/\(balls)/\(wins)/\(bossWins)/\(cursor)/\(turn)" }
    func factor(_ a:Int,_ d:Int)->Int { a==d ? 1 : ((a+2)%3==d ? 3 : 1) }
    func nextStandingPartner() -> Int? {
        for offset in 1..<party.count {
            let index = (lead + offset) % party.count
            if party[index].hp > 0 { return index }
        }
        return nil
    }
    @discardableResult
    func ensureStandingLead() -> Bool {
        if party[lead].hp > 0 { return true }
        guard let next = nextStandingPartner() else {
            outcome = .lost
            log = "队伍已全员失去战斗力。"
            return false
        }
        lead = next
        log = "队首失去战斗力，" + names[party[next].id] + " 上场。"
        return true
    }
    func sendOut(_ id:Int,_ gym:Bool) {
        guard ensureStandingLead() else { return }
        tones.add(gym ? 440 : 330, 0.10, 0.14, 1); rival=Pet(id); boss=gym; mode=1; cursor=0; turn=0; log=(gym ? "馆主派出" : "草丛出现")+" \(names[id])！" }
    func finish(_ captured:Bool) {
        score += captured ? 95 : (boss ? 180 : 55)
        tones.add(captured ? 988 : 740, 0.19, 0.17, 2)
        if captured { party.append(Pet(rival.id)); caught+=1 }
        wins+=1; balls=min(12,balls+1)
        if boss { bossWins+=1; if bossWins==tier { outcome = .won; return } }
        mode=0; cursor=0; log=captured ? "捕获成功！新伙伴加入队伍。" : "赢得对战！到中心恢复，或向馆主挑战。"
    }
    func step(_ f:InputFrame) {
        guard outcome == .playing, ensureStandingLead() else { return }
        cooldown=max(0,cooldown-1); guard cooldown==0 else { return }
        if f.pressed.contains(.up) || f.pressed.contains(.left) { cursor=(cursor+3)%4 }
        if f.pressed.contains(.down) || f.pressed.contains(.right) { cursor=(cursor+1)%4 }
        let clicked=f.pressed.contains(.click) && f.x>=541 && f.x<927 && f.y>=320 && f.y<496
        if clicked { cursor=Int((f.y-320)/44) }
        guard clicked || f.pressed.contains(.action) else { return }; cooldown=16
        if mode==0 {
            switch cursor {
            case 0: sendOut((tier+wins)%3,false)
            case 1: sendOut(3+(tier+bossWins)%3,true)
            case 2:
                for i in party.indices { party[i].hp=party[i].maxHP; party[i].pp=8 }; balls=max(balls,5); log="精灵中心恢复全队状态，补齐精灵球。"
            default:
                if let next = nextStandingPartner() {
                    lead = next; log = "现在由 \(names[party[next].id]) 领队。"
                } else { log = "没有其他体力充足的伙伴可领队。" }
            }; return
        }
        var caption=""
        switch cursor {
        case 0: tones.add(165, 0.07, 0.13, 3); let d=6+rng.grab(4); rival.hp=max(0,rival.hp-d); caption="撞击 −\(d)"
        case 1:
            guard party[lead].pp>0 else { log="招式 PP 耗尽。使用撞击或更换队友。"; return }
            tones.add([523,659,784][party[lead].element], 0.14, 0.14, 2)
            party[lead].pp-=1; let mult=factor(party[lead].element,rival.element)
            let d=mult==3 ? 13+rng.grab(3) : (rival.element==party[lead].element ? 5 : 7)+rng.grab(3)
            rival.hp=max(0,rival.hp-d); caption=moves[party[lead].element]+" −\(d)"+(mult==3 ? "，效果绝佳" : "")
        case 2:
            guard let next = nextStandingPartner() else { log="没有其他可上场的伙伴。"; return }
            lead=next; caption="换上 "+names[party[lead].id]
        default:
            if boss { log="馆主的宝可梦已有训练师，无法捕获。"; return }
            if balls<=0 || party.count>=6 { log="球袋空了或队伍已满。"; return }
            tones.add(622, 0.09, 0.12, 1); balls-=1
            if rival.hp*3<=rival.maxHP || rng.grab(100)<65-55*rival.hp/rival.maxHP { finish(true); return }
            caption="精灵球摇了两下，被挣脱了"
        }
        if rival.hp==0 { finish(false); return }
        turn+=1; let elemental=turn%3==0
        let d=3+rng.grab(3)+(boss ? tier : 0)+(elemental ? factor(rival.element,party[lead].element)+1 : 0)
        party[lead].hp=max(0,party[lead].hp-d); log=caption+"。对方"+(elemental ? moves[rival.element] : "撞击")+" −\(d)。"
        ensureStandingLead()
    }
    func pet(_ c:Canvas,_ pet:Pet,_ x:Double,_ y:Double,_ s:Double,_ flip:Double) {
        let palette:[UInt32]=[0xdb8c61,0x86b4c1,0x7fb69a,0xc6715d,0x7295bb,0x6aa498]
        let color=palette[pet.id]; func dot(_ dx:Double,_ dy:Double,_ radius:Double,_ ink:UInt32) { c.circle(x+flip*dx*s,y+dy*s,radius*s,ink) }
        func stroke(_ dx:Double,_ dy:Double,_ ex:Double,_ ey:Double,_ w:Double,_ ink:UInt32) { c.line(x+flip*dx*s,y+dy*s,x+flip*ex*s,y+ey*s,w*s,ink) }
        dot(-6,4,20,color); dot(10,-11,17,color); dot(-17,22,8,color); dot(10,22,7,color)
        switch pet.element {
        case 0: stroke(-12,13,-36,1,10,color); dot(-37,-4,8,0xe57d55); dot(-37,-6,4,0xf6d17e); dot(-4,11,10,0xf5cd92)
        case 1: dot(-13,4,17,0x875f4a); dot(-14,3,12,0xd9b575); stroke(-20,3,-4,3,2,0x9e795b); dot(-31,14,8,color)
        default: dot(-16,-9,15,0x477958); stroke(-16,-19,-27,-30,7,0x59945f); stroke(-14,-18,-6,-33,6,0x71ad64); dot(14,-29,5,color)
        }
        if pet.id>=3 { stroke(7,-24,5,-33,5,color); stroke(14,-23,18,-31,4,color) }
        dot(17,-14,3.6,0x263f42); dot(18,-15,1.1,0xffffff); stroke(18,-3,25,-4,2,0x694e4c)
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0xdadfc3); c18Panel(c,25,62,910,237,0x596b59,0xc6d5b3)
        for i in 0..<43 { let x=Double(41+(i*83)%865),y=Double(111+(i*39)%167)
            c.line(x,y,x+3,y-4,2,0xb6c6a3); c.line(x+3,y,x+7,y-3,2,0xb6c6a3)
        }
        c.text(mode==0 ? "关都地区  /  路口" : (boss ? "道馆对战" : "野生遭遇"),28,16,25,0x314d47)
        c.text("队伍 \(party.count)/6      精灵球 \(balls)      徽章 \(bossWins)/\(tier)",550,24,17,0x314d47)
        pet(c,party[lead],265,223,1.75,1)
        if mode==1 {
            pet(c,rival,686,154,1.44,-1); c.text(names[rival.id]+"  ·  "+elements[rival.element],514,86,18,0x314b43)
            c18Bar(c,514,115,108,Double(rival.hp)/Double(rival.maxHP),0x6caa78)
        } else {
            c.rect(644,134,92,58,0xe4dfbb); c.rect(638,130,104,13,0xbc765e); c.rect(677,161,25,31,0x627c72)
            c.circle(692,130,13,0xf4e9ce); c.rect(683,128,18,4,0xb16c60); c.rect(690,121,4,18,0xb16c60)
        }
        c18Panel(c,25,317,502,180,0x596b59,0xf1eed8)
        let a=party[lead]; c.text(names[a.id]+"   /   "+elements[a.element],45,332,24,0x314b43)
        c.text("HP  \(a.hp) / \(a.maxHP)       PP  \(a.pp) / 8",47,383,19,0x344f4b)
        c18Bar(c,47,420,292,Double(a.hp)/Double(a.maxHP),0x70a77a); c.text("火克草    草克水    水克火",47,453,17,0x556857)
        let menu=mode==0 ? ["草丛调查","挑战馆主","精灵中心","切换队首"] : ["撞击",moves[a.element]+"   PP \(a.pp)","交换伙伴","投精灵球"]
        for i in menu.indices { let y=320.0+44*Double(i)
            c18Panel(c,541,y,386,40,i==cursor ? 0x4d695e : 0xa3ad91,i==cursor ? 0xb6cdb0 : 0xe7e8ce)
            c.text((i==cursor ? "▶   " : "     ")+menu[i],559,y+6,19,0x30493f)
        }
        c.text(log,33,508,17,0x314b43)
    }
}
