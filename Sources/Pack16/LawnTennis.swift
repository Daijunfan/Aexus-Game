import Foundation
import OldGamesArcadeCore

let p16game04 = Cartridge("pack16-04","网球","Tennis","体育竞技",
    "方向键沿场地移动。主键抛球，约半秒后再按发向对角发球区。主键平击，副键挑高；上网可截击。击球瞬间左右移步可改落点。每局须赢四分且领先两分。",make:{ LawnTennis($0) },demo:{ t in
        InputFrame(held: t > 58 ? [.left,.up] : [],pressed:t == 5 || t == 52 ? [.action] : [])
    })

private final class LawnTennis: SportsAudioBank, ArcadeGame {
    let level: Int
    var home = 0, away = 0, games = 0, opponentGames = 0, shots = 0, faults = 0
    var wait = 0, toss = 0, follow = 0, decision = 0, bounce = 0
    var px = 28.0, pz = -91.0, cx = -22.0, cz = 88.0, x = 28.0, z = -94.0, h = 9.0
    var vx = 0.0, vz = 0.0, vh = 0.0, travelX = 0.0, travelZ = 0.0
    var live = false, service = false, last = true, outcome = Outcome.playing
    var status = "主键抛球"
    var humanServes: Bool { (games+opponentGames).isMultiple(of:2) }
    var side: Double { (home+away).isMultiple(of:2) ? 1 : -1 }
    var score: Int { games*100 + home*10 }
    var stateKey: String { "\(games):\(opponentGames):\(home):\(away):\(faults):\(toss>0):\(Int(px*2)):\(Int(pz*2)):\(Int(x*2)):\(Int(z*2)):\(Int(h*2)):\(shots):\(live)" }
    init(_ n: Int) { level = min(3,max(1,n)); super.init() }
    func position() {
        px = side*28; pz = -93; cx = -side*26; cz = 91
        x = humanServes ? px : cx; z = humanServes ? -97 : 97; h = 10
        travelX = 0; travelZ = 0; toss = 0; shots = 0; service = false
    }
    func point(_ player: Bool, _ why: String) {
        if player { home += 1 } else { away += 1 }
        live = false; status = why; wait = 74; faults = 0
        if max(home,away) >= 4 && abs(home-away) >= 2 {
            if home > away { games += 1 } else { opponentGames += 1 }
            home = 0; away = 0
            if max(games,opponentGames) >= level { outcome = games > opponentGames ? .won : .lost }
            status = player ? "我方赢下本局" : "对方赢下本局"
        }
        position()
    }
    func fault() {
        if faults > 0 { point(!humanServes,"双误"); return }
        faults = 1; live = false; position(); status = "一发失误 · 二发"; wait = 43
    }
    func arc(_ tx: Double,_ tz: Double,_ t: Double) {
        vx = (tx-x)/t; vz = (tz-z)/t; vh = -h/t + 0.023*(t+1)/2
    }
    func deliver(_ direction: Double) {
        tone(260,0.07,voice: 1)
        live = true; last = humanServes; service = true; bounce = 0; shots = 1
        let f = humanServes ? 1.0 : -1.0
        x = humanServes ? px : cx; z = f * -98; h = max(6,Double(70-abs(toss-46))*0.24)
        let error = max(0,Double(abs(toss-46)-15))
        let tx = -side*f*(23+error*1.2) + direction*16
        arc(tx,f*(42+error*0.80),faults == 0 ? 69 : 81)
        toss = 0; follow = 18; status = "对角发球"
    }
    func hit(_ player: Bool,_ lob: Bool,_ aim: Double,_ offset: Double) {
        tone(lob ? 240 : 360,0.055,voice: 1)
        let volley = bounce == 0; service = false; bounce = 0; shots += 1; last = player
        let target: Double
        if player {
            target = min(58,max(-58,-x*0.60 + offset*1.6 + aim*33))
        } else {
            target = (px > 0 ? -1.0 : 1.0)*Double(25+level*4) + sin(Double(shots+games))*6
        }
        let deep = lob ? 82.0 : (volley ? 45.0 : 72.0 + min(17,abs(offset)*0.65))
        let flight = lob ? 123.0 : (volley ? 63.0 : 88.0)
        arc(target,player ? deep : -deep,flight)
        follow = 18; status = volley ? "网前截击" : (lob ? "上旋高球" : "底线平击")
    }
    func step(_ i: InputFrame) {
        guard outcome == .playing else { return }
        if wait > 0 { wait -= 1; return }
        let start = i.pressed.contains(.action) || i.pressed.contains(.click)
        let lift = i.pressed.contains(.alt) || i.pressed.contains(.secondary)
        let dx = (i.held.contains(.right) ? 1.0 : 0) - (i.held.contains(.left) ? 1.0 : 0)
        let dz = (i.held.contains(.up) ? 1.0 : 0) - (i.held.contains(.down) ? 1.0 : 0)
        follow = max(0,follow-1)
        if !live {
            if toss == 0 {
                h = 8; x = humanServes ? px : cx; z = humanServes ? -97 : 97
                if start || !humanServes { toss = 1; status = "抛球 · 等球升高再发" }
            } else {
                toss += 1; h = max(6,8+Double(toss)*0.41-Double(toss*toss)*0.0045)
                if (humanServes && (start || lift)) || (!humanServes && toss >= 46) { deliver(dx) }
                else if toss >= 95 { fault() }
            }
            return
        }
        let norm = max(1,hypot(dx,dz))
        travelX = 0.72*travelX + 0.26*dx/norm; travelZ = 0.72*travelZ + 0.26*dz/norm
        px = min(63,max(-63,px+travelX)); pz = min(-5,max(-110,pz+travelZ))
        let oldZ = z
        x += vx; z += vz; vh -= 0.023; h += vh
        if oldZ*z <= 0 && h < 4.6 {
            if service { fault() } else { point(!last,"挂网") }; return
        }
        if h <= 0 {
            if bounce > 0 { point(last,"两跳得分"); return }
            let inHalf = last ? z > 0 : z < 0
            let inside = inHalf && abs(x)<=50 && abs(z)<=94
            if service {
                let good = inside && abs(z)<=55 && (last ? x*side<0 : x*side>0)
                if !good { fault(); return }
            } else if !inside { point(!last,"出界"); return }
            tone(149,0.035,voice: 2)
            h = 0.1; vh = max(0.55,abs(vh)*0.75); vx *= 0.79; vz *= 0.74; bounce = 1
        }
        if !last && z < -2 && (!service || bounce>0) && abs(x-px)<13 && abs(z-pz)<15 && h<18 && (start || lift) {
            hit(true,lift,dx,x-px); return
        }
        decision += 1
        let attackNet = !service && level>1 && (shots+opponentGames)%4==0
        let desiredZ = attackNet ? 40.0 : 88.0
        let desiredX = last ? min(61,max(-61,x+vx*Double(13+level*4))) : -px*0.24
        let run = 0.42+Double(level)*0.11
        cx += max(-run,min(run,desiredX-cx)); cz += max(-run,min(run,desiredZ-cz))
        if last && z>3 && (!service || bounce>0) && abs(x-cx)<Double(8+level) && abs(z-cz)<12 && h<17 {
            hit(false,pz > -50 || (shots+away).isMultiple(of:5),0,x-cx)
        }
        if abs(z)>138 { point(bounce>0 ? last : !last,"底线得分") }
    }
    func project(_ a: Double,_ b: Double,_ height: Double = 0) -> (Double,Double) {
        (480+a*(3.65-b*0.006),285-b*1.73-height*2.2)
    }
    func points() -> String {
        let nums = ["0","15","30","40"]
        if home >= 3 && away >= 3 { return home == away ? "DEUCE" : (home>away ? "AD · 我方" : "AD · 对方") }
        return "\(nums[min(home,3)])  :  \(nums[min(away,3)])"
    }
    func draw(_ c: Canvas) {
        let field: UInt32 = level==1 ? 0x42865F : (level==2 ? 0xB56B47 : 0x427C9A)
        let edge: UInt32 = level==1 ? 0x304F41 : (level==2 ? 0x814B3A : 0x31586F)
        c.rect(0,0,960,540,edge); c.rect(0,50,960,37,0x24453C)
        for k in 0..<10 { c.rect(Double(24+k*98),62,62,2,0xC1BC8D) }
        func mark(_ ax: Double,_ az: Double,_ bx: Double,_ bz: Double,_ w: Double,_ ink: UInt32) {
            let p = project(ax,az), q = project(bx,bz); c.line(p.0,p.1,q.0,q.1,w,ink)
        }
        for r in -94...94 {
            let a = project(-60,Double(r)), b = project(60,Double(r))
            c.line(a.0,a.1,b.0,b.1,2.3,field)
            if (r+94)%20<10 { c.line(a.0,a.1,b.0,b.1,2.1,0xFFF4D4,0.035) }
        }
        let cream: UInt32 = 0xF1E9CD
        for a in [-60.0,-50,50,60] { mark(a,-94,a,94,2.0,cream) }
        for d in [-94.0,94] { mark(-60,d,60,d,2.4,cream) }
        for d in [-55.0,55] { mark(-50,d,50,d,1.7,cream) }; mark(0,-55,0,55,1.6,cream)
        func player(_ a: Double,_ z: Double,_ top: UInt32,_ isHome: Bool) {
            let p = project(a,z), f = isHome ? 1.0 : -1.0
            let swinging = follow>0 && last==isHome
            c.line(p.0-7,p.1+2,p.0+9,p.1+3,4,0x18372F,0.45)
            c.line(p.0-3,p.1-9,p.0-6,p.1,4,cream); c.line(p.0+3,p.1-9,p.0+7,p.1-1,4,cream)
            c.line(p.0,p.1-12,p.0,p.1-20,10,top)
            let ex = p.0 + f*(swinging ? 18 : 12), ey = p.1-(swinging ? 29 : 15)
            c.line(p.0,p.1-19,ex,ey,3,0xF1C3A1); c.line(ex,ey,ex+f*5,ey-4,2,cream)
            c.circle(ex+f*8,ey-8,6,0xD5DAC4); c.circle(ex+f*8,ey-8,4,0x60877C)
            c.circle(p.0,p.1-27,5,0xF0BE8F); c.line(p.0-5,p.1-31,p.0+6,p.1-31,3,cream)
        }
        player(cx,cz,0xF49D68,false)
        let left = project(-64,0), right = project(64,0)
        c.rect(left.0,left.1-11,right.0-left.0,11,0x253E37,0.70)
        for k in 0...70 { let nx = left.0+Double(k)*(right.0-left.0)/70; c.line(nx,left.1-11,nx,left.1,0.75,cream,0.6) }
        c.line(left.0,left.1-11,right.0,right.1-11,2,cream)
        for p in [left,right] { c.line(p.0,p.1-14,p.0,p.1+2,3,0xDAC596) }
        player(px,pz,0x93C8E7,true)
        let p = project(x,z,h), shadow = project(x,z)
        c.circle(shadow.0,shadow.1,3.4,0x24372D,0.56); c.circle(p.0,p.1,4.2,0xEFE96C)
        c.rect(0,490,960,50,0x203A37); c.text(status,38,504,15,0xF1DCAB)
        c.text("\(points())     ·     \(humanServes ? "我方发球" : "对方发球")",518,501,18,0xF2ECE0)
        p16HUD(c,"网球",level,score,"局数  \(games) – \(opponentGames)    ·    \(level) 局先胜",0xD5DC91); p16Result(c,outcome)
    }
}
