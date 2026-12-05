import Foundation

extension Table {
    func jumps(_ a:Int)->[Move] {
        let dirs=abs(cells[a])==2 ? Self.diag : [(-1,-side),(1,-side)]
        return dirs.compactMap{ dx,dy in
            guard let j=off(a,dx,dy),cells[j]*side<0,let b=off(j,dx,dy),cells[b]==0 else{return nil}
            return Move(a,b,j)
        }
    }
    func campDest(_ a:Int)->[Int] {
        var out=Set(near(a,Self.hex).filter{cells[$0]==0}),seen:Set<Int>=[a],stack=[a]
        while let i=stack.popLast() {
            for (x,y) in Self.hex {
                if let j=off(i,x,y),j != a,abs(cells[j])==1,let k=off(j,x,y),cells[k]==0,seen.insert(k).inserted {out.insert(k);stack.append(k)}
            }
        }
        return out.sorted()
    }
    func isMill(_ p:Int)->Bool {
        Self.mills.contains{line in line.contains(p) && line.allSatisfy{cells[$0]==cells[p]}}
    }
    func river(_ b:Int)->Bool {(3...5).contains(b/w) && [1,2,4,5].contains(b%w)}
    func ownDen(_ s:Int)->Int {s==1 ? 59:3}
    func trapped(_ b:Int,by s:Int)->Bool {near(ownDen(s),Self.orth).contains(b)}
    func animalMoves(_ a:Int)->[Move] {
        var out:[Move]=[]
        let rank=abs(cells[a])
        for (dx,dy) in Self.orth {
            guard var b=off(a,dx,dy) else{continue}
            if river(b) && rank != 1 {
                guard rank==6 || rank==7 else{continue}
                while river(b) && cells[b]==0 {guard let next=off(b,dx,dy) else{break};b=next}
                if river(b){continue}
            }
            if cells[b]*side>0 || b==ownDen(side){continue}
            if cells[b] != 0 {
                let victim=abs(cells[b])
                if river(a) != river(b){continue}
                if !trapped(b,by:side) {
                    if rank==8 && victim==1 {continue}
                    if victim>rank && !(rank==1 && victim==8){continue}
                }
            }
            out.append(Move(a,b))
        }
        return out
    }
    func legal()->[Move] {
        guard result==0 else{return []}
        let mine=cells.indices.filter{cells[$0]*side>0 && cells[$0] != 99},empty=cells.indices.filter{cells[$0]==0}
        switch kind {
        case 0,8:return empty.map{Move($0)}
        case 1:return empty.filter{go($0) != nil}.map{Move($0)} + [Move(-1)]
        case 2,3:return mine.flatMap{royalMoves($0)}
        case 4:return empty.filter{!flips($0).isEmpty}.map{Move($0)}
        case 5:
            if must>=0{return jumps(must)}
            let captures=mine.flatMap{jumps($0)}
            if !captures.isEmpty{return captures}
            return mine.flatMap{a in near(a,abs(cells[a])==2 ? Self.diag:[(-1,-side),(1,-side)]).filter{cells[$0]==0}.map{Move(a,$0)}}
        case 6:return mine.flatMap{a in campDest(a).map{Move(a,$0)}}
        case 7:return (0..<w).compactMap{x in (0..<h).reversed().map{$0*w+x}.first{cells[$0]==0}.map{Move($0)}}
        case 9:
            if must>=0 {
                let enemy=cells.indices.filter{cells[$0] == -side},outside=enemy.filter{!isMill($0)}
                return (outside.isEmpty ? enemy:outside).map{Move($0)}
            }
            if reserve[who]>0{return empty.map{Move($0)}}
            return mine.flatMap{a in
                if mine.count==3{return empty.map{Move(a,$0)}}
                var adjacent=Set<Int>()
                for line in Self.mills where line.contains(a) {
                    if let n=line.firstIndex(of:a) {
                        if n>0 {adjacent.insert(line[n-1])}
                        if n<2 {adjacent.insert(line[n+1])}
                    }
                }
                return adjacent.sorted().filter{cells[$0]==0}.map{Move(a,$0)}
            }
        case 10:return (who==0 ? Array(0..<6):Array(7..<13)).filter{cells[$0]>0}.map{Move($0)}
        case 11:return mine.flatMap{a in
            empty.filter{b in max(abs(a%w-b%w),abs(a/w-b/w))<=2}.map{Move(a,$0)}
        }
        case 12:
            if must>=0 {return Self.dirs.flatMap{ray(must,$0,false)}.map{Move($0)}}
            return mine.flatMap{a in Self.dirs.flatMap{ray(a,$0,false)}.map{Move(a,$0)}}
        case 13:return mine.flatMap{animalMoves($0)}
        default:return hits[who].indices.filter{hits[who][$0]==0}.map{Move($0)}
        }
    }
    func line(_ i:Int,_ side:Int)->Int {
        let axes=[(1,0),(0,1),(1,1),(1,-1)]
        return axes.map{dx,dy in
            var length=1
            for sign in [-1,1] {
                var p=off(i,dx*sign,dy*sign)
                while let j=p,cells[j]==side {length+=1;p=off(j,dx*sign,dy*sign)}
            }
            return length
        }.max() ?? 1
    }
    func bridges(_ s:Int)->Bool {
        var stack=cells.indices.filter{cells[$0]==s && (s==1 ? $0/w==0:$0%w==0)},seen=Set(stack)
        while let i=stack.popLast() {
            if s==1 ? i/w==h-1 : i%w==w-1 {return true}
            for j in near(i,Self.hex) where cells[j]==s && seen.insert(j).inserted{stack.append(j)}
        }
        return false
    }
    mutating func tally(_ x:Double,_ y:Double){result=x==y ? 2:(x>y ? 1:-1)}
    mutating func countDiscs(){tally(Double(cells.filter{$0==1}.count),Double(cells.filter{$0 == -1}.count))}
    mutating func scoreGo() {
        var area=[Double(cells.filter{$0==1}.count),Double(cells.filter{$0 == -1}.count)+6.5],seen=Set<Int>()
        for a in cells.indices where cells[a]==0 && !seen.contains(a) {
            let g=group(a,on:cells);seen.formUnion(g)
            let neighbors=Set(g.flatMap{near($0,Self.orth)}.map{cells[$0]}.filter{$0 != 0})
            if neighbors==[1] {area[0]+=Double(g.count)}
            if neighbors==[-1] {area[1]+=Double(g.count)}
        }
        tally(area[0],area[1])
    }
    mutating func play(_ m:Move) {
        let a=m.a,b=m.b,s=side
        ply+=1;last=b>=0 ? b:a
        var again=false
        switch kind {
        case 0,7:
            cells[a]=s
            if line(a,s)>=(kind==0 ? 5:4) {result=s}
            else if !cells.contains(0) {result=2}
        case 1:
            if a<0 {pass+=1;ko=[];if pass==2 {scoreGo()}}
            else if let (next,n)=go(a) {ko=cells;cells=next;captured[who]+=n;pass=0}
        case 2,3:royalMove(a,b,m.c<0 ? 5:m.c)
        case 4:
            for i in flips(a){cells[i]=s}; cells[a]=s
        case 5:
            cells[b]=cells[a];cells[a]=0;must = -1
            if m.c>=0 {cells[m.c]=0}
            let crown=abs(cells[b])==1 && b/w==(s==1 ? 0:h-1)
            if crown {cells[b]=2*s}
            if m.c>=0 && !crown && !jumps(b).isEmpty {must=b;again=true}
        case 6:
            cells[a]=0;cells[b]=s
            if cells.indices.filter({cells[$0]==s}).allSatisfy({s==1 ? $0/w<4:$0/w>12}) {result=s}
        case 8:cells[a]=s;if bridges(s) {result=s}
        case 9:
            if must>=0 {cells[a]=0;must = -1}
            else {
                let dest=b<0 ? a:b
                if b<0 {reserve[who]-=1} else {cells[a]=0}
                cells[dest]=s
                if isMill(dest) && cells.contains(-s) {must=dest;again=true}
            }
        case 10:
            var stones=cells[a],i=a;cells[a]=0
            let store=who==0 ? 6:13,opp=who==0 ? 13:6
            while stones>0 {i=(i+1)%14;if i==opp {continue};cells[i]+=1;stones-=1}
            last=i;again=i==store
            if (s==1 ? (0..<6).contains(i):(7..<13).contains(i)),cells[i]==1,cells[12-i]>0 {
                cells[store]+=1+cells[12-i];cells[i]=0;cells[12-i]=0
            }
            if cells[0..<6].allSatisfy({$0==0}) || cells[7..<13].allSatisfy({$0==0}) {
                for n in 0..<6 {cells[6]+=cells[n];cells[n]=0;cells[13]+=cells[7+n];cells[7+n]=0}
                tally(Double(cells[6]),Double(cells[13]))
            }
        case 11:
            if max(abs(a%w-b%w),abs(a/w-b/w))==2 {cells[a]=0}
            cells[b]=s
            for j in near(b,Self.dirs) where cells[j] == -s {cells[j]=s}
            if !cells.contains(0) || !cells.contains(-s) {countDiscs()}
        case 12:
            if must<0 {cells[b]=s;cells[a]=0;must=b;again=true}
            else {cells[a]=99;must = -1}
        case 13:cells[b]=cells[a];cells[a]=0;if b==ownDen(-s) {result=s}
        case 14:
            hits[who][a]=fleets[1-who][a]==0 ? 1:2
            if hits[who].filter({$0==2}).count==17 {result=s}
        default:break
        }
        if !again {side = -side}
        guard result==0 && !again else{return}
        if kind==9 && reserve[who]==0 && cells.filter({$0==side}).count<3 {result = -side;return}
        switch kind {
        case 2,3,5,6,9,12,13:
            if legal().isEmpty {result=kind==2 && !checked(side) ? 2:-side}
        case 4,11:
            if legal().isEmpty {side = -side;if legal().isEmpty {countDiscs()}}
        default:break
        }
    }
}
