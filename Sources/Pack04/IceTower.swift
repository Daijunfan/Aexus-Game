import Foundation
import OldGamesArcadeCore

let iceTowerCart = Cartridge("pack04-15","敲冰块","Ice Climber","平台冒险",
    "左右移动，↑或主键顶冰跳跃，再穿洞登层。副键挥锤赶走补冰海豹。山顶跳抓飞鸟。二号玩家可随时加入。",
    make: { IceTower($0) }, demo: { t in
        var buttons: Set<Button> = t<39 ? [.right] : []
        var pressed: Set<Button> = []
        if t == 18 || t == 92 { pressed.insert(.action) }
        if t == 69 { buttons.insert(.alt) }
        return InputFrame(held:buttons,pressed:pressed)
    })

private final class IceTower: ArcadeGame, ArcadeAudioSource {
    private let chips = PlatformChips()
    func drainAudioEvents() -> [ArcadeTone] { chips.drain() }

    struct Climber {
        var x = 399.0, y = 425.0, vx = 0.0, vy = 0.0
        var facing = 1.0
        var landed = false
        var hammer = 0, shield = 0
    }
    struct Seal { var level: Int; var x, dir: Double; var sleep = 0 }
    struct Shard { var x, y, vy: Double }
    let stage: Int, floors: Int
    let startX = 160.0, width = 40.0, base = 451.0, spacing = 76.0
    var layers: [[Int]] = [], seals: [Seal] = [], shards: [Shard] = []
    var climbers = [Climber()]
    var camera = 0.0, lives = 3, cracks = 0, highest = 0, ticks = 0
    var score = 0, outcome = Outcome.playing
    var stateKey: String { "\(climbers.map { "\(Int($0.x)):\(Int($0.y))" }),\(highest),\(cracks),\(lives),\(score),\(layers)" }
    init(_ level: Int) {
        stage = min(3,max(1,level)); floors = 6+stage
        for r in 0...floors {
            var tiles = Array(repeating:1,count:16)
            for col in tiles.indices {
                if r == 0 || col == 0 || col == 15 { tiles[col] = 3 }
                else if (col+r*3+stage)%6==0 { tiles[col] = 3 }
                else if stage>1 && (col+r)%3==0 { tiles[col] = 2 }
            }
            layers.append(tiles)
            if r>0 && r<floors && (r+stage)%2==0 {
                seals.append(Seal(level:r,x:220+Double((r*59)%401),dir:r%2==0 ? 1 : -1))
            }
        }
    }
    func lineY(_ r: Int) -> Double { base-Double(r)*spacing }
    func column(_ x: Double) -> Int { Int(floor((x-startX)/width)) }
    var birdX: Double { 475+sin(Double(ticks)/(100-Double(stage*7)))*222 }
    func safeRespawn(_ p: inout Climber) {
        let floor = max(0,highest-1)
        let cells = layers[floor]
        let col = cells.indices.min { a,b in
            (cells[a] == 0 ? 1000 : abs(a-7)) < (cells[b] == 0 ? 1000 : abs(b-7))
        } ?? 0
        p.x = startX+(Double(col)+0.5)*width; p.y = lineY(floor)-16
        p.vy = 0; p.vx = 0; p.shield = 160; p.landed = true
    }
    func move(_ index: Int,_ f: InputFrame) {
        var p = climbers[index]
        let left: Button = index==0 ? .left : .p2Left, right: Button = index==0 ? .right : .p2Right
        let jump: Button = index==0 ? .action : .p2Action, up: Button = index==0 ? .up : .p2Up, alt: Button = index==0 ? .alt : .p2Alt
        let dir = (f.held.contains(right) ? 1.0 : 0)-(f.held.contains(left) ? 1.0 : 0)
        if dir != 0 { p.facing = dir }
        p.vx = min(2.15,max(-2.15,p.vx*(dir == 0 ? 0.91 : 0.98)+0.14*dir))
        p.shield = max(0,p.shield-1); p.hammer = max(0,p.hammer-1)
        if (f.pressed.contains(jump) || f.pressed.contains(up)) && p.landed {
            p.vy = -6.18; p.landed = false; chips.note(index==0 ? 331 : 417,0.065,1)
        }
        if p.hammer==0 && (f.held.contains(alt) || f.pressed.contains(alt)) { p.hammer = 29 }
        let oldY = p.y
        p.x = min(791,max(169,p.x+p.vx)); p.y += p.vy
        p.vy = min(7.5,p.vy+0.152); p.landed = false
        let col = column(p.x)
        for r in layers.indices where layers[r].indices.contains(col) && layers[r][col]>0 {
            let floor = lineY(r)
            if p.vy>=0 && oldY+15<=floor+0.2 && p.y+15>=floor {
                p.y = floor-15; p.vy = 0; p.landed = true
                if r>highest { chips.note(490+Double(r)*28,0.11,2); score += (r-highest)*160; highest = r }
                break
            }
            if p.vy<0 && oldY-15>=floor+13-0.1 && p.y-15<=floor+13 {
                if layers[r][col]<3 { layers[r][col] -= 1; cracks += 1; score += 30; chips.note(layers[r][col]==0 ? 845 : 425,0.08,3) }
                p.y = floor+28; p.vy = 1; break
            }
        }
        for i in seals.indices where seals[i].sleep==0 && abs(lineY(seals[i].level)-13-p.y)<24 {
            let d = (seals[i].x-p.x)*p.facing
            if p.hammer>=14 && d>(-6) && d<48 {
                seals[i].sleep = 280; score += 80; chips.note(178,0.08,0)
            } else if abs(d)<17 && p.shield==0 {
                lives -= 1; p.shield = 180; p.vx = -p.facing*2.7
            }
        }
        if p.shield == 0 && shards.contains(where:{abs($0.x-p.x)<12 && abs($0.y-p.y)<20}) {
            lives -= 1; p.shield = 150
        }
        if p.y+camera>550 { lives -= 1; safeRespawn(&p) }
        if lives<=0 { outcome = .lost }
        if outcome == .playing && abs(p.y-(lineY(floors)-76))<24 && abs(p.x-birdX)<34 {
            score += 700+lives*100; outcome = .won
        }
        climbers[index] = p
    }
    func step(_ f: InputFrame) {
        guard outcome == .playing else { return }
        ticks += 1
        let p2: Set<Button> = [.p2Up,.p2Left,.p2Right,.p2Action,.p2Alt]
        if climbers.count==1 && (!f.held.isDisjoint(with:p2) || !f.pressed.isDisjoint(with:p2)) {
            var partner = climbers[0]; partner.x = min(786,partner.x+23); climbers.append(partner)
        }
        for i in climbers.indices where outcome == .playing { move(i,f) }
        camera = max(camera,min(Double(floors)*spacing-35,Double(highest)*spacing-110))
        for i in seals.indices {
            if seals[i].sleep>0 { seals[i].sleep -= 1; continue }
            seals[i].x += seals[i].dir*(0.47+Double(stage)*0.14)
            if seals[i].x<184 || seals[i].x>776 { seals[i].dir *= -1 }
            let r = seals[i].level, col = column(seals[i].x)
            if layers[r].indices.contains(col),layers[r][col]==0 && ticks%4==0 {
                layers[r][col] = 1
            }
        }
        if highest>=2 && ticks%(401-stage*49)==0 {
            let sx = 195+Double((ticks/7*37)%550)
            shards.append(Shard(x:sx,y:60-camera,vy:0.25))
        }
        for i in shards.indices { shards[i].vy += 0.026; shards[i].y += shards[i].vy }
        shards.removeAll { $0.y+camera>545 }
    }
    func draw(_ c: Canvas) {
        c.rect(0,0,960,540,stage==1 ? 0x36557c : (stage==2 ? 0x4a4f80 : 0x28475f))
        c.circle(799,118,40,0xffedbf)
        for i in 0..<9 {
            let sx = Double(i)*148-100, sy = 148+Double(i*71%153)+camera*0.13
            c.line(sx-104,525,sx,sy,26,0x526a89); c.line(sx,sy,sx+129,532,26,0x526a89)
            c.line(sx-12,sy+29,sx,sy,9,0xbdd2df); c.line(sx,sy,sx+15,sy+29,9,0xbdd2df)
        }
        for r in layers.indices {
            let py = lineY(r)+camera
            if py<45 || py>536 { continue }
            for i in layers[r].indices where layers[r][i]>0 {
                let px = startX+Double(i)*width, t = layers[r][i]
                c.rect(px,py,39,13,t==3 ? 0x636c86 : (t==2 ? 0x5d9eb9 : 0x97d8e3))
                c.rect(px,py,39,3,t==3 ? 0xc5c9d6 : 0xedffff)
                if t != 3 { c.line(px+9,py+3,px+5,py+8,2,0xd6fbfb) }
                if (i+r)%4==0 { c.line(px+23,py+12,px+25,py+20,3,0xa5e2ef) }
            }
            c.text("\(r)",128,py-5,15,0xe0eff8)
        }
        let by = lineY(floors)-75+camera
        c.circle(birdX,by,10,0xbf704e)
        for s in [-1.0,1.0] {
            let tip = by-10+sin(Double(ticks)/12)*12
            c.line(birdX,by,birdX+s*18,tip,7,0x965b53)
            c.line(birdX+s*18,tip,birdX+s*33,tip+5,3,0xe4c09c)
        }
        c.line(birdX-5,by+7,birdX-5,by+15,3,0xffda6b)
        for e in seals where e.sleep==0 {
            let sy = lineY(e.level)+camera-8
            c.circle(e.x,sy,10,0xccd3e5); c.circle(e.x+e.dir*10,sy-5,7,0xe8f1f0)
            c.circle(e.x+e.dir*13,sy-6,2,0x34435b)
        }
        for shard in shards {
            let sy = shard.y+camera
            c.line(shard.x-3,sy-11,shard.x,sy+9,4,0xdfedff)
        }
        for (i,p) in climbers.enumerated() where p.shield==0 || p.shield%14<9 {
            let sy = p.y+camera, suit: UInt32 = i==0 ? 0x438acf : 0xcf6891
            c.circle(p.x-6,sy+12,5,0x514355); c.circle(p.x+7,sy+12,5,0x514355)
            c.rect(p.x-8,sy-3,17,15,suit); c.circle(p.x,sy-7,12,suit); c.circle(p.x+p.facing*2,sy-7,9,0xfff1cb)
            c.circle(p.x+p.facing*3,sy-6,6,0xe5a184); c.circle(p.x+p.facing*5,sy-7,1.5,0x403348)
            let hx = p.x+p.facing*(p.hammer>=14 ? 28 : 12), hy = sy+(p.hammer>=14 ? -3 : -19)
            c.line(p.x+p.facing*6,sy+3,hx,hy,4,0xad7a4d); c.rect(hx-7,hy-5,14,10,0x784c49)
        }
        c.rect(0,0,960,53,0x233349); c.text("ICE CLIMBER    /    山脊 0\(stage)",23,11,21,0xe8f7ff)
        c.text("高度   \(highest)/\(floors)",425,14,17,0xc5eff5)
        c.text("生命   \(max(0,lives))",649,14,17,0xffcfaa); c.text("\(score) 分",812,14,17,0xffffc8)
    }
}
