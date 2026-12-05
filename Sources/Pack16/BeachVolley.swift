import Foundation
import OldGamesArcadeCore

let p16game12 = Cartridge("pack16-12","沙滩排球","Beach Volleyball","体育竞技",
    "左右移位，上键起跳，空格发球或垫传，副键扣杀。网前起跳可拦网。与搭档在三次触球内回球，先到目标分且领先两分获胜。",
    make:{ BeachDoubles($0) }, demo:{ t in
        InputFrame(held:t>18 && t<61 ? [.right] : [],pressed:t==5 ? [.action] : [])
    })

private final class BeachDoubles: SportsAudioBank, ArcadeGame {
    struct Player {
        var x: Double
        var y=426.0, vy=0.0
        var swinging=0
    }
    let level: Int
    var athletes=[Player(x:202),Player(x:390),Player(x:573),Player(x:785)]
    var bx=208.0, by=347.0, vx=0.0, vy=0.0
    var points=[0,0], serve=0, ready=true, delay=0
    var touches=0, last = -1, team = -1, guardTicks=0, hits=0
    var frame=0
    var banner="按空格发球"
    var outcome=Outcome.playing
    var goal: Int { [5,7,9][level-1] }
    var score: Int { points[0] }
    var stateKey: String {
        "\(points)|\(ready)|\(touches)|\(last)|\(Int(bx)),\(Int(by))|\(athletes.map { Int($0.x) })|\(Int(athletes[0].y))"
    }
    init(_ n:Int) { level=max(1,min(3,n)) }
    func jump(_ n:Int) {
        if athletes[n].y>=425 { athletes[n].vy = -4.5 }
    }
    func follow(_ n:Int,_ target:Double,_ speed:Double) {
        let lo = n < 2 ? 68.0 : 501.0
        let hi = n < 2 ? 459.0 : 892.0
        let delta = max(lo,min(hi,target))-athletes[n].x
        athletes[n].x += max(-speed,min(speed,delta))
    }
    func award(_ winner:Int,_ why:String) {
        tone(winner == 0 ? 622.25 : 220, 0.17)
        points[winner]+=1
        if points[winner]>=goal && points[winner]-points[1-winner]>=2 { outcome = winner==0 ? .won : .lost }
        serve=winner; ready=true; delay=70; touches=0; last = -1; team = -1
        banner=why + (winner == 0 ? " · 我方得分" : " · 对方得分")
        athletes=[Player(x:202),Player(x:390),Player(x:573),Player(x:785)]
        bx=winner==0 ? 208 : 785; by=347; vx=0; vy=0
    }
    func launch() {
        ready=false
        tone(210, 0.09, voice: 2)
        let server=serve==0 ? 0 : 3
        let dest=serve==0 ? 744.0 : (level==1 ? 230.0 : 332.0)
        bx=athletes[server].x
        by=athletes[server].y-77
        let duration=168.0
        vx=(dest-bx)/duration
        vy=(350-by)/duration-0.048*duration/2
        last=server; team=serve; touches=1; hits=1; guardTicks=21
        athletes[server].swinging=17
        banner="发球过网"
    }
    func shot(_ n:Int,_ target:Double,_ apexTime:Double,_ reason:String) {
        let side=n<2 ? 0 : 1
        if team != side { touches=0; last = -1 }
        if last==n { award(1-side,"连续触球"); return }
        touches+=1
        if touches>3 { award(1-side,"四次触球"); return }
        tone(apexTime < 58 ? 150 : 265, 0.07, voice: 2)
        last=n; team=side; hits+=1; guardTicks=16
        athletes[n].swinging=20
        vy = -apexTime*0.048
        // Solve the descending intersection with a receiver's shoulder.
        let time=apexTime + sqrt(max(4,apexTime*apexTime+2*(354-by)/0.048))
        vx=(target-bx)/max(4,time)
        banner=reason
    }
    func playable(_ n:Int) -> Bool {
        let a=athletes[n]
        return abs(bx-a.x)<48 && by >= a.y-109 && by <= a.y-16 && guardTicks==0
    }
    func step(_ i:InputFrame) {
        guard outcome == .playing else { return }
        frame=(frame+1)%36000
        if i.held.contains(.left) { follow(0,athletes[0].x-3,2.25) }
        if i.held.contains(.right) { follow(0,athletes[0].x+3,2.25) }
        if i.pressed.contains(.up) { jump(0) }
        for n in athletes.indices {
            let newY = athletes[n].y + athletes[n].vy
            athletes[n].y=min(426,newY)
            if newY>=426 { athletes[n].vy=0 } else { athletes[n].vy+=0.09 }
            athletes[n].swinging=max(0,athletes[n].swinging-1)
        }
        if ready {
            if delay>0 { delay-=1; return }
            bx=athletes[serve==0 ? 0 : 3].x
            by=athletes[serve==0 ? 0 : 3].y-70
            if serve==1 || i.pressed.contains(.action) || i.pressed.contains(.click) { launch() }
            return
        }
        let old=bx
        bx+=vx; by+=vy; vy+=0.048; guardTicks=max(0,guardTicks-1)
        if ((old<480 && bx>=480) || (old>480 && bx<=480)) && by>=272 && by<430 {
            vx = -vx*0.21; bx=old; vy=max(0.3,vy)
            banner="触网"
        }
        if bx<58 || bx>902 { award(team==0 ? 1 : 0,"回球出界"); return }
        if by>=431 { award(bx<480 ? 1 : 0,"排球落地"); return }
        let player=athletes[0]
        if playable(0) && bx < 491 {
            let block=player.y<397 && bx>440 && team==1 && by<279
            if block {
                shot(0,640,21,"网前拦截")
            } else if i.pressed.contains(.alt) || i.pressed.contains(.secondary) {
                let airborne=player.y<395
                shot(0,i.held.contains(.left) ? 538 : 855,airborne ? 31 : 96,airborne ? "跳起扣杀" : "后场高球")
            } else if i.pressed.contains(.action) || i.pressed.contains(.click) {
                if team != 0 || touches<2 { shot(0,athletes[1].x,59,"垫传给搭档") }
                else { shot(0,784,98,"第三次回球") }
            }
        }
        guard !ready else { return }
        let landingTime = max(0,(-vy + sqrt(max(0,vy*vy+0.096*(357-by))))/0.048)
        let target = bx+vx*min(190,landingTime)
        let leftForecast = target<480 && (bx<480 || vx<0)
        let partnerBall = leftForecast && (target>=330 || (team==0 && last==0 && target>280))
        follow(1,partnerBall ? target : 381,1.65)
        if partnerBall && by<323 && vy>0 && abs(bx-athletes[1].x)<45 && bx>360 { jump(1) }
        if bx<478 && playable(1) && last != 1 && (partnerBall || abs(player.x-bx)>60) {
            if team != 0 && by>315 { shot(1,min(440,max(95,player.x)),64,"搭档一传") }
            else { shot(1,hits%2==0 ? 841 : 608,athletes[1].y<391 ? 48 : 99,"搭档攻球") }
        }
        guard !ready else { return }
        let attack = bx>478 || target>484
        let receiver = target<670 ? 2 : 3
        for n in 2...3 {
            let home = n==2 ? 563.0 : 775.0
            follow(n,attack && n==receiver ? target : home,0.92+0.36*Double(level))
            if attack && n==receiver && bx<632 && by<317 && vy>0 && abs(bx-athletes[n].x)<49 { jump(n) }
            if bx>479 && playable(n) && last != n && (n==receiver || abs(athletes[receiver].x-bx)>53) {
                if team != 1 && hits%3 != 0 { shot(n,athletes[n==2 ? 3 : 2].x,61,"对手组织进攻") }
                else {
                    let far = player.x < 260 ? 405.0 : 118.0
                    let aim = level==1 ? 225+90*sin(Double(hits)) : far
                    shot(n,aim,athletes[n].y<393 ? 50 : 99,"对手回球")
                }
                break
            }
        }
    }
    func person(_ c:Canvas,_ n:Int) {
        let a=athletes[n], x=a.x, y=a.y
        let facing=n<2 ? 1.0 : -1.0
        let shirt:UInt32 = n<2 ? (n==0 ? 0x137a90 : 0x2696a4) : (n==2 ? 0xc84e42 : 0xe46b45)
        let skin:UInt32 = n%2==0 ? 0xc58759 : 0xe5af7d
        let airborne=y<420
        c.line(x-10,432,x+12,432,5,0xb88d56,0.65)
        c.line(x-5,y-26,x-9,y-14,6,skin)
        c.line(x-9,y-14,x-(airborne ? 17 : 13),y-2,5,skin)
        c.line(x+4,y-26,x+9,y-14,6,skin)
        c.line(x+9,y-14,x+(airborne ? 15 : 7),y,5,skin)
        c.line(x,y-53,x,y-29,15,shirt)
        c.rect(x-9,y-31,18,8,0x263c50)
        c.circle(x,y-66,10,skin)
        c.line(x-7,y-72,x+7,y-72,6,0x443b3a)
        c.line(x-8,y-69,x+9,y-69,2,n<2 ? 0xe1c44b : 0xffeee2)
        let raised=a.swinging>0 || airborne
        c.line(x+facing*4,y-52,x+facing*13,y-(raised ? 67 : 46),5,skin)
        c.line(x+facing*13,y-(raised ? 67 : 46),x+facing*(raised ? 16 : 21),y-(raised ? 83 : 51),4,skin)
        c.line(x-facing*5,y-52,x-facing*13,y-(raised ? 65 : 42),5,skin)
        c.text("\(n%2+1)",x-3,y-50,11,0xffffff)
    }
    func draw(_ c:Canvas) {
        c.rect(0,0,960,540,0x89d3d3)
        c.circle(772,126,39,0xffdb92)
        c.rect(0,221,960,82,0x4ba5ac)
        for j in 0..<21 {
            let x=Double(j)*51-9
            c.line(x,239+Double(j%3)*14,x+27,239+Double(j%3)*14,2,0xbbded3)
        }
        c.rect(0,300,960,240,0xf0cd8d)
        for j in 0..<58 {
            let x=Double((j*163)%955), y=308+Double((j*73)%204)
            c.line(x,y,x+4,y-1,1,0xc7a16b)
        }
        c.line(58,438,902,438,3,0xfbfbda)
        c.line(58,438,89,405,2,0xf9edbf)
        c.line(902,438,871,405,2,0xf9edbf)
        c.line(469,280,485,273,4,0xe7e7d5)
        for row in 0..<8 {
            let y=275+Double(row)*10
            c.line(467,y+7,488,y,1,0x556d69)
        }
        for j in 0..<4 { let x=467+Double(j)*7; c.line(x,282-Double(j)*2,x,351-Double(j)*2,1,0x65706b) }
        c.line(468,281,468,414,5,0x7c7465)
        c.line(488,273,488,430,5,0xf6eee0)
        for j in athletes.indices { person(c,j) }
        c.circle(bx+2,by+3,11,0xbea075,0.65)
        c.circle(bx,by,11,0xffedac)
        c.line(bx-8,by-5,bx+4,by+8,4,0x448fa6)
        c.line(bx-3,by-9,bx+9,by+3,3,0xeb9651)
        c.text(banner,63,475,18,0x594e3e)
        c.text("触球  \(touches)/3",763,475,17,0x594e3e)
        p16HUD(c,"沙滩排球",level,score,"海岸双人赛    \(points[0])  :  \(points[1])    /    \(goal)分",0xf0c06f)
        p16Result(c,outcome)
    }
}
