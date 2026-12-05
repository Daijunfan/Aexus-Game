import Foundation

extension Table {
    func priority(_ m:Move)->Int {
        let a=m.a,b=m.b,s=side
        let cell = b>=0 ? b:a
        // Reproducible tie breaks also vary the opening across opponent levels.
        let noise=abs(((a+2)*181+(b+1)*47+(ply+3)*53+stage*101)*673 % 239) % (stage==1 ? 43:(stage==2 ? 13:5))
        let centre=cell<0 ? 0 : w+h-abs(2*(cell%w)-w+1)-abs(2*(cell/w)-h+1)
        switch kind {
        case 0,7:
            let offense=line(a,s),block=line(a,-s),goal=kind==0 ? 5:4
            let offenseScore = offense>=goal ? 30000:offense*offense*12
            let defenseScore = block>=goal ? 16000:block*block*10
            return offenseScore+defenseScore+centre+noise
        case 1:
            if a<0 {
                if pass==1 || cells.filter({$0==0}).count<7 {return 100000}
                return -9999
            }
            guard let (after,taken)=go(a) else{return -9999}
            let libs=Set(group(a,on:after).flatMap{near($0,Self.orth)}.filter{after[$0]==0}).count
            let neighbors=near(a,Self.orth),friend=neighbors.filter{cells[$0]==s}.count
            let atari=neighbors.contains{ j in
                cells[j] == -s && after[j] != 0 && Set(group(j,on:after).flatMap{near($0,Self.orth)}.filter{after[$0]==0}).count==1
            }
            return taken*190+(atari ? 58:0)+(libs==1 ? -110:0)+(friend==neighbors.count ? -95:0)+min(libs,4)*4+centre+noise
        case 2,3:
            let weights=kind==2 ? [0,100,310,320,500,900,20000,0]:[0,100,360,200,750,200,20000,390]
            let victim=weights[abs(cells[b])],moving=weights[abs(cells[a])]
            var next=self;next.royalMove(a,b,m.c<0 ? 5:m.c)
            let risk=next.attacked(b,by:-s) ? moving:0
            let check=next.checked(-s) ? 45:0
            let promotion=kind==2 && abs(cells[a])==1 && abs(next.cells[b])>1 ? weights[abs(next.cells[b])]-100:0
            let develop=abs(cells[a])==2 && (a/w==0 || a/w==h-1) ? 18:0
            return victim*(stage>=3 ? 3:2)-risk*(stage>=2 ? 2:1)+check+promotion+develop+centre+noise
        case 4:
            let corner=(a%w==0 || a%w==w-1) && (a/w==0 || a/w==h-1)
            let edge=a%w==0 || a%w==w-1 || a/w==0 || a/w==h-1
            let danger=[0,w-1,w*(h-1),w*h-1].contains{cells[$0]==0 && near($0,Self.dirs).contains(a)}
            return (corner ? 1200:0)+(edge ? 42:0)+(danger ? -120:0)+flips(a).count*8+noise
        case 5:return (m.c>=0 ? 200:0)+((b/w)==(s==1 ? 0:7) ? 70:0)+(a/w-b/w)*s*7+centre+noise
        case 6:return (a/w-b/w)*s*65+abs(a/w-(s==1 ? 0:16))*3+centre+noise
        case 8:
            if bridgesAfter(a,s) {return 10000};if bridgesAfter(a,-s){return 9990}
            let contacts=near(a,Self.hex).filter{cells[$0]==s}.count
            let bridges=[(1,1),(-1,-1),(2,-1),(-2,1),(1,-2),(-1,2)]
            return min(2,contacts)*11+near(a,bridges).filter{cells[$0]==s}.count*14+centre*2+noise
        case 9:
            if must>=0{return Self.mills.filter{$0.contains(a) && $0.filter{cells[$0] == -s}.count==2}.count*40+noise}
            var z=self
            if b>=0 {z.cells[a]=0}
            z.cells[cell]=s;if z.isMill(cell){return 1000+noise}
            z.cells[cell] = -s;if z.isMill(cell){return 500+noise}
            return Self.mills.filter{$0.contains(cell) && $0.contains(where:{cells[$0]==s})}.count*20+noise
        case 10:
            var z=self;z.play(m)
            return (z.cells[s==1 ? 6:13]-cells[s==1 ? 6:13])*22+(z.side==s ? 50:0)+noise
        case 11:
            let clone=max(abs(a%w-b%w),abs(a/w-b/w))==1
            return near(b,Self.dirs).filter{cells[$0] == -s}.count*65+(clone ? 48:0)+centre+noise
        case 12:
            let block=near(cell,Self.dirs).filter{cells[$0] == -s}.count
            if must>=0{return block*80-near(cell,Self.dirs).filter{cells[$0]==s}.count*14+noise}
            return Self.dirs.flatMap{ray(b,$0,false)}.count+centre+block*10+noise
        case 13:
            if b==ownDen(-s){return 10000}
            return abs(cells[b])*65 + (a/w-b/w)*s*18 - abs(b%w-3)*4+noise
        default:
            let around=near(a,Self.orth).filter{hits[who][$0]==2}.count
            return around*100+((a/w+a%w)%2==0 ? 10:0)+noise
        }
    }
    func bridgesAfter(_ i:Int,_ s:Int)->Bool {var z=self;z.cells[i]=s;return z.bridges(s)}
}

struct BoardLayout {
    let t:Table
    var unit:Double {
        switch t.kind {case 6:return 25;case 8:return 34;case 9:return 58;case 10:return 61;default:return min(470.0/Double(t.w),434.0/Double(t.h))}
    }
    func point(_ i:Int)->(Double,Double) {
        let u=unit
        if t.kind==6 || t.kind==8 {
            let x=Double(i%t.w)-Double(t.w-1)/2,y=Double(i/t.w)-Double(t.h-1)/2
            return (316+(x+y/2)*u,267+y*u*0.866)
        }
        if t.kind==9 {let n=Table.nodes[i];return (316+Double(n.0-3)*u,267+Double(n.1-3)*u)}
        if t.kind==10 {
            if i==6{return (546,267)};if i==13{return (86,267)}
            return (163+Double(i<6 ? i:12-i)*u,i<6 ? 322:212)
        }
        return (316+(Double(i%t.w)-Double(t.w-1)/2)*u,267+(Double(i/t.w)-Double(t.h-1)/2)*u)
    }
    func pick(_ x:Double,_ y:Double)->Int? {
        var best:Int?,dist=unit*unit*0.63
        for i in t.cells.indices where !(t.kind==6 && t.cells[i]==99) {
            let (a,b)=point(i),d=(a-x)*(a-x)+(b-y)*(b-y)
            if d<dist {dist=d;best=i}
        }
        return best
    }
}
