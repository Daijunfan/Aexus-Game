import Foundation
import OldGamesArcadeCore

// Grid geometry for the three overhead cabinet games. Game rules live in each cartridge.
struct CabinetTile: Hashable {
    var x: Int
    var y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
    static let east = Self(1,0), west = Self(-1,0), north = Self(0,-1), south = Self(0,1)
    static let directions = [north,west,south,east]
    static func + (lhs: Self, rhs: Self) -> Self { Self(lhs.x+rhs.x,lhs.y+rhs.y) }
    static func - (lhs: Self, rhs: Self) -> Self { Self(lhs.x-rhs.x,lhs.y-rhs.y) }
    var inside: Bool { (0..<19).contains(x) && (0..<15).contains(y) }
    var interior: Bool { (1..<18).contains(x) && (1..<14).contains(y) }
    var code: Int { y*19+x }
    var cx: Double { 43+Double(x)*32 }
    var cy: Double { 44+Double(y)*32 }
    func distance(_ other: Self) -> Int { abs(x-other.x)+abs(y-other.y) }
    static func input(_ f: InputFrame, second: Bool = false) -> Self? {
        let keys: [(Button, Self)] = second ? [(.p2Up,.north),(.p2Left,.west),(.p2Down,.south),(.p2Right,.east)] : [(.up,.north),(.left,.west),(.down,.south),(.right,.east)]
        return keys.first(where: { f.pressed.contains($0.0) })?.1 ?? keys.first(where: { f.held.contains($0.0) })?.1
    }
}
struct CabinetMover {
    var tile: CabinetTile, from: CabinetTile
    var heading = CabinetTile.east
    var remaining = 0, span = 1
    init(_ tile: CabinetTile) { self.tile = tile; from = tile }
    var ready: Bool { remaining == 0 }
    mutating func tick() { remaining = max(0, remaining-1) }
    mutating func move(_ next: CabinetTile, direction: CabinetTile, period: Int) {
        from = tile; tile = next; heading = direction; span = max(1,period); remaining = span
        if from.distance(next) > 1 { from = next }
    }
    var x: Double { tile.cx+(from.cx-tile.cx)*Double(remaining)/Double(span) }
    var y: Double { tile.cy+(from.cy-tile.cy)*Double(remaining)/Double(span) }
}
func cabinetDistances(_ start: CabinetTile, neighbors: (CabinetTile)->[CabinetTile]) -> [CabinetTile:Int] {
    var distances = [start:0], queue = [start], cursor = 0
    while cursor < queue.count {
        let p = queue[cursor]; cursor += 1
        for q in neighbors(p) where distances[q] == nil {
            distances[q] = (distances[p] ?? 0)+1; queue.append(q)
        }
    }
    return distances
}
func cabinetCross(_ at: CabinetTile, range: Int, walls: Set<CabinetTile>, crates: Set<CabinetTile>) -> Set<CabinetTile> {
    var result: Set<CabinetTile> = [at]
    for dir in CabinetTile.directions {
        var p = at
        for _ in 0..<range {
            p = p+dir
            if !p.interior || walls.contains(p) { break }
            result.insert(p)
            if crates.contains(p) { break }
        }
    }
    return result
}
func cabinetPanel(_ c: Canvas, _ title: String, _ sub: String, _ accent: UInt32, _ level: Int, _ score: Int, _ rows: [(String,String)], _ outcome: Outcome) {
    c.rect(661,28,272,480,0x101a2b); c.rect(661,28,272,5,accent)
    c.text(sub,682,55,13,accent); c.text(title,680,81,30,0xf6f3dd)
    c.line(682,139,911,139,1,0x47546a)
    var y = 161.0
    for (label,value) in [("STAGE","0"+String(level)),("SCORE",String(score))]+rows {
        c.text(label,682,y,12,0x9cacc5); c.text(value,682,y+17,21,0xffffff); y += 59
    }
    if outcome != .playing {
        c.rect(91,215,502,92,0x071222,0.95); c.rect(91,215,502,4,accent)
        c.text(outcome == .won ? "STAGE CLEAR" : "GAME OVER",124,235,33,accent)
        c.text("回车继续 · R 重开",409,252,17,0xffffff)
    }
}
func cabinetCharacter(_ c: Canvas, _ x: Double, _ y: Double, _ hue: UInt32, _ dir: CabinetTile, _ tick: Int, aquatic: Bool) {
    let bob = sin(Double(tick)*0.28)*1.2
    c.circle(x,y+10,11,0x091222,0.45)
    c.rect(x-9,y+6,7,7,0x272839); c.rect(x+2,y+6+bob,7,7,0x272839)
    c.rect(x-8,y+1,16,9,hue); c.circle(x,y-4,12,hue)
    c.circle(x+Double(dir.x)*2,y-3,8,0xffddb5)
    for side in [-1.0,1.0] { c.rect(x+side*3+Double(dir.x)*2-1,y-5,2,4,0x1d2332) }
    if aquatic { c.circle(x-5,y-15,4,hue); c.circle(x+5,y-15,4,hue) }
    else { c.circle(x,y-17,4,0xff6596); c.rect(x-6,y+5,12,3,0x32669e) }
}
