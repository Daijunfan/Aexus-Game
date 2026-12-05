import Foundation
import OldGamesArcadeCore

let cartridge15 = Cartridge("pack08-15","画格子","Amidar","迷宫街机",
    "方向键沿导轨上色，每个矩形的四边刷满便会填色。主键让追兵跳起以穿过它们；每完成三格补一次跳跃。四角填满可反追。",
    make:{ PaintCircuit($0) },demo:{ t in
        let d:Button=t<36 ? .right : (t<60 ? .down : (t<96 ? .left : .up))
        return InputFrame(held:[d],pressed:t==64 ? [.action] : [])
    })

private struct PaintPanel {
    let x1:Int,y1:Int,x2:Int,y2:Int
    let rim:Set<Int>
}
private final class PaintCircuit: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    let level:Int
    let left=1,top=1,right=15,bottom=9
    var rail=Set<MazeCell>(), ink=Set<Int>(), panels=[PaintPanel](), complete=Set<Int>(), corners=Set<Int>()
    var roller=MazePiece(MazeCell(1,1)), guards=[MazePiece]()
    var jumps=3,leap=0,scare=0,lives=3,grace=140,score=0
    var outcome=Outcome.playing
    init(_ n:Int){level=min(3,max(n,1));setup()}
    func edge(_ p:MazeCell,_ q:MazeCell)->Int {min(p.code,q.code)*512+max(p.code,q.code)}
    func setup(){
        notes.removeAll(); rail=[];ink=[];panels=[];complete=[];corners=[]
        jumps=3;leap=0;scare=0;lives=3;grace=140;score=0;outcome = .playing
        let columns = level==1 ? [1,4,8,12,15] : (level==2 ? [1,5,7,10,13,15] : [1,3,6,9,11,15])
        let rows = level==1 ? [1,3,6,9] : (level==2 ? [1,4,6,9] : [1,3,5,7,9])
        for y in top...bottom { for x in left...right where rows.contains(y) || columns.contains(x) {rail.insert(MazeCell(x,y))} }
        for j in 0..<(rows.count-1) {for i in 0..<(columns.count-1) {
            let x1=columns[i],x2=columns[i+1],y1=rows[j],y2=rows[j+1]
            var rim=Set<Int>()
            for x in x1..<x2 {for y in [y1,y2] {rim.insert(edge(MazeCell(x,y),MazeCell(x+1,y)))}}
            for y in y1..<y2 {for x in [x1,x2] {rim.insert(edge(MazeCell(x,y),MazeCell(x,y+1)))}}
            if (i==0 || i==columns.count-2) && (j==0 || j==rows.count-2) {corners.insert(panels.count)}
            panels.append(PaintPanel(x1:x1,y1:y1,x2:x2,y2:y2,rim:rim))
        }}
        resetActors()
    }
    func resetActors() {
        roller=MazePiece(MazeCell(left,top)); guards=[MazePiece(MazeCell(right,bottom)),MazePiece(MazeCell(left,bottom))]
        if level>=2 {guards.append(MazePiece(MazeCell(right,top)))}
        if level==3 {guards.append(MazePiece(MazeCell(9,5)))}
    }
    var stateKey:String { "\(roller.pos.code)/\(ink.sorted())/\(complete.sorted())/\(jumps)/\(leap>0)/\(scare>0)/\(lives)/\(guards.map{$0.pos.code})" }
    func step(_ input:InputFrame) {
        guard outcome == .playing else {if input.pressed.contains(.action){setup()};return}
        roller.tick();grace=max(0,grace-1);leap=max(0,leap-1);scare=max(0,scare-1)
        if input.pressed.contains(.action),leap==0,jumps>0 {jumps-=1;leap=115; tone(445,0.13,1)}
        if roller.wait==0,let d=mazeDir(input) {
            let p=roller.pos,q=p.go(d)
            if rail.contains(q){
                roller.move(d,12)
                if ink.insert(edge(p,q)).inserted {
                    score+=5
                    let wasPowered=corners.isSubset(of:complete)
                    for (i,panel) in panels.enumerated() where !complete.contains(i) && panel.rim.isSubset(of:ink) {
                        complete.insert(i);score+=100+panel.rim.count*5; tone(530+Double(complete.count%6)*57,0.14,0)
                        if complete.count%3==0 {jumps=min(4,jumps+1)}
                    }
                    if !wasPowered && corners.isSubset(of:complete) {scare=650}
                    if complete.count==panels.count {outcome = .won; tone(1060,0.35,1); return}
                }
            }
        }
        for i in guards.indices {
            guards[i].tick()
            let p=guards[i].pos
            if guards[i].wait==0 {
                let d:Int?
                if i==0 {
                    if p.x==right && p.y>top {d=3}
                    else if p.y==top && p.x>left {d=2}
                    else if p.x==left && p.y<bottom {d=1}
                    else {d=0}
                } else if scare>0 {
                    d=(0..<4).filter{rail.contains(p.go($0))}.max{p.go($0).distance(roller.pos)<p.go($1).distance(roller.pos)}
                } else {
                    let ahead=roller.pos.go(roller.face)
                    let target=i==2 && rail.contains(ahead) ? ahead : roller.pos
                    d=mazePursue(p,target,i){_,q in self.rail.contains(q)}
                }
                if let d,rail.contains(p.go(d)){guards[i].move(d,28-level*2+i)}
            }
            if guards[i].immunity==0 && (p==roller.pos || guards[i].pos==roller.pos) {
                if scare>0 {score+=250; tone(180,0.12,2)
                    let den=roller.pos.distance(MazeCell(right,bottom))>8 ? MazeCell(right,bottom) : MazeCell(left,top)
                    guards[i]=MazePiece(den);guards[i].wait=110;guards[i].span=110;guards[i].immunity=165}
                else if grace==0 && leap==0 {
                    lives-=1; tone(105,0.24,2)
                    if lives==0 {outcome = .lost} else {resetActors();grace=200;jumps=max(1,jumps)}
                    return
                }
            }
        }
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x18162b)
        c.text("AMIDAR   /   COLOR CIRCUIT",54,18,18,0xf2b795)
        let colors:[UInt32]=[0xae5958,0x9b6588,0x966295,0xb26c54,0x657eaa]
        for (i,p) in panels.enumerated(){
            let a=MazeCell(p.x1,p.y1),b=MazeCell(p.x2,p.y2)
            if complete.contains(i) {
                c.rect(a.px+4,a.py+4,b.px-a.px-8,b.py-a.py-8,colors[i%colors.count])
                c.line(a.px+8,a.py+8,b.px-8,a.py+8,1,0xffd7a5,0.55)
            }
            if corners.contains(i){
                let x=(a.px+b.px)/2,y=(a.py+b.py)/2
                c.line(x-5,y,x,y-5,2,0xffde93);c.line(x,y-5,x+5,y,2,0xffde93)
                c.line(x+5,y,x,y+5,2,0xffde93);c.line(x,y+5,x-5,y,2,0xffde93)
            }
        }
        for p in rail {
            for d in [0,1] {
                let q=p.go(d)
                if rail.contains(q) {
                    let active=ink.contains(edge(p,q))
                    c.line(p.px,p.py,q.px,q.py,active ? 6 : 4,active ? 0xffc96f : 0x615b86)
                    if active {c.line(p.px,p.py-1,q.px,q.py-1,1,0xffefb3)}
                }
            }
            c.circle(p.px,p.py,2,0xbbacbd)
        }
        for (i,g) in guards.enumerated() {
            let (x,base)=g.point
            let lift=leap>0 ? 14 * sin(.pi*Double(115-leap)/115) : 0
            let y=base-lift
            c.circle(x,base+5,7,0x090a15,0.55)
            let tone:UInt32 = scare>0 ? 0x82c1d6 : (i==0 ? 0xe48fb1 : 0xb6b6e4)
            c.rect(x-8,y-8,16,15,tone);c.rect(x-11,y-4,22,5,tone)
            c.rect(x-6,y-4,12,4,0x302a4a);c.rect(x-5,y-3,3,2,0xfbca77);c.rect(x+2,y-3,3,2,0xfbca77)
            c.rect(x-7,y+6,4,4,tone);c.rect(x+3,y+6,4,4,tone)
        }
        let (x,y)=roller.point
        if grace>0{c.circle(x,y,16,0xf6e4bd,0.2)}
        c.circle(x,y+3,8,0xbf835e);c.circle(x-8,y-3,4,0xe8b384);c.circle(x+8,y-3,4,0xe8b384)
        c.circle(x,y-4,8,0xd69870);c.circle(x,y-2,6,0xf9ce97)
        c.circle(x-3,y-5,1.5,0x33223a);c.circle(x+3,y-5,1.5,0x33223a)
        c.line(x+5,y+8,x+11,y+3,2,0xf5c988);c.rect(x+8,y-1,8,5,0xffcf6f)
        mazeSidebar(c,"画格子","AMIDAR",0xf5b97e,level,score)
        c.text("完成色块",734,241,18,0xffdfb5)
        c.text("\(complete.count) / \(panels.count)",734,274,28,0xffc96f)
        c.text("跳跃  \(jumps)       生命  \(lives)",734,342,17,0xe0d6e8)
        c.text("角落色块  \(corners.intersection(complete).count) / 4",734,382,16,0xf3c599)
        if scare>0 || leap>0 {c.text(scare>0 ? "反追时刻" : "跳跃通行",734,431,18,0x9dd8d3)}
        mazeResult(c,outcome)
    }
}
