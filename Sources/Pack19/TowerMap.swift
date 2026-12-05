import Foundation
import OldGamesArcadeCore

private struct RadarPoint {
    var x, y: Double
    func distance(_ other: Self) -> Double { hypot(x-other.x,y-other.y) }
    func toward(_ other: Self, _ d: Double) -> Self {
        let n=max(0.001,distance(other)), step=min(1,d/n)
        return Self(x:x+(other.x-x)*step,y:y+(other.y-y)*step)
    }
}

final class TowerMap: ArcadeGame, ArcadeAudioSource {
    private var notes: [ArcadeTone] = []
    func drainAudioEvents() -> [ArcadeTone] {
        defer { notes.removeAll(keepingCapacity: true) }
        return notes
    }
    private func tone(_ hz: Double, _ voice: Int = 0) {
        if notes.count < 8 { notes.append(ArcadeTone(hz, 0.09, 0.16, voice)) }
    }

    private typealias P=RadarPoint
    private struct Craft {
        var number, type: Int
        var p: P
        var angle: Double
        var route: [P] = []
        var landing = false
        var trail: [P] = []
    }
    private let level: Int
    private let inks: [UInt32]=[0xfdf1da,0xffbd65,0x8be7df]
    private var fleet: [Craft]=[]
    private var selected: Int?, dragging=false
    private var cursor=P(x:102,y:155), padActive=false
    private var tick=0, landed=0, next=1, closeCalls=0
    private var lastPos=P(x:0,y:0)
    private var notice="按住航班画线到同色进场圈；航班之间保持间距。"
    private var incident: P?
    var outcome = Outcome.playing
    var score: Int { landed*100 }
    var stateKey: String {
        fleet.map { "\($0.number):\(Int($0.p.x)),\(Int($0.p.y)):\($0.route.count):\($0.route.last.map { Int($0.x) } ?? -1):\($0.landing)" }.joined(separator:"|")+";\(landed);\(outcome.rawValue)"
    }
    init(_ raw: Int) {level=min(3,max(1,raw));reset()}
    private var target: Int { 5+level*2 }
    private func gate(_ k: Int) -> P {
        switch k {
        case 0: return P(x:352,y:183+Double(level-1)*13)
        case 1: return P(x:714-Double(level-1)*24,y:351)
        default: return P(x:228,y:366)
        }
    }
    private func stripEnd(_ k: Int) -> P {
        let p=gate(k)
        switch k {
        case 0: return P(x:p.x+143,y:p.y+62)
        case 1: return P(x:p.x-134,y:p.y+50)
        default: return P(x:p.x+5,y:p.y+20)
        }
    }
    private func reset() {
        fleet=[Craft(number:1,type:0,p:P(x:102,y:155),angle:0.14),
               Craft(number:2,type:1,p:P(x:865,y:335),angle:3.0)]
        if level==3 {fleet.append(Craft(number:3,type:2,p:P(x:116,y:430),angle:-0.6))}
        cursor=P(x:102,y:155);padActive=false;next=fleet.count+1;tick=0;landed=0;incident=nil;closeCalls=0;dragging=false
        selected=nil;outcome = .playing;notice="将航班领到同标号进场圈。灰白 A / 琥珀 B / 蓝绿 H。"
    }
    private func appendPoint(_ point: P, to j: Int) {
        guard !fleet[j].landing, fleet[j].route.count<96 else {return}
        let entry=gate(fleet[j].type)
        if let last=fleet[j].route.last, last.distance(entry)<1 { return }
        let snapped=point.distance(entry)<32 ? entry : point
        if (fleet[j].route.last ?? fleet[j].p).distance(snapped)>8 { fleet[j].route.append(snapped) }
    }
    private func input(_ i: InputFrame) {
        if i.pressed.contains(.alt) || i.pressed.contains(.secondary),
           let j=fleet.firstIndex(where:{$0.number==selected && !$0.landing}) {
            fleet[j].route.removeAll(); dragging=false; notice="航线已取消，可重新画线。"
        }
        guard i.x.isFinite && i.y.isFinite else {return}
        let p=P(x:max(18,min(942,i.x)),y:max(79,min(464,i.y)))
        if i.pressed.contains(.click) {
            if let j=fleet.indices.filter({!fleet[$0].landing}).min(by:{fleet[$0].p.distance(p)<fleet[$1].p.distance(p)}),
               fleet[j].p.distance(p)<29 {
                selected=fleet[j].number;fleet[j].route.removeAll();tone(471)
                dragging=true;lastPos=p
            } else if let j=fleet.firstIndex(where:{$0.number==selected && !$0.landing}) {
                appendPoint(p,to:j); dragging=true;lastPos=p
            }
        }
        if dragging && i.held.contains(.click),p.distance(lastPos)>11,
           let j=fleet.firstIndex(where:{$0.number==selected && !$0.landing}) {
            appendPoint(p,to:j);lastPos=p
        }
        if dragging && !i.held.contains(.click) && !i.pressed.contains(.click) {
            dragging=false
        }
    }
    private func spawn() {
        let gates=[P(x:38,y:124),P(x:924,y:270),P(x:670,y:87),P(x:100,y:453),
                   P(x:924,y:132),P(x:422,y:461)]
        for n in 0..<gates.count {
            let p=gates[(next*5+level+n)%gates.count]
            if fleet.allSatisfy({$0.p.distance(p)>135}) {
                let type=(next+level)%((level==1 && next<5) ? 2:3)
                let a=atan2(255-p.y,475-p.x)
                fleet.append(Craft(number:next,type:type,p:p,angle:a))
                next+=1;return
            }
        }
    }
    func step(_ i: InputFrame) {
        if outcome != .playing {
            if i.pressed.contains(.click) || i.pressed.contains(.action) {reset()};return
        }
        tick+=1
        var effective=i
        if i.pressed.contains(.click) || i.held.contains(.click) {
            padActive=false
            cursor=P(x:i.x.isFinite ? i.x : 480, y:i.y.isFinite ? i.y : 270)
        } else {
            let dx=(i.held.contains(.right) ? 1.0 : 0.0)-(i.held.contains(.left) ? 1.0 : 0.0)
            let dy=(i.held.contains(.down) ? 1.0 : 0.0)-(i.held.contains(.up) ? 1.0 : 0.0)
            if dx != 0 || dy != 0 || i.pressed.contains(.action) {padActive=true}
            if padActive {
                cursor=P(x:min(942,max(18,cursor.x+2.1*dx)),y:min(464,max(79,cursor.y+2.1*dy)))
                effective.x=cursor.x; effective.y=cursor.y
                if i.pressed.contains(.action) {effective.pressed.insert(.click)}
                if i.held.contains(.action) {effective.held.insert(.click)}
            }
        }
        input(effective)
        if tick%(990-level*150)==0 && fleet.count<4+level && next<=target {spawn()}
        var finished=Set<Int>()
        for j in fleet.indices {
            var a=fleet[j]
            let speed=[0.87,0.69,0.50][a.type]*(1.0+Double(level-1)*0.08)
            if let p=a.route.first {
                let old=a.p; a.p=a.p.toward(p,speed);a.angle=atan2(p.y-old.y,p.x-old.x)
                if a.p.distance(p)<1.1 {a.route.removeFirst()}
            } else if !a.landing {
                let ahead=P(x:a.p.x+cos(a.angle)*67,y:a.p.y+sin(a.angle)*67)
                if ahead.x<34 || ahead.x>926 || ahead.y<90 || ahead.y>451 {
                    let inward=atan2(264-a.p.y,477-a.p.x)
                    let err=atan2(sin(inward-a.angle),cos(inward-a.angle))
                    a.angle+=max(-0.042,min(0.042,err))
                }
                a.p.x=min(942,max(18,a.p.x+cos(a.angle)*speed))
                a.p.y=min(463,max(80,a.p.y+sin(a.angle)*speed))
            }
            if a.landing && a.route.isEmpty {finished.insert(a.number);landed+=1}
            else if !a.landing && a.p.distance(gate(a.type))<16 && a.route.isEmpty {
                tone(784, 1);a.landing=true;a.route=[stripEnd(a.type)];notice="航班 \(a.number) 已接地，正在滑行。"
            }
            if tick%9==0 {a.trail.append(a.p);if a.trail.count>10 {a.trail.removeFirst()}}
            fleet[j]=a
        }
        fleet.removeAll{finished.contains($0.number)}
        if let s=selected,finished.contains(s) {selected=nil}
        closeCalls=0
        for j in fleet.indices {
            for k in fleet.indices where k>j {
                let a=fleet[j],b=fleet[k], separation=a.p.distance(b.p)
                if separation<55 {closeCalls+=1}
                if separation<19 {
                    incident=P(x:(a.p.x+b.p.x)/2,y:(a.p.y+b.p.y)/2);outcome = .lost;tone(116, 3);return
                }
            }
        }
        if landed>=target {outcome = .won}
    }
    private func craftArt(_ c: Canvas,_ a: Craft) {
        let p=a.p, cs=cos(a.angle),sn=sin(a.angle), ink=inks[a.type]
        func pt(_ x: Double,_ y: Double) -> P {P(x:p.x+cs*x-sn*y,y:p.y+sn*x+cs*y)}
        func stroke(_ x: Double,_ y: Double,_ u: Double,_ v: Double,_ w: Double) {
            let s=pt(x,y),e=pt(u,v);c.line(s.x,s.y,e.x,e.y,w,ink)
        }
        if a.type==2 {
            stroke(-12,0,8,0,5);stroke(1,0,8,0,10)
            let phase=Double(tick%32)/32*Double.pi
            c.line(p.x-cos(phase)*16,p.y-sin(phase)*16,p.x+cos(phase)*16,p.y+sin(phase)*16,2,ink)
            stroke(-11,-4,-11,4,2)
        } else {
            stroke(-13,0,12,0,a.type==0 ? 5:6); stroke(-4,-13,3,0,4);stroke(3,0,-4,13,4)
            stroke(-12,-5,-9,0,3);stroke(-9,0,-12,5,3)
            if a.type==1 {stroke(5,-10,5,10,2)}
        }
        c.text("\(["A","B","H"][a.type])\(a.number)",min(918,p.x+14),p.y-20,13,ink)
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x192d36)
        c.text("进近管制   /   SECTOR 0\(level)",24,16,26,0xe8f0d8)
        c.text("已落地  \(landed) / \(target)     空域内  \(fleet.count)",571,20,21,0xb1dec8)
        c.rect(10,65,940,410,0x294e50)
        for j in 1..<25 {let x=Double(j)*38;c.line(x,65,x,474,0.7,0x688579,0.38)}
        for j in 2..<13 {let y=Double(j)*38;c.line(11,y,949,y,0.7,0x688579,0.38)}
        for j in 0..<23 {
            let x=Double(28+j*42), y=Double(288+Int(48*sin(Double(j)*0.38)))
            c.line(x,y,x+42,Double(288+Int(48*sin(Double(j+1)*0.38))),16,0x3b6671)
        }
        for k in 0..<3 {
            let g=gate(k), end=stripEnd(k),ink=inks[k]
            c.line(g.x,g.y,end.x,end.y,k==2 ? 28:20,0x687b73)
            for n in 0..<7 {
                let f=Double(n)/7, h=f+0.075
                c.line(g.x+(end.x-g.x)*f,g.y+(end.y-g.y)*f,g.x+(end.x-g.x)*h,g.y+(end.y-g.y)*h,2,0xeee8c6)
            }
            c.circle(g.x,g.y,20,ink);c.circle(g.x,g.y,16,0x344e50)
            c.text(["A","B","H"][k],g.x-7,g.y-12,19,ink)
        }
        for a in fleet {
            let ink=inks[a.type]; var prev=a.p
            for w in a.route {c.line(prev.x,prev.y,w.x,w.y,2,ink,0.65);prev=w}
            for (n,p) in a.trail.enumerated() {c.circle(p.x,p.y,2,ink,0.1+Double(n)*0.042)}
            if selected==a.number {c.circle(a.p.x,a.p.y,24,ink,0.19)}
            craftArt(c,a)
        }
        if padActive {
            c.line(cursor.x-8,cursor.y,cursor.x+8,cursor.y,2,0xffdc91)
            c.line(cursor.x,cursor.y-8,cursor.x,cursor.y+8,2,0xffdc91)
        }
        if let p=incident {c.circle(p.x,p.y,27,0xfa7769,0.65)}
        c.text(closeCalls>0 && outcome == .playing ? "间隔警告！重画航线以避开其他航班。" : notice,24,491,18,closeCalls>0 ? 0xffae85:0xc5e3c8)
        if outcome != .playing {
            c.rect(258,197,445,101,0x152c36,0.95)
            c.text(outcome == .won ? "本班次全部安全到达" : "空域事故 · 停止放行",316,209,28,0xffdd91)
            c.text("按 R 键重新接管塔台",345,259,18,0xc2e1de)
        }
    }
}
