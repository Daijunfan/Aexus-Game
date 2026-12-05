import Foundation
import OldGamesArcadeCore

// Integer cells are shared by the four boards; movement and rule evaluation use their own clocks.
struct MazeCell: Hashable, Comparable {
    let x: Int
    let y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    static func < (a: Self, b: Self) -> Bool { (a.y,a.x) < (b.y,b.x) }
    func go(_ dir: Int) -> Self {
        switch dir { case 0: return Self(x+1,y); case 1: return Self(x,y+1)
        case 2: return Self(x-1,y); default: return Self(x,y-1) }
    }
    var code: Int { y*32+x }
    var px: Double { 68 + 36 * Double(x) }
    var py: Double { 78 + 36 * Double(y) }
    func distance(_ p: Self) -> Int { abs(p.x-x)+abs(p.y-y) }
}
func mazeDir(_ input: InputFrame) -> Int? {
    let keys: [Button] = [.right,.down,.left,.up]
    return keys.firstIndex(where: { input.pressed.contains($0) }) ?? keys.firstIndex(where: { input.held.contains($0) })
}
struct MazePiece {
    var pos: MazeCell
    var old: MazeCell
    var face = 0
    var wait = 0
    var span = 1
    var immunity = 0
    init(_ p: MazeCell) { pos=p; old=p }
    mutating func move(_ dir: Int, _ ticks: Int) {
        old=pos; pos=pos.go(dir); face=dir; span=max(1,ticks); wait=span
    }
    mutating func tick() { wait=max(0,wait-1); immunity=max(0,immunity-1) }
    var point: (Double,Double) {
        let t=Double(wait)/Double(max(1,span))
        return (pos.px+(old.px-pos.px)*t,pos.py+(old.py-pos.py)*t)
    }
}
// Chooses a shortest reachable route. The rotated order gives patrols different tie breaks.
func mazePursue(_ from: MazeCell, _ goal: MazeCell, _ phase: Int, _ valid: (MazeCell,MazeCell)->Bool) -> Int? {
    if from == goal { return nil }
    var visited: Set<MazeCell>=[from]
    var queue: [(MazeCell, Int)] = [(from,-1)]
    var index=0
    while index < queue.count {
        let (here,first)=queue[index]; index+=1
        for j in 0..<4 {
            let d=(j+phase)%4, next=here.go(d)
            guard valid(here,next), visited.insert(next).inserted else { continue }
            let choice=first < 0 ? d : first
            if next==goal { return choice }
            queue.append((next,choice))
        }
    }
    return nil
}
func mazeMap(_ rows: [String]) -> Set<MazeCell> {
    var cells=Set<MazeCell>()
    for (y,row) in rows.enumerated() {
        for (x,ch) in row.enumerated() where ch != "#" { cells.insert(MazeCell(x,y)) }
    }
    return cells
}
func mazeSidebar(_ c: Canvas, _ title: String, _ subtitle: String, _ ink: UInt32, _ level: Int, _ score: Int) {
    c.rect(704,0,256,540,0x111724)
    c.rect(704,0,4,540,ink)
    c.text(title,732,40,29,0xf5f4ed)
    c.text(subtitle,734,81,16,ink)
    c.line(734,117,920,117,1,ink,0.55)
    c.text("STAGE   0\(level)",734,140,16,0xc5ccdb)
    c.text(String(format:"%06d",score),730,169,34,0xffffff)
}
func mazeResult(_ c: Canvas, _ outcome: Outcome) {
    guard outcome != .playing else { return }
    c.rect(732,481,188,35,0x202938)
    c.text(outcome == .won ? "挑战完成" : "本局结束",751,487,16,0xffdc82)
}
