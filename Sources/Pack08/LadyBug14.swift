import Foundation
import OldGamesArcadeCore

let cartridge14 = Cartridge("pack08-14","瓢虫","Lady Bug","迷宫街机",
    "方向键引导瓢虫吃花粉、收齐 EXTRA。顶住横木从侧面旋转栅门，甲虫无法推门。骷髅会伤害踩到它的昆虫。",
    make:{ GardenGateGame($0) },demo:{t in InputFrame(held:[t<62 ? .right : .down])})

private final class GardenGateGame: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    let level: Int
    var lawn=Set<MazeCell>(),flowers=Set<MazeCell>(),poison=Set<MazeCell>()
    var hinges=[MazeCell:Bool](),letters=[MazeCell:Int](),collected=Set<Int>()
    var lady=MazePiece(MazeCell(1,1)), beetles=[MazePiece]()
    var time=0,grace=170,lives=3,score=0
    var outcome=Outcome.playing
    let nest=MazeCell(15,9)
    init(_ n: Int){level=min(3,max(1,n));setup()}
    func setup() {
        notes.removeAll(); lawn=[];flowers=[];poison=[];hinges=[:];letters=[:];collected=[]
        time=0;grace=170;lives=3;score=0;outcome = .playing
        lady=MazePiece(MazeCell(1,1));beetles=[MazePiece(nest)]
        let cols=level==1 ? [1,5,9,13,15] : (level==2 ? [1,3,7,11,15] : [1,5,7,11,15])
        for y in 1...9 {
            for x in 1...15 where y%2==1 || cols.contains(x) {
                let p=MazeCell(x,y);lawn.insert(p)
                if x%2==1 && y%2==1 && p != lady.pos && p != nest {flowers.insert(p)}
            }
        }
        for (j,x) in cols.dropFirst().dropLast().enumerated() {
            for y in [3,5,7] {hinges[MazeCell(x,y)]=(j+y+level)%2==0}
        }
        let spots=[MazeCell(15,1),MazeCell(1,9),MazeCell(13,9),MazeCell(3,5),MazeCell(9,3)]
        for (i,p) in spots.enumerated(){letters[p]=i;flowers.remove(p)}
        poison=[MazeCell(10,7),MazeCell(4,3)]
        if level>=2 {poison.insert(MazeCell(8,5))}
    }
    // Horizontal wood spans east/west spokes of the pivot; the beetle can push it aside on entry.
    func blocked(_ p: MazeCell,_ q: MazeCell)->Bool {
        let horizontal = p.y == q.y
        return hinges[p]==horizontal || hinges[q]==horizontal
    }
    func bugWalk(_ p: MazeCell,_ q: MazeCell)->Bool { lawn.contains(q) && !blocked(p,q) }
    func push(_ d:Int) {
        let p=lady.pos,q=p.go(d)
        guard lawn.contains(q) else{return}
        let horizontal=p.y==q.y
        if blocked(p,q) {tone(255,0.075,2)}
        if hinges[q]==horizontal {hinges[q] = !horizontal}
        if hinges[p]==horizontal {hinges[p] = !horizontal}
        lady.move(d,14)
    }
    var stateKey: String {
        let orientation=hinges.keys.sorted().map{2*$0.code+(hinges[$0]==true ? 1 : 0)}
        return "\(lady.pos.code)/\(orientation)/\(flowers.sorted().map{$0.code})/\(collected.sorted())/\(beetles.map{$0.pos.code})/\(poison.sorted().map{$0.code})/\(lives)"
    }
    func hurt() {
        lives-=1; tone(115,0.19,2)
        if lives==0 {outcome = .lost;return}
        lady=MazePiece(MazeCell(1,1));beetles=[MazePiece(nest)];grace=200
    }
    func step(_ input:InputFrame) {
        guard outcome == .playing else {if input.pressed.contains(.action){setup()};return}
        time+=1;grace=max(0,grace-1);lady.tick()
        if lady.wait==0,let d=mazeDir(input){push(d)}
        if poison.contains(lady.pos) {hurt();return}
        if flowers.remove(lady.pos) != nil {score+=10*(1+collected.count); tone(660+Double(collected.count)*24,0.03,1)}
        if let idx=letters.removeValue(forKey:lady.pos) {
            collected.insert(idx);score+=125; tone(970,0.12,1)
            if collected.count==5 {lives+=1;score+=500}
        }
        if flowers.isEmpty && collected.count==5 {outcome = .won; tone(1060,0.28,1);return}
        if time%(730-level*100)==0 && beetles.count<2+level {beetles.append(MazePiece(nest))}
        var dead=[Int]()
        for i in beetles.indices {
            beetles[i].tick();let p=beetles[i].pos
            if beetles[i].wait==0 {
                let target = i%2==1 && p.distance(lady.pos)>6 ? lady.pos.go(lady.face) : lady.pos
                let patrol=[MazeCell(1,9),MazeCell(15,1),MazeCell(1,1),nest][(time/200+i)%4]
                let dir=mazePursue(p,target,i,bugWalk) ?? mazePursue(p,patrol,i,bugWalk)
                if let d=dir {beetles[i].move(d,29-level+i)}
            }
            if poison.remove(beetles[i].pos) != nil {dead.append(i);score+=200; tone(165,0.12,2);continue}
            if beetles[i].pos==lady.pos && grace==0 {hurt();return}
        }
        for i in dead.reversed(){beetles.remove(at:i)}
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x152d29)
        c.text("THE LANTERN GARDEN",52,17,18,0xe5c995)
        for y in 0...10 { for x in 0...16 {
            let p=MazeCell(x,y),xx=p.px,yy=p.py
            if lawn.contains(p) {
                c.rect(xx-18,yy-18,36,36,0x1e3832)
                if flowers.contains(p) {
                    for (dx,dy) in [(0.0,-3.0),(3.0,0.0),(0.0,3.0),(-3.0,0.0)] {c.circle(xx+dx,yy+dy,3,0xf2beac)}
                    c.circle(xx,yy,2.3,0xffda77)
                }
            } else {
                c.rect(xx-17,yy-16,34,32,0x2c5140)
                c.circle(xx-6,yy-4,7,0x385e45);c.circle(xx+3,yy+1,9,0x365a42)
                c.line(xx-8,yy+6,xx+6,yy-6,1,0x527954)
            }
        }}
        for (p,h) in hinges {
            let dx=h ? 14.0 : 0,dy=h ? 0.0 : 14
            c.line(p.px-dx,p.py-dy,p.px+dx,p.py+dy,7,0xc58c60)
            c.line(p.px-dx,p.py-dy-1,p.px+dx,p.py+dy-1,2,0xf1c58c);c.circle(p.px,p.py,4,0x4d5444)
        }
        let glyphs=["E","X","T","R","A"]
        for (p,i) in letters {c.circle(p.px,p.py,10,0xd6b867);c.text(glyphs[i],p.px-5,p.py-9,13,0x443c33)}
        for p in poison {
            c.circle(p.px,p.py-2,7,0xe7d9df);c.rect(p.px-4,p.py,8,7,0xe7d9df)
            c.circle(p.px-3,p.py-2,2,0x493b56);c.circle(p.px+3,p.py-2,2,0x493b56)
        }
        for (i,b) in beetles.enumerated() {
            let (x,y)=b.point
            for s in [-1.0,1.0]{for j in [-6.0,0,6]{c.line(x+5*s,y+j,x+12*s,y+j-3,2,0xd4cb95)}}
            c.circle(x,y+2,9,i%2==0 ? 0xa182c5 : 0x87bcb7);c.circle(x,y-6,5,0x392e45)
        }
        let (x,y)=lady.point
        if grace>0{c.circle(x,y,15,0xffeed3,0.13)}
        c.circle(x,y-6,6,0x262a32);c.circle(x,y+2,10,0xf75e4d);c.line(x,y-5,x,y+10,1.5,0x422f34)
        for s in [-1.0,1.0]{c.circle(x+4*s,y,2.3,0x352e35);c.circle(x+5*s,y+6,2,0x352e35);c.line(x+2*s,y-8,x+6*s,y-13,1.3,0xf2ddbd)}
        mazeSidebar(c,"瓢虫","LADY BUG",0xbcca88,level,score)
        c.text("花园字母",734,243,18,0xf5ddaa)
        for (i,g) in glyphs.enumerated(){
            let xx=734+36*Double(i);c.rect(xx,280,30,34,collected.contains(i) ? 0xd5b966 : 0x334639)
            c.text(g,xx+8,286,16,collected.contains(i) ? 0x3a3426 : 0x849981)
        }
        c.text("花粉  \(flowers.count)     生命  \(lives)",734,347,17,0xeacba9)
        c.text("花粉分值   ×\(1+collected.count)",734,387,16,0xc3deac)
        mazeResult(c,outcome)
    }
}
