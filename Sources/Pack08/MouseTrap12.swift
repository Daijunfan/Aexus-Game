import Foundation
import OldGamesArcadeCore

let cartridge12 = Cartridge("pack08-12","捕鼠大战","Mouse Trap","迷宫街机",
    "方向键找奶酪。主键翻转最近彩门，也可点击右栏指定颜色。副键消耗骨头变猎犬，反追野猫。",
    make: { MouseTrapRoom($0) }, demo: { t in
        InputFrame(held:[t < 64 ? .right : .down], pressed:t == 45 ? [.action] : (t == 82 ? [.alt] : []))
    })

private final class MouseTrapRoom: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    let level: Int
    let start = MazeCell(1,1)
    var mouse = MazePiece(MazeCell(1,1))
    var cats=[MazePiece]()
    var floor=Set<MazeCell>()
    var cheese=Set<MazeCell>(), bones=Set<MazeCell>()
    var gates=[MazeCell:Int]()
    var flip=[false,false,false]
    var stock=1, dog=0, grace=140, lives=3, score=0, tick=0, wished=0
    var outcome=Outcome.playing
    let inks: [UInt32]=[0xff5c50,0x5bd9f0,0xf5c953]
    init(_ n: Int) { level=min(3,max(1,n)); reset() }
    func reset() {
        notes.removeAll(); cats=[]; floor=[]; cheese=[]; bones=[]; gates=[:]; flip=[false,false,false]
        dog=0; stock=1; grace=140; lives=3; score=0; tick=0; wished=0; outcome = .playing
        let columns = level == 1 ? [1,5,9,13,15] : (level == 2 ? [1,3,7,11,15] : [1,5,7,11,15])
        for y in 1...9 {
            for x in 1...15 where y%2==1 || columns.contains(x) {
                let p=MazeCell(x,y); floor.insert(p)
                if y%2==1 && (x+y)%2==0 && p != start { cheese.insert(p) }
            }
        }
        for (i,x) in columns.dropFirst().dropLast().enumerated() {
            gates[MazeCell(x,3)]=i; gates[MazeCell(x,7)]=(i+level)%3
        }
        bones=[MazeCell(1,9),MazeCell(15,1),MazeCell(9,5)]
        cheese.subtract(bones)
        mouse=MazePiece(start); respawnCats()
    }
    func respawnCats() {
        cats=[MazePiece(MazeCell(15,9)),MazePiece(MazeCell(15,5))]
        if level>=2 { cats.append(MazePiece(MazeCell(1,9))) }
        if level==3 { cats.append(MazePiece(MazeCell(11,7))) }
    }
    func allowed(_ a: MazeCell, _ b: MazeCell) -> Bool {
        guard floor.contains(b) else { return false }
        for p in [a,b] {
            if let color=gates[p], (a.x != b.x) == flip[color] { return false }
        }
        return true
    }
    var stateKey: String {
        "\(mouse.pos.code)/\(cats.map{$0.pos.code})/\(cheese.sorted().map{$0.code})/\(bones.sorted().map{$0.code})/\(flip)/\(stock)/\(dog>0)/\(lives)"
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action) { reset() }; return }
        tick+=1; dog=max(0,dog-1); grace=max(0,grace-1); mouse.tick()
        if let d=mazeDir(input) { wished=d }
        if input.pressed.contains(.action), let p=gates.keys.min(by:{
            ($0.distance(mouse.pos),$0.code) < ($1.distance(mouse.pos),$1.code)
        }), let id=gates[p] { flip[id].toggle(); tone(340+Double(id)*90,0.06,1) }
        if input.pressed.contains(.click), input.x>=732, input.x<=926, input.y>=233, input.y<335 {
            let id=Int((input.y-233)/34); if flip.indices.contains(id) { flip[id].toggle(); tone(340+Double(id)*90,0.06,1) }
        }
        if input.pressed.contains(.alt),stock>0,dog==0 { stock-=1; dog=540-level*45; tone(220,0.18,1) }
        if mouse.wait==0,mazeDir(input) != nil,allowed(mouse.pos,mouse.pos.go(wished)) { mouse.move(wished,14) }
        if cheese.remove(mouse.pos) != nil {score+=25; tone(860,0.035,0)}
        if bones.remove(mouse.pos) != nil {stock+=1; score+=75; tone(620,0.1,1)}
        if cheese.isEmpty {outcome = .won; tone(1050,0.28,1); return}
        for i in cats.indices {
            cats[i].tick()
            if cats[i].wait==0 {
                let p=cats[i].pos
                let patrol = i==1 && (tick/380)%2==0 ? MazeCell(1,1) : mouse.pos
                var dir=mazePursue(p,patrol,i,allowed)
                if dog>0 {
                    dir=(0..<4).filter{allowed(p,p.go($0))}.max{ p.go($0).distance(mouse.pos)<p.go($1).distance(mouse.pos) }
                }
                if let dir {cats[i].move(dir,32-level*2+i)}
            }
            if cats[i].pos == mouse.pos && grace==0 && cats[i].immunity==0 {
                if dog>0 {score+=250; tone(170,0.16,1)
                    let den=mouse.pos.distance(MazeCell(1,9)) > mouse.pos.distance(MazeCell(15,9)) ? MazeCell(1,9) : MazeCell(15,9)
                    cats[i]=MazePiece(den); cats[i].wait=52; cats[i].span=52; cats[i].immunity=95}
                else {
                    lives-=1; tone(95,0.23,2)
                    if lives==0 {outcome = .lost} else { mouse=MazePiece(start); grace=180; respawnCats() }
                    break
                }
            }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x181628)
        c.text("MOUSE TRAP",54,18,20,0xffc962)
        for p in floor {
            c.rect(p.px-18,p.py-18,36,36,0x403650)
            c.rect(p.px-17,p.py-17,34,34,0x352c47)
            if cheese.contains(p) {
                c.rect(p.px-5,p.py-4,10,8,0xffd369); c.circle(p.px+2,p.py,1.6,0xb98048)
            }
            if bones.contains(p) {
                c.line(p.px-6,p.py+3,p.px+5,p.py-4,5,0xfaf1cd)
                for s in [-1.0,1.0] {c.circle(p.px+6*s,p.py-4*s,4,0xfaf1cd); c.circle(p.px+8*s,p.py,3,0xfaf1cd)}
            }
        }
        for (p,id) in gates {
            let dx=flip[id] ? 13.0 : 0, dy=flip[id] ? 0.0 : 13
            c.line(p.px-dx,p.py-dy,p.px+dx,p.py+dy,5,inks[id])
            c.circle(p.px,p.py,4,0xffffff)
        }
        for (i,cat) in cats.enumerated() {
            let (x,y)=cat.point, ink: UInt32 = dog>0 ? 0x83b9cc : (i%2==0 ? 0xef906c : 0xab89dc)
            c.rect(x-10,y-10,6,10,ink); c.rect(x+4,y-10,6,10,ink); c.circle(x,y+1,10,ink)
            c.rect(x-6,y-1,3,2,0x141627); c.rect(x+3,y-1,3,2,0x141627)
            c.line(x-4,y+5,x-12,y+4,1,0xf8ecd6); c.line(x+4,y+5,x+12,y+4,1,0xf8ecd6)
        }
        let (x,y)=mouse.point
        let col: UInt32=dog>0 ? 0xffb657 : 0xc8b6af
        c.circle(x,y,grace>0 ? 15 : 12,0xffffcc,grace>0 ? 0.25 : 0)
        c.line(x-3,y+5,x-15,y+9,2,col); c.circle(x-2,y,10,col)
        c.circle(x-7,y-8,dog>0 ? 5 : 7,col); c.circle(x-7,y-8,3,0xf49a9c)
        c.circle(x+7,y+2,6,col); c.circle(x+11,y+2,2,0x352535); c.circle(x+3,y-3,2,0x21182c)
        mazeSidebar(c,"捕鼠大战","MOUSE TRAP",0xffc962,level,score)
        for i in 0..<3 {
            let h=233.0+34.0*Double(i); c.rect(732,h,188,27,inks[i],0.18)
            c.circle(747,h+13,6,inks[i]); c.text(["朱红","青蓝","琥珀"][i]+(flip[i] ? "    纵向通行" : "    横向通行"),764,h+3,15,0xffedd5)
        }
        c.text("奶酪  \(cheese.count)     骨头  \(stock)",734,361,18,0xffdc91)
        c.text("生命  \(lives)",734,398,17,0xefe5d6)
        if dog>0 {c.rect(734,440,181*Double(dog)/495,6,0xffb657); c.text("猎犬变身",734,458,14,0xffc77a)}
        mazeResult(c,outcome)
    }
}
