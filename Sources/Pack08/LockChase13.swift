import Foundation
import OldGamesArcadeCore

let cartridge13 = Cartridge("pack08-13","锁与追逐","Lock 'n' Chase","迷宫街机",
    "方向键移动；主键关上身后通道。最多维持两道闸门。搜尽金币，趁金库开启偷取奖金，最后从左侧绿色出口逃跑。",
    make: { BankEscape($0) }, demo: { t in
        InputFrame(held:[t < 66 ? .right : .up],pressed:t == 53 ? [.action] : [])
    })

private final class BankEscape: ArcadeGame, CabinetSound {
    var notes: [ArcadeTone] = []
    let level: Int
    let exit=MazeCell(1,5), vault=MazeCell(8,5)
    var thief=MazePiece(MazeCell(1,5)), police=[MazePiece]()
    var floor=Set<MazeCell>(), coins=Set<MazeCell>()
    var locks=[MazeCell:Int](), ordered=[MazeCell]()
    var vaultOpen=true, visit=0, time=0, lives=3, heat=0, grace=160, score=0
    var outcome=Outcome.playing
    init(_ n: Int) {level=min(3,max(1,n)); setup()}
    func setup() {
        notes.removeAll(); floor=[]; coins=[]; locks=[:]; ordered=[]; vaultOpen=true; visit=0; time=0
        lives=3; heat=0; grace=160; score=0; outcome = .playing
        let aisles = level==1 ? [1,4,8,12,15] : (level==2 ? [1,3,7,11,15] : [1,5,9,13,15])
        for y in 1...9 {
            for x in 1...15 where [1,5,9].contains(y) || aisles.contains(x) || (y==3 && x<=aisles[2]) || (y==7 && x>=aisles[2]) {
                let p=MazeCell(x,y); floor.insert(p)
                if (x+2*y)%3==0 && p != exit && p != vault { coins.insert(p) }
            }
        }
        resetActors()
    }
    func resetActors() {
        thief=MazePiece(exit)
        police=[MazePiece(MazeCell(15,1)),MazePiece(MazeCell(15,9))]
        if level>=2 {police.append(MazePiece(MazeCell(8,9)))}
        if level==3 {police.append(MazePiece(MazeCell(9,1)))}
        locks=[:]; ordered=[]
    }
    func walk(_ a: MazeCell,_ b: MazeCell) -> Bool { floor.contains(b) && locks[b]==nil }
    var stateKey: String {
        "\(thief.pos.code)/\(coins.sorted().map{$0.code})/\(ordered.map{$0.code})/\(police.map{$0.pos.code})/\(vaultOpen)/\(score)/\(lives)/\(outcome.rawValue)"
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { if input.pressed.contains(.action){setup()}; return }
        time+=1; grace=max(0,grace-1); heat=max(0,heat-1); thief.tick()
        for p in ordered {
            if let ticks=locks[p] { if ticks<=1 {locks.removeValue(forKey:p)} else {locks[p]=ticks-1} }
        }
        ordered.removeAll{locks[$0]==nil}
        if input.pressed.contains(.action) {
            let p=thief.pos.go((thief.face+2)%4)
            if floor.contains(p),p != exit,p != vault,locks[p]==nil,!police.contains(where:{$0.pos==p}) {
                if ordered.count==2 {let old=ordered.removeFirst();locks.removeValue(forKey:old)}
                ordered.append(p); locks[p]=420-30*level; tone(135,0.12,2)
            }
        }
        if let d=mazeDir(input),thief.wait==0,walk(thief.pos,thief.pos.go(d)){thief.move(d,14)}
        if coins.remove(thief.pos) != nil {score+=20; tone(940,0.045,1)}
        if thief.pos==vault && vaultOpen {
            vaultOpen=false; visit+=1; score+=200+100*visit; heat=430; tone(480,0.2,2)
        }
        if time%(1020-level*50)==0 && thief.pos != vault {vaultOpen=true}
        if coins.isEmpty && thief.pos==exit {score+=150*lives;outcome = .won; tone(750,0.32,1);return}
        let stops=[MazeCell(1,1),MazeCell(15,5),MazeCell(1,9),vault]
        for i in police.indices {
            police[i].tick()
            let p=police[i].pos
            if police[i].wait==0 {
                let goal: MazeCell
                if i==0 || heat>0 || p.distance(thief.pos)<5 {goal=thief.pos}
                else if i==1 && floor.contains(thief.pos.go(thief.face)) { goal=thief.pos.go(thief.face) }
                else {goal=stops[(time/280+i)%stops.count]}
                if let d=mazePursue(p,goal,i,walk) {police[i].move(d,33-level*2-(heat>0 ? 4 : 0))}
            }
            if police[i].pos==thief.pos && grace==0 {
                lives-=1; tone(125,0.25,2)
                if lives>0 {resetActors();grace=190;heat=0} else {outcome = .lost}
                break
            }
        }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,0x112c36)
        c.text("MUNICIPAL RESERVE",54,18,18,0x9fcec2)
        for y in 0...10 {
            for x in 0...16 {
                let p=MazeCell(x,y),xx=p.px,yy=p.py
                if floor.contains(p) {
                    c.rect(xx-18,yy-18,36,36,(x+y)%2==0 ? 0x314950 : 0x354d53)
                    if coins.contains(p) {
                        c.circle(xx,yy+1,6,0x98662d);c.circle(xx,yy-1,5,0xffce62)
                        c.line(xx,yy-3,xx,yy+1,1,0xa27337)
                    }
                } else {
                    c.rect(xx-16,yy-16,32,32,0x193b47)
                    c.line(xx-14,yy-13,xx+13,yy-13,2,0x476370)
                }
            }
        }
        c.rect(exit.px-16,exit.py-15,32,30,coins.isEmpty ? 0x38d4a2 : 0x648379)
        c.text("←",exit.px-11,exit.py-14,22,0x172b32)
        c.rect(vault.px-14,vault.py-13,28,26,0x192b34)
        if vaultOpen {
            c.circle(vault.px,vault.py+3,10,0xde9962);c.rect(vault.px-6,vault.py-9,12,5,0xffde8e)
            c.text("$",vault.px-4,vault.py-5,11,0x643c31)
        } else {c.circle(vault.px,vault.py,9,0x6f8e98);c.circle(vault.px,vault.py,3,0x384a53)}
        for p in ordered {
            c.rect(p.px-17,p.py-15,34,30,0x482b31)
            for j in 0..<5 {let x=p.px-12+6*Double(j);c.line(x,p.py-12,x,p.py+12,3,0xf6745c)}
            c.rect(p.px-15,p.py+12,30*Double(locks[p] ?? 0)/390,2,0xffb259)
        }
        for cop in police {
            let (x,y)=cop.point
            c.rect(x-9,y+1,18,12,0x6087c0);c.circle(x,y-2,8,0xffcdab)
            c.rect(x-8,y-12,16,6,0x5983c2);c.rect(x-10,y-7,20,3,0x1b3048)
            c.circle(x+4,y+5,2,0xffdf78);c.rect(x-4,y-3,2,2,0x292f43);c.rect(x+2,y-3,2,2,0x292f43)
        }
        let (x,y)=thief.point
        if grace>0 {c.circle(x,y,15,0x5de4b6,0.26)}
        c.rect(x-8,y+1,16,12,0xb85154);c.circle(x,y-2,8,0xf6c196)
        c.rect(x-10,y-6,20,4,0x22202b);c.rect(x-8,y-12,16,5,0x38333c)
        c.rect(x-11,y-8,22,3,0x2a2630);c.circle(x-8,y+7,5,0xd9a067)
        mazeSidebar(c,"锁与追逐","LOCK 'N' CHASE",0x81dabd,level,score)
        c.text("待取金币      \(coins.count)",734,242,19,0xf0d48a)
        c.text("在用闸门      \(ordered.count) / 2",734,287,17,0xffab91)
        c.text("逃脱机会      \(lives)",734,329,17,0xbcd5dc)
        c.rect(732,394,188,57,heat>0 ? 0x6d3638 : 0x224f4b)
        c.text(heat>0 ? "警铃响起" : (vaultOpen ? "金库已开启" : "金库已上锁"),752,409,19,0xffdec4)
        mazeResult(c,outcome)
    }
}
