import Foundation

// All coordinates use the viewer’s top-left as (0,0). Positive pieces belong to the player.
struct Move: Equatable {
    let a: Int, b: Int, c: Int
    init(_ a: Int, _ b: Int = -1, _ c: Int = -1) { self.a = a; self.b = b; self.c = c }
}

struct Table {
    var kind: Int, w: Int, h: Int, cells: [Int]
    var side = 1, result = 0, ply = 0, last = -1, stage: Int
    var ep = -1, castle = 15, must = -1, pass = 0
    var ko: [Int] = [], captured = [0, 0], reserve = [9, 9]
    var fleets: [[Int]] = [], hits: [[Int]] = []
    static let orth = [(1,0),(-1,0),(0,1),(0,-1)]
    static let diag = [(1,1),(-1,1),(1,-1),(-1,-1)]
    static let dirs = orth + diag
    static let hex = [(1,0),(-1,0),(0,1),(0,-1),(1,-1),(-1,1)]
    static let knight = [(1,2),(2,1),(-1,2),(-2,1),(1,-2),(2,-1),(-1,-2),(-2,-1)]
    static let mills = [[0,1,2],[3,4,5],[6,7,8],[9,10,11],[12,13,14],[15,16,17],[18,19,20],[21,22,23],[0,9,21],[3,10,18],[6,11,15],[1,4,7],[16,19,22],[8,12,17],[5,13,20],[2,14,23]]
    static let nodes = [(0,0),(3,0),(6,0),(1,1),(3,1),(5,1),(2,2),(3,2),(4,2),(0,3),(1,3),(2,3),(4,3),(5,3),(6,3),(2,4),(3,4),(4,4),(1,5),(3,5),(5,5),(0,6),(3,6),(6,6)]
    init(_ kind: Int, _ stage: Int) {
        self.kind = kind; self.stage = stage
        let dims = [(15,15),(9,9),(8,8),(9,10),(8,8),(8,8),(17,17),(7,6),(9,9),(24,1),(14,1),(7,7),(10,10),(7,9),(10,10)]
        (w,h) = dims[kind]
        cells = Array(repeating:0,count:w*h)
        switch kind {
        case 2:
            let r = [4,2,3,5,6,3,2,4]
            for x in 0..<8 { cells[x] = -r[x]; cells[8+x] = -1; cells[48+x] = 1; cells[56+x] = r[x] }
        case 3:
            let r = [4,2,3,5,6,5,3,2,4]
            for x in 0..<9 {
                cells[x] = -r[x]; cells[81+x] = r[x]
                if x%2 == 0 { cells[27+x] = -1; cells[54+x] = 1 }
                if x == 1 || x == 7 { cells[18+x] = -7; cells[63+x] = 7 }
            }
        case 4: cells[27] = -1; cells[28] = 1; cells[35] = 1; cells[36] = -1
        case 5:
            for i in cells.indices where (i%8+i/8)%2 == 1 {
                if i < 24 {cells[i] = -1}; if i >= 40 {cells[i] = 1}
            }
        case 6:
            for i in cells.indices {
                let x=i%17-8,y=i/17-8,z = -x-y
                if !(min(x,y,z) >= -4 || max(x,y,z) <= 4) || abs(z)>8 {cells[i]=99}
                else if y < -4 {cells[i] = -1} else if y > 4 {cells[i] = 1}
            }
        case 10: cells = [4,4,4,4,4,4,0,4,4,4,4,4,4,0]
        case 11: cells[0]=1;cells[48]=1;cells[6] = -1;cells[42] = -1
        case 12:
            for i in [60,93,96,69] {cells[i]=1}
            for i in [30,3,6,39] {cells[i] = -1}
        case 13:
            for (i,v) in [(42,8),(44,4),(46,5),(48,1),(50,3),(54,2),(56,6),(62,7)] { cells[i]=v; cells[62-i] = -v }
        case 14:
            hits=Array(repeating:Array(repeating:0,count:100),count:2)
            for k in 0..<2 {
                var f=Array(repeating:0,count:100)
                var state=UInt64(127+stage*349+k*4621)
                func next(_ n:Int)->Int {state=state &* 6364136223846793005 &+ 1442695040888963407; return Int((state>>32)%UInt64(n))}
                for (s,n) in [5,4,3,3,2].enumerated() {
                    while true {
                        let horiz=next(2)==0
                        let x=next(horiz ? 11-n:10),y=next(horiz ? 10:11-n)
                        let line=(0..<n).map{y*10+x+$0*(horiz ? 1:10)}
                        if line.allSatisfy({f[$0]==0}) {for i in line {f[i]=s+1}; break}
                    }
                }
                fleets.append(f)
            }
        default: break
        }
    }
    var who:Int {side == 1 ? 0:1}
    func off(_ i:Int,_ dx:Int,_ dy:Int)->Int? {
        let x=i%w+dx,y=i/w+dy
        return x>=0 && y>=0 && x<w && y<h ? y*w+x:nil
    }
    func near(_ i:Int,_ dirs:[(Int,Int)])->[Int] {dirs.compactMap{off(i,$0.0,$0.1)}}
    func group(_ i:Int,on board:[Int])->Set<Int> {
        var seen:Set<Int>=[i], stack=[i]
        while let a=stack.popLast() {
            for j in near(a,Self.orth) where board[j]==board[i] && seen.insert(j).inserted {stack.append(j)}
        }
        return seen
    }
    func go(_ i:Int)->([Int],Int)? {
        guard cells[i]==0 else{return nil}
        var b=cells; b[i]=side
        var taken=0
        for j in near(i,Self.orth) where b[j] == -side {
            let g=group(j,on:b)
            if !g.contains(where:{k in near(k,Self.orth).contains{b[$0]==0}}) {
                taken+=g.count; for k in g {b[k]=0}
            }
        }
        if b==ko || !group(i,on:b).contains(where:{k in near(k,Self.orth).contains{b[$0]==0}}) {return nil}
        return (b,taken)
    }
    func flips(_ i:Int)->[Int] {
        guard cells[i]==0 else{return []}
        var r:[Int]=[]
        for (dx,dy) in Self.dirs {
            var lane:[Int]=[], q=off(i,dx,dy)
            while let j=q,cells[j] == -side {lane.append(j);q=off(j,dx,dy)}
            if let j=q,cells[j]==side {r+=lane}
        }
        return r
    }
    func ray(_ a:Int,_ d:(Int,Int),_ allowCapture:Bool)->[Int] {
        var options:[Int]=[], i=off(a,d.0,d.1)
        while let j=i {
            if cells[j] != 0 {
                if allowCapture && cells[j]*side<0 {options.append(j)}
                break
            }
            options.append(j);i=off(j,d.0,d.1)
        }
        return options
    }
    func royal(_ a:Int,attacking:Bool=false)->[Int] {
        let t=abs(cells[a]),s=cells[a]>0 ? 1 : -1
        if kind==2 {
            switch t {
            case 1:
                let caps=[off(a,-1,-s),off(a,1,-s)].compactMap{$0}
                if attacking{return caps}
                var out=caps.filter{cells[$0]*s<0 || $0==ep}
                if let b=off(a,0,-s),cells[b]==0 {
                    out.append(b)
                    if a/w == (s==1 ? 6:1),let c=off(b,0,-s),cells[c]==0 {out.append(c)}
                }
                return out
            case 2:return near(a,Self.knight)
            case 6:return near(a,Self.dirs)
            default:
                let dirs = t==3 ? Self.diag : (t==4 ? Self.orth : Self.dirs)
                return dirs.flatMap{ray(a,$0,true)}
            }
        }
        func palace(_ b:Int)->Bool { (3...5).contains(b%9) && (s==1 ? b/9>=7:b/9<=2) }
        switch t {
        case 1: return near(a,(s==1 ? a/9<=4:a/9>=5) ? [(0,-s),(1,0),(-1,0)] : [(0,-s)])
        case 2: return Self.knight.compactMap{dx,dy in
            guard let leg=off(a,abs(dx)==2 ? dx/2:0,abs(dy)==2 ? dy/2:0),cells[leg]==0 else{return nil}
            return off(a,dx,dy)
        }
        case 3: return Self.diag.compactMap{dx,dy in
            guard let e=off(a,dx,dy),cells[e]==0,let b=off(a,2*dx,2*dy),(s==1 ? b/9>=5:b/9<=4) else{return nil}
            return b
        }
        case 4: return Self.orth.flatMap{ray(a,$0,true)}
        case 5: return near(a,Self.diag).filter(palace)
        case 6:
            var out=near(a,Self.orth).filter(palace)
            for d in [(0,1),(0,-1)] { if let b=ray(a,d,true).last,cells[b] == -s*6 {out.append(b)} }
            return out
        default:
            var out:[Int]=[]
            for (dx,dy) in Self.orth {
                var screen=false,q=off(a,dx,dy)
                while let b=q {
                    if cells[b] != 0 {
                        if screen {if cells[b]*s<0 {out.append(b)};break}
                        screen=true
                    } else if !screen {out.append(b)}
                    q=off(b,dx,dy)
                }
            }
            return out
        }
    }
    func attacked(_ square:Int,by attacker:Int)->Bool {
        var z=self;z.side=attacker
        return z.cells.indices.contains{z.cells[$0]*attacker>0 && z.royal($0,attacking:true).contains(square)}
    }
    func checked(_ s:Int)->Bool {guard let k=cells.firstIndex(of:6*s) else{return true};return attacked(k,by:-s)}
    mutating func royalMove(_ a:Int,_ b:Int,_ promote:Int=5) {
        let piece=cells[a],t=abs(piece)
        if kind==2 {
            if t==1 && b==ep && cells[b]==0 {cells[b+side*w]=0}
            ep = t==1 && abs(a-b)==2*w ? (a+b)/2 : -1
            if t==6 {
                castle &= side==1 ? 12:3
                if abs(a-b)==2 {let r=b>a ? a+3:a-4;cells[(a+b)/2]=cells[r];cells[r]=0}
            }
            for (sq,bit) in [(63,1),(56,2),(7,4),(0,8)] where a==sq || b==sq {castle &= ~bit}
        }
        cells[a]=0;cells[b] = kind==2 && t==1 && (b<8 || b>=56) ? side*promote:piece
    }
    func royalMoves(_ a:Int)->[Move] {
        var out:[Move]=[]
        for b in royal(a) where cells[b]*side<=0 && abs(cells[b]) != 6 {
            let promotes = kind==2 && abs(cells[a])==1 && (b<8 || b>=56)
            for p in (promotes ? [5,4,3,2]:[5]) {
                var z=self;z.royalMove(a,b,p)
                if !z.checked(side) {out.append(Move(a,b,p))}
            }
        }
        if kind==2 && a==(side==1 ? 60:4) && abs(cells[a])==6 && !checked(side) {
            for d in [-1,1] {
                let bit=(side==1 ? 1:4)*(d==1 ? 1:2),r=a+(d==1 ? 3:-4)
                if castle & bit != 0 && cells[r]==4*side && cells[a+d]==0 && cells[a+2*d]==0 && (d==1 || cells[a-3]==0) {
                    var mid=self;mid.royalMove(a,a+d)
                    var end=self;end.royalMove(a,a+2*d)
                    if !mid.checked(side) && !end.checked(side) {out.append(Move(a,a+2*d))}
                }
            }
        }
        return out
    }
}
