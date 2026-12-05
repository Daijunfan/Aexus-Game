import Foundation
import OldGamesArcadeCore

final class RoboBoard: ArcadeGame, ArcadeAudioSource {
    let sound = CampaignSound()
    func drainAudioEvents() -> [ArcadeTone] { sound.drain() }
    struct Turret {
        let kind: Int
        var rank = 1, delay = 0, flash = 0
        var target = CampaignPoint(0,0)
    }
    struct Bot {
        var cell: Int, dest: Int
        var point: CampaignPoint
        let air: Bool, heavy: Bool
        var hull: Int
        var slow = 0
    }
    let cols=13, rows=6
    let tile=57.0, left=31.0, top=100.0
    var stage=1, cursor=28, kit=0, charge=83, shields=8, wave=1, kills=0
    var launch=330, interval=0, reserve=0, serial=0, notice=0
    var barricades: Set<Int> = []
    var towers: [Int:Turret]=[:], bots: [Bot]=[], distance: [Int:Int]=[:]
    var outcome = Outcome.playing
    let prices=[15,22,20]
    var inRow: Int { [2,4,1][stage-1] }
    var outRow: Int { [2,1,4][stage-1] }
    var gate: Int { outRow*cols+cols-1 }
    var score: Int { kills*95+charge+(outcome == .won ? shields*170:0) }
    var stateKey: String {
        let placements=towers.keys.sorted().compactMap { i in towers[i].map { "\(i)-\($0.kind)-\($0.rank)" } }
        return "\(wave):\(shields):\(charge):\(kills):\(placements):\(bots.map { $0.cell })"
    }
    init(_ level: Int) { reset(level) }
    func reset(_ level: Int) {
        stage=max(1,min(3,level)); cursor=inRow*cols+2; kit=0; charge=83; shields=8
        wave=1; kills=0; launch=330; interval=0; reserve=6+stage
        serial=0; notice=0; bots.removeAll(); towers.removeAll()
        barricades=[Set([5,68]),Set([17,30,60,61]),Set([18,31,44,36,49])][stage-1]
        distance=field(blocking:nil)
        let entry=inRow*cols
        bots=[Bot(cell:entry,dest:entry,point:center(entry),air:false,heavy:false,hull:15)]
        outcome = .playing
    }
    func center(_ cell: Int) -> CampaignPoint {
        .init(left+(Double(cell%cols)+0.5)*tile,top+(Double(cell/cols)+0.5)*tile)
    }
    func neighbors(_ cell: Int) -> [Int] {
        var options: [Int]=[]
        if cell%cols < cols-1 { options.append(cell+1) }
        if cell/cols < rows-1 { options.append(cell+cols) }
        if cell/cols > 0 { options.append(cell-cols) }
        if cell%cols > 0 { options.append(cell-1) }
        return options
    }
    func field(blocking: Int?) -> [Int:Int] {
        var result=[gate:0], queue=[gate], head=0
        while head<queue.count {
            let cell=queue[head]; head+=1
            for n in neighbors(cell) where n != blocking && towers[n]==nil && !barricades.contains(n) && result[n]==nil {
                result[n]=(result[cell] ?? 0)+1; queue.append(n)
            }
        }
        return result
    }
    func build() {
        if var t=towers[cursor] {
            let cost=10*t.rank
            if t.rank<3 && charge>=cost { charge-=cost; t.rank+=1; towers[cursor]=t }
            return
        }
        guard cursor != gate && cursor != inRow*cols && !barricades.contains(cursor) && charge>=prices[kit] else { return }
        let ground=bots.filter { !$0.air }
        guard !ground.contains(where:{ $0.cell==cursor || $0.dest==cursor }) else { notice=140; return }
        let trial=field(blocking:cursor)
        guard trial[inRow*cols] != nil && ground.allSatisfy({trial[$0.dest] != nil && trial[$0.cell] != nil}) else { notice=140; return }
        charge-=prices[kit]; towers[cursor]=Turret(kind:kit); distance=trial; sound.cue([390,480,570][kit],0.08,0.15,1)
    }
    func sell() {
        guard let t=towers.removeValue(forKey:cursor) else { return }
        charge+=prices[t.kind]*2/3 + (t.rank-1)*7; distance=field(blocking:nil); sound.cue(230,0.08,0.12,0)
    }
    func step(_ input: InputFrame) {
        let k=input.pressed
        guard outcome == .playing else {
            if k.contains(.action) { reset(outcome == .won ? stage%3+1 : stage) }
            return
        }
        if k.contains(.left) && cursor%cols>0 { cursor-=1 }
        if k.contains(.right) && cursor%cols<cols-1 { cursor+=1 }
        if k.contains(.up) && cursor>=cols { cursor-=cols }
        if k.contains(.down) && cursor<(rows-1)*cols { cursor+=cols }
        if k.contains(.alt) { kit=(kit+1)%4 }
        if k.contains(.click) || k.contains(.secondary) {
            if input.x>=left && input.x<left+Double(cols)*tile && input.y>=top && input.y<top+Double(rows)*tile {
                cursor=Int((input.y-top)/tile)*cols+Int((input.x-left)/tile)
                if k.contains(.secondary) || kit==3 { sell() } else { build() }
            } else if input.x>=789 && input.x<=947 && input.y>=115 && input.y<355 {
                kit=Int((input.y-115)/60)
            } else if input.x>=789 && input.y>=373 && input.y<=420 { launch=0 }
        }
        if k.contains(.action) { if kit==3 { sell() } else { build() } }
        notice=max(0,notice-1)
        if launch>0 { launch-=1; return }
        interval-=1
        if reserve>0 && interval<=0 {
            let air=(serial+wave)%5==0, heavy=(serial+stage)%4==0 && !air
            let cell=inRow*cols
            bots.append(.init(cell:cell,dest:cell,point:center(cell),air:air,heavy:heavy,hull:(heavy ? 24 : 11)+wave*4+stage*2))
            serial+=1; reserve-=1; interval=max(55,116-wave*7-stage*3)
        }
        for slot in towers.keys.sorted() {
            guard var t=towers[slot] else { continue }
            t.delay-=1; t.flash=max(0,t.flash-1)
            let muzzle=center(slot), range=[127.0,144,224][t.kind]+Double(t.rank*5)
            if t.delay<=0, let target=bots.indices.filter({
                bots[$0].hull>0 && (t.kind==2 ? bots[$0].air : !bots[$0].air) && bots[$0].point.distance(muzzle)<=range
            }).min(by:{ bots[$0].point.distance(center(gate)) < bots[$1].point.distance(center(gate)) }) {
                sound.cue([135,740,310][t.kind],0.045,0.065,t.kind)
                t.target=bots[target].point; t.flash=15; t.delay=[31,61,49][t.kind]
                bots[target].hull -= [2,2,5][t.kind]+t.rank
                if t.kind==1 { bots[target].slow=180 }
            }
            towers[slot]=t
        }
        for i in bots.indices.reversed() {
            var b=bots[i]
            if b.hull<=0 { kills+=1; charge+=b.heavy ? 7:5; bots.remove(at:i); continue }
            let destination: CampaignPoint
            if b.air { destination=center(gate) }
            else {
                if b.cell==b.dest, let best=neighbors(b.cell).filter({ distance[$0] != nil }).min(by:{
                    (distance[$0] ?? 999)<(distance[$1] ?? 999)
                }) { b.dest=best }
                destination=center(b.dest)
            }
            let d=b.point.distance(destination)
            let speed=(b.air ? 1.15 : (b.heavy ? 0.62:0.87))*(b.slow>0 ? 0.45:1.0)
            b.slow=max(0,b.slow-1)
            if d<=speed {
                b.point=destination; b.cell=b.dest
                if b.air || b.cell==gate { shields=max(0,shields-(b.heavy ? 2:1)); bots.remove(at:i); continue }
            } else {
                b.point.x+=(destination.x-b.point.x)*speed/d; b.point.y+=(destination.y-b.point.y)*speed/d
            }
            bots[i]=b
        }
        if shields==0 { outcome = .lost }
        else if reserve==0 && bots.isEmpty {
            if wave==4 { outcome = .won }
            else { wave+=1; reserve=5+wave+stage; launch=310; interval=0; charge+=17 }
        }
    }
    func draw(_ c: Canvas) {
        let neon: [UInt32]=[0xf9bd65,0x79d8fa,0xc9a0fe,0xef937e]
        c.rect(0,0,960,540,0x172731)
        c.rect(21,90,761,362,0x344c55)
        for cell in 0..<(cols*rows) {
            let p=center(cell), x=p.x-tile/2, y=p.y-tile/2
            c.rect(x+1,y+1,tile-2,tile-2,(cell+cell/cols)%2==0 ? 0x243b43:0x2a424a)
            c.circle(x+5,y+5,1.4,0x627778)
            if barricades.contains(cell) {
                c.rect(x+7,y+9,43,40,0x506169)
                for j in 0..<3 { c.line(x+12,y+15+Double(j*10),x+44,y+15+Double(j*10),3,0x293c45) }
            }
        }
        var preview=inRow*cols
        for _ in 0..<(cols*rows) {
            let p=center(preview); c.circle(p.x,p.y,2.7,0x96d8ab)
            guard preview != gate,let next=neighbors(preview).first(where:{ (distance[$0] ?? 999)<(distance[preview] ?? 999) }) else { break }
            let q=center(next); c.line(p.x,p.y,q.x,q.y,2,0x96d8ab,0.40); preview=next
        }
        for slot in towers.keys.sorted() {
            guard let t=towers[slot] else { continue }
            let p=center(slot), color=neon[t.kind]
            c.rect(p.x-19,p.y-17,38,34,0x10222b); c.rect(p.x-16,p.y-14,32,28,0x597177)
            c.circle(p.x,p.y,12,color)
            let angle=t.flash>0 ? atan2(t.target.y-p.y,t.target.x-p.x) : -0.7
            let dx=cos(angle), dy=sin(angle)
            if t.kind==2 {
                for side in [-5.0,5.0] { c.line(p.x-side*dy,p.y+side*dx,p.x+18*dx-side*dy,p.y+18*dy+side*dx,5,0x483d5c) }
            } else {
                c.line(p.x,p.y,p.x+21*dx,p.y+21*dy,t.kind==1 ? 8:5,0x354752)
            }
            for i in 0..<t.rank { c.rect(p.x-10+Double(i*7),p.y+14,4,3,color) }
            if t.flash>0 { c.line(p.x+18*dx,p.y+18*dy,t.target.x,t.target.y,2,color,Double(t.flash)/15) }
        }
        for b in bots {
            let x=b.point.x, y=b.point.y
            if b.air {
                CampaignArt.polygon(c,[.init(x-15,y-13),.init(x+15,y),.init(x-15,y+13),.init(x-8,y)],0xcdb2ff)
                c.line(x-12,y,x-21,y,3,0xf5ac8c)
            } else {
                let w=b.heavy ? 15.0:11
                c.rect(x-w,y-10,2*w,20,0x362c34); c.rect(x-w+2,y-6,2*w-4,12,b.slow>0 ? 0x81cfeb:0xd88764)
                c.circle(x+4,y,3,0xffdda0)
            }
        }
        let cur=center(cursor)
        for sx in [-1.0,1.0] { for sy in [-1.0,1.0] {
            c.line(cur.x+24*sx,cur.y+24*sy,cur.x+15*sx,cur.y+24*sy,2,0xf9e9a0)
            c.line(cur.x+24*sx,cur.y+24*sy,cur.x+24*sx,cur.y+15*sy,2,0xf9e9a0)
        } }
        c.rect(0,0,960,68,0x10212b); c.text("机械塔防",24,12,27,0xe5f4ea)
        c.text(["装配厂","中转仓","裂隙工场"][stage-1],180,23,16,0x92bdb7)
        c.text("电力  \(charge)      护盾  \(shields)      波次  \(wave)/4",528,20,18,0xe2dec2)
        for i in 0..<4 {
            let y=115+Double(i*60)
            c.rect(790,y,155,47,kit==i ? 0x425561:0x293c47); c.rect(790,y,4,47,neon[i])
            c.text(["机炮   15","冰塔   22","防空   20","拆除回收"][i],806,y+11,17,neon[i])
        }
        c.rect(790,373,155,46,0x234d49); c.text(launch>0 ? "提前放行" : "运输中",817,385,18,0xa2debd)
        c.text(notice>0 ? "此处会堵住运输线，请保留通路" : "绿点为地面路线，飞行器会直穿阵地",27,469,16,notice>0 ? 0xff997e:0xbad1c7)
        c.text("点击建造或升级 · 右键拆除 · 方向键选格 · 行动键确认 · 副键切换",27,501,15,0x95b3b4)
        CampaignArt.screen(c,outcome,"货运通道已封锁","防线被突破")
    }
}
