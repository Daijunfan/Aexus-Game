import Foundation
import OldGamesArcadeCore

final class Climber: StudioGame {
    private var body=Orb(V(124,411)),head=V(191,410),anchor:V?,angle=0.8,best=0.0
    private var ridges:[(V,V)]=[]
    private var end:Double { (ridges.last?.1.x ?? 924)-24 }
    override init(_ l:Int){super.init(l);var p=V(0,463);for j in 0..<5+min(5,level){let x=Double(j)*150+170,y=463-Double(j)*39-Double((j*level)%3)*9;ridges.append((p,V(x,p.y)));ridges.append((V(x,p.y),V(x,y)));p=V(x,y)};ridges.append((p,p+V(150,0)))}
    override var stateKey:String{"\(body.p.key):\(head.key):\(anchor != nil)"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        let cam=max(0,body.p.x-380),mouse=i.mouse+V(cam,0)
        if i.dx != 0{angle+=i.dx*0.043}else if (mouse-body.p).length>4 && (i.drag || i.mouse.x != 480 || i.mouse.y != 270){angle=atan2(mouse.y-body.p.y,mouse.x-body.p.x)}
        let arm=V(cos(angle),sin(angle))*88
        if i.fire || i.pressed.contains(.alt){anchor=nil}
        if let point=anchor {
            let dest=point-arm
            body.v=body.v*0.77+(dest-body.p)*0.13
            if (dest-body.p).length>115 || (i.held.contains(.alt)) {anchor=nil}
        }
        body.fall(0.11)
        for (a,b) in ridges {_=body.hit(a,b,22,0.08)}
        body.v.x*=0.992;body.p.x=max(23,body.p.x)
        let desired=body.p+arm;head=desired
        if !i.held.contains(.alt) && anchor==nil {
            for (a,b) in ridges {let n=nearest(desired,a,b);if (desired-n).length<13 {cue(287,0.065,2,0.09);anchor=n;break}}
        }
        if let point=anchor{head=point}
        best=max(best,body.p.x);score=Int(best/8)
        if body.p.x>end{outcome = .won}else if body.p.y>590{outcome = .lost}
    }
    override func draw(_ c:Canvas){
        hills(c,0xb8b4ab,0xa29993,0x817d78);let cam=max(0,body.p.x-380);let off=V(cam,0)
        for (a,b) in ridges where a.x != b.x { c.poly([a-off,b-off,V(b.x-cam,540),V(a.x-cam,540)],0x504c48);c.stroke(a-off,b-off,4,0xd4ad79);for j in 0..<3{let p=a-off+(b-a)*(Double(j+1)/4);c.stroke(p+V(2,10),p+V(17,22),2,0x6a625a)} }
        c.stroke(V(end-cam,47),V(end-cam,238),3,0xe4c595);c.poly([V(end-cam,47),V(end-cam+40,56),V(end-cam,69)],0xe58560)
        let p=body.p-off;c.disc(p,22,0x313c43);c.stroke(p+V(-18,-8),p+V(18,-8),4,0x82979d);c.disc(p+V(0,-16),10,0xcf9274);c.disc(p+V(1,-31),9,0xe2ac85);c.wood(p+V(3,-16),head-off,5);c.stroke(head-off+V(-10,2),head-off+V(10,-2),8,0x535e65)
        plate(c,"Summit / Hammer","攀越岩台  "+String(score)+" m",0xe7b47e)
    }
}
final class Aqueduct: StudioGame {
    private let cols=52,rows=25,cell=16.0,origin=V(64,105)
    private var grid:[Int],water:[Int]=[],remaining=95,delivered=0,frame=0, drain=0, cursor=V(400,260),prior:V?
    private var quota:Int { 26+level*3 }
    override init(_ l:Int){grid=Array(repeating:1,count:52*25);super.init(l);drain=27+(level*3)%18
        for y in 0..<rows{for x in 0..<cols{
            if y<4 && x<15{grid[y*cols+x]=0}
            if x==0 || x==cols-1 || (y==rows-1 && abs(x-drain)>2){grid[y*cols+x]=2}
            if y==9+level%4 && x>19 && x<23+level{grid[y*cols+x]=2}
            if abs(x-drain)<=2 && y>=rows-3{grid[y*cols+x]=0}
        }}
    }
    override var stateKey:String{"\(grid.filter{$0==1}.count):\(delivered):\(water.prefix(8))"}
    private func dig(_ p:V){let x=Int(floor((p.x-origin.x)/cell)),y=Int(floor((p.y-origin.y)/cell))
        for yy in (y-1)...(y+1) where yy>=0 && yy<rows {for xx in (x-1)...(x+1) where xx>0 && xx<cols-1 {let k=yy*cols+xx;if grid[k]==1{grid[k]=0}}}
    }
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return};frame+=1
        if i.drag { let prev=prior ?? i.mouse, delta=i.mouse-prev, n=max(1,Int(delta.length/7));for j in 0...n{dig(prev+delta*(Double(j)/Double(n)))};prior=i.mouse;cursor=i.mouse } else {prior=nil;cursor=cursor+V(i.dx,i.dy)*2.5;if i.held.contains(.action){dig(cursor)}}
        guard frame%4==0 else{return}
        var occupied=Set(water)
        if remaining>0 && !occupied.contains(cols+6){water.append(cols+6);occupied.insert(cols+6);remaining-=1}
        var next:[Int]=[]
        for k in water.sorted(by:>) {let y=k/cols,x=k%cols;occupied.remove(k)
            if y==rows-1 && abs(x-drain)<=2 {delivered+=1;if delivered%4==1{cue(380+Double(delivered%5)*81,0.07,0,0.09)};continue}
            let d=(x+frame/4)%2==0 ? 1:-1
            let offsets=[cols,cols+d,cols-d,d,-d]
            let new=offsets.map{k+$0}.first{n in n>=0 && n<grid.count && grid[n]==0 && !occupied.contains(n)} ?? k
            occupied.insert(new);next.append(new)
        }
        water=next;score=delivered*10
        if delivered>=quota{outcome = .won}else if frame>120*150 || (remaining==0 && water.count+delivered<quota){outcome = .lost}
    }
    override func draw(_ c:Canvas){
        c.rect(0,0,960,540,0x284b52);c.rect(origin.x-6,origin.y-6,Double(cols)*cell+12,Double(rows)*cell+12,0x77918a)
        for y in 0..<rows{for x in 0..<cols{let k=y*cols+x,p=origin+V(Double(x)*cell,Double(y)*cell)
            let tile:UInt32=grid[k]==2 ? 0x738184 : grid[k]==1 ? ((x*3+y*7)%9<3 ? 0xb1835a:0xbc9066) : 0x3d6264
            c.rect(p.x,p.y,cell,cell,tile)
            if grid[k]==1 && (x*11+y*17)%13==0{c.disc(p+V(8,8),2,0xd0a67c)}
        }}
        for k in water{let p=origin+V(Double(k%cols)*cell+8,Double(k/cols)*cell+8);c.disc(p,9,0x6ed1e0);c.disc(p+V(-2,-3),3,0xbcebe5)}
        c.rect(origin.x+Double(drain-2)*cell,origin.y+Double(rows)*cell-4,cell*5,9,0xa8c8a4)
        c.ring(cursor,18,2,0xf6edc8);plate(c,"Waterworks / trench","水箱  "+String(delivered)+" / "+String(quota),0x8adddf)
    }
}
final class GooBridge: StudioGame {
    private var nodes:[Orb]=[Orb(V(192,407)),Orb(V(238,453)),Orb(V(258,365))]
    private var edges:[(Int,Int,Double)]=[],aim=V(356,344),stock=0,escaped=0,phase=0,trips=0
    private var pipe:V { V(650+Double(level)*14,238-Double(level%4)*11) }
    override init(_ l:Int){super.init(l);stock=16+level
        for (a,b) in [(0,1),(1,2),(0,2)]{edges.append((a,b,(nodes[a].p-nodes[b].p).length))}
    }
    override var stateKey:String{"\(nodes.count):\(nodes.last?.p.key ?? "empty"):\(escaped):\(stock)"}
    override func step(_ i:InputFrame){
        guard outcome == .playing else{return}
        if i.dx != 0 || i.dy != 0 {aim=aim+V(i.dx,i.dy)*3}else if i.mouse.x != 480 || i.mouse.y != 270 {aim=i.mouse}
        if i.fire && stock>0 {
            let near=nodes.indices.filter{ (nodes[$0].p-aim).length<161 }.sorted{(nodes[$0].p-aim).length<(nodes[$1].p-aim).length}
            if near.count>=2 && (nodes[near[0]].p-aim).length>23 {
                cue(233+Double(nodes.count%8)*34,0.11,1);let id=nodes.count;nodes.append(Orb(aim));stock-=1
                for j in near.prefix(3){edges.append((j,id,(nodes[j].p-aim).length))}
            }
        }
        let old=nodes.map{$0.p}
        for j in 2..<nodes.count{nodes[j].fall(0.032)}
        for _ in 0..<6{for (a,b,l) in edges {let d=nodes[b].p-nodes[a].p,delta=d.unit*(d.length-l)
            if a>=2{nodes[a].p=nodes[a].p+delta*0.5};if b>=2{nodes[b].p=nodes[b].p-delta*(a<2 ? 1:0.5)}
        }}
        for j in 2..<nodes.count{nodes[j].p.y=min(490,nodes[j].p.y);nodes[j].v=(nodes[j].p-old[j])*0.93}
        if nodes.contains(where:{($0.p-pipe).length<66}){trips+=1;if trips%24==0 && stock>0 {escaped+=1;stock-=1}}
        phase+=1;score=escaped*100+nodes.count-3
        if escaped>=3 {outcome = .won}else if stock+escaped<3 || phase>120*180 {outcome = .lost}
    }
    override func draw(_ c:Canvas){
        hills(c,0xc9bba0,0xb6a490,0xa1947a);c.rect(0,473,960,67,0x675e52);c.poly([V(0,389),V(170,380),V(271,451),V(317,490),V(0,490)],0x555646)
        c.stroke(pipe+V(0,-105),pipe,32,0x56665b);c.stroke(pipe+V(-21,0),pipe+V(21,0),12,0x738674)
        for (a,b,_) in edges{c.stroke(nodes[a].p,nodes[b].p,7,0x353c32);c.stroke(nodes[a].p,nodes[b].p,2,0x74826b)}
        for n in nodes{c.disc(n.p,12,0x303a31);c.disc(n.p+V(-4,-3),3,0xe8ead5);c.disc(n.p+V(4,-3),3,0xe8ead5)}
        for j in 0..<min(stock,16){let p=V(43+Double(j%8)*19,451-Double(j/8)*18);c.disc(p,9,0x353d32);c.disc(p+V(2,-3),2,0xf2e8c8)}
        c.ring(aim,12,2,0xeee5b6);plate(c,"Goo / truss","库存 "+String(stock)+"    管道 "+String(escaped)+" / 3",0xc8d39a)
    }
}
