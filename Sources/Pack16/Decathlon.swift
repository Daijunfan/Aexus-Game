import Foundation
import OldGamesArcadeCore

let p16game14 = Cartridge("pack16-14", "十项全能", "Track & Field", "体育竞技",
    "左右交替踏步加速。跨栏时按主键起跳。跳跃和投掷项目在白线前按住主键调整角度，松开发力。每组包含十个项目，按总积分与资格线结算。", make: { Decathlon(level: $0) }, demo: { t in
        if t.isMultiple(of: 10) { let b: Button = (t/10).isMultiple(of: 2) ? .left : .right; return InputFrame(held:[b],pressed:[b]) }
        return InputFrame()
    })

private final class Decathlon: SportsAudioBank, ArcadeGame {
    enum Event: Int, CaseIterable {
        case sprint, longJump, shot, highJump, lap, hurdles, discus, pole, javelin, distance
        var title: String {
            switch self {
            case .sprint: return "100 米"
            case .longJump: return "跳远"
            case .shot: return "铅球"
            case .highJump: return "跳高"
            case .lap: return "400 米"
            case .hurdles: return "110 米栏"
            case .discus: return "铁饼"
            case .pole: return "撑竿跳"
            case .javelin: return "标枪"
            case .distance: return "1500 米"
            }
        }
        var race: Bool { self == .sprint || self == .lap || self == .hurdles || self == .distance }
        var throwing: Bool { self == .shot || self == .discus || self == .javelin }
        var bar: Bool { self == .pole || self == .highJump }
    }
    enum Stage { case approach, flight, result }
    let level: Int
    var event = Event.sprint, stage = Stage.approach
    var score = 0, outcome = Outcome.playing, seedTicks = 0
    var pos = 0.0, speed = 0.0, energy = 1.0, angle = 18.0, height = 0.0, rise = 0.0
    var flightX = 0.0, flightVX = 0.0, apex = 0.0, release = 0.0
    var feet = 0, cadenceAge = 100, lastFoot = 0, hurdle = 1, hits = 0, runningTicks = 0
    var holding = false, barred = false
    var lastResult = "", points = 0
    var goal: Int { 3400 + 600 * level }
    init(level: Int) { self.level = max(1,min(3,level)) }
    var stateKey: String {
        "\(event.rawValue):\(stage):\(Int(pos*10)),\(Int(speed*1000)),\(Int(height*10)),\(Int(flightX*10)),\(feet),\(hits),\(points),\(score)"
    }
    var trackLength: Double {
        switch event { case .distance: return 1500; case .lap: return 400; case .hurdles: return 110; default: return 100 }
    }
    var line: Double { event == .shot ? 13 : event == .discus ? 17 : event == .javelin ? 36 : 38 }
    var barHeight: Double { (event == .pole ? 3.5 : 1.55) + Double(level) * (event == .pole ? 0.24 : 0.12) }
    func settle(_ value: Int, _ text: String) {
        tone(value > 0 ? 659 : 165, 0.13)
        points = min(1000,max(0,value)); score += points
        stage = .result; seedTicks = 0; lastResult = text
    }
    func next() {
        guard let following = Event(rawValue:event.rawValue+1) else { outcome = score >= goal ? .won : .lost; return }
        event = following; stage = .approach
        pos=0; speed=0; energy=1; angle=18; height=0; rise=0; feet=0; lastFoot=0
        hits=0; hurdle=1; runningTicks=0; cadenceAge=100; flightX=0; apex=0; barred=false; holding=false
    }
    func step(_ input: InputFrame) {
        guard outcome == .playing else { return }
        if stage == .result {
            seedTicks += 1
            if seedTicks >= 150 || (seedTicks > 20 && input.pressed.contains(.action)) { next() }
            return
        }
        if stage == .flight {
            flightX += flightVX / 120
            rise -= 9.81 / 120; height += rise / 120; apex = max(apex,height)
            if event.bar && flightX >= line-release+1.3 && flightX-flightVX/120 < line-release+1.3 { barred = height < barHeight }
            if height <= 0 {
                let mark = max(0,flightX-(line-release))
                if event.bar {
                    let clear = !barred && flightX >= line-release+1.3 && apex >= barHeight
                    settle(clear ? Int(630 + min(360,(apex-barHeight)*230)) : 0,
                           clear ? String(format:"越杆成功   %.2f 米",barHeight) : "横杆落地")
                } else {
                    let par: Double
                    switch event { case .shot: par = 16; case .discus: par = 43; case .javelin: par = 58; default: par = 7 }
                    settle(Int(800 * mark / par),String(format:"有效成绩   %.2f 米",mark))
                }
            }
            return
        }
        cadenceAge += 1
        let foot = input.pressed.contains(.left) ? -1 : (input.pressed.contains(.right) ? 1 : 0)
        if foot != 0 && foot != lastFoot && cadenceAge >= 4 {
            let burst = cadenceAge < 9 ? 0.8 : 1.28
            speed = min(11.8,speed + burst * (0.60+0.40*energy)); feet += 1
            if event == .distance || event == .lap { energy = max(0,energy - (cadenceAge < 10 ? 0.032 : 0.009)) }
            tone(foot < 0 ? 90 : 119, 0.028, voice: 2)
            cadenceAge = 0; lastFoot = foot
        }
        if feet == 0 { return }
        runningTicks += 1
        energy = min(1,energy+0.00065)
        speed = max(0,speed - (event == .distance ? 0.044 : 0.065))
        if event.race {
            let scale = event == .distance ? 7.0 : (event == .lap ? 2.8 : 1.0)
            pos += speed*scale/120
            if event == .hurdles {
                if input.pressed.contains(.action) && height <= 0 { rise = 4.9; height = 0.01 }
                if height > 0 { rise -= 9.81/120; height = max(0,height+rise/120) }
                if hurdle <= 10 && pos >= 13.72 + Double(hurdle-1)*9.14 {
                    if height < 0.82 { hits += 1; speed *= 0.46 }
                    hurdle += 1
                }
            }
            if pos >= trackLength {
                let seconds = Double(runningTicks)*scale/120
                let baseline = trackLength/(event == .distance ? 7 : 9)
                settle(Int(825 * baseline/max(1,seconds)) - hits*22,String(format:"冲线   %.2f 秒",seconds))
            }
        } else {
            pos += speed/120
            let active = input.held.contains(.action) || input.pressed.contains(.action)
            if active { holding = true; angle = min(78,angle+0.62) }
            if holding && !active {
                if pos > line || pos < line-7 { settle(0,"起跳 / 出手位置犯规"); return }
                let multiplier: Double
                switch event {
                case .shot: multiplier=0.70
                case .discus: multiplier=1.46
                case .javelin: multiplier=1.83
                case .highJump: multiplier=0.55
                case .pole: multiplier=0.93
                default: multiplier=0.77
                }
                let v = (event.throwing ? 5.4 : 2.2) + speed * multiplier
                let a = angle * Double.pi/180
                tone(392, 0.075, voice: 1)
                release=pos; flightX=0; apex=0; height=event.throwing ? 1.7 : 0.8
                flightVX=v*cos(a); rise=v*sin(a); stage = .flight
            } else if pos > line { settle(0,"越过白线   本项犯规") }
        }
        if stage == .approach && runningTicks > Int((event.race ? trackLength/(event == .distance ? 7.0 : event == .lap ? 2.8 : 1.0)/3.8 : 19) * 120) {
            settle(0,"本项超时")
        }
    }
    func athlete(_ c: Canvas,_ x: Double,_ y: Double,_ tint: UInt32,_ cycle: Double,_ leap: Bool) {
        let k = leap ? 10 : sin(cycle)*11
        c.circle(x+2,y-44,6.6,0xCE976C)
        c.line(x+2,y-36,x-3,y-20,9,tint)
        c.line(x-3,y-20,x-5+k,y-11,4.8,0x25374B); c.line(x-5+k,y-11,x-5+k*0.7,y-1,4,0x26364A)
        c.line(x-3,y-20,x-4-k,y-11,4.8,0x334860); c.line(x-4-k,y-11,x-5-k*0.6,y-3,4,0x26364A)
        c.line(x+2,y-34,x+3-k,y-28,4,0xCE976C); c.line(x+3-k,y-28,x+8-k,y-33,3.5,0xCE976C)
    }
    func draw(_ c: Canvas) {
        c.rect(0,48,960,492,0xF3E8CC); c.rect(0,48,960,173,0x9ACDD0)
        c.circle(831,100,28,0xFFE2A0)
        for k in 0..<40 {
            let x=Double(k)*25
            c.rect(x,180 - Double((k*17)%39),24,70,0x648A8B)
            c.rect(x+4,187 - Double((k*17)%39),6,5,0xA3B8A9)
        }
        c.rect(0,213,960,50,0x536A68)
        for row in 0..<3 { for k in 0..<61 {
            let colors: [UInt32] = [0xCEA86D,0xB3BCA7,0x7A9691,0xC88D77]
            c.rect(Double(k*16+row*3),Double(219+row*12),7,5,colors[(k*3+row)%4])
        } }
        c.rect(0,261,960,56,0x71955F); c.rect(0,294,960,143,0xA8523B)
        for lane in 0..<4 { c.line(0,Double(312+lane*37),960,Double(312+lane*37),2,0xE8BFA2) }
        let origin = event.race ? max(0,pos-13) : max(0,(stage == .flight ? release+flightX : pos)-19)
        let sx: (Double)->Double = { 100 + ($0-origin)*18 }
        if event == .hurdles {
            for k in 0..<10 {
                let x=sx(13.72+Double(k)*9.14)
                c.rect(x,356,4,30,0xDDC8AE); c.rect(x-3,354,14,4,0xEFD3AB); c.rect(x-3,354,6,4,0x293E4F)
            }
        }
        if event.race {
            let goalX=sx(trackLength)
            c.rect(goalX,295,6,140,0xF5DFBC)
            let scale = event == .distance ? 7.0 : (event == .lap ? 2.8 : 1.0)
            athlete(c,sx(min(trackLength,Double(runningTicks)/120*scale*(6.1+Double(level)*0.7))),342,0x5B7885,Double(runningTicks)*0.13,false)
        } else {
            let lx=sx(line); c.rect(lx,349,5,37,0xFFFAE3)
            if event == .longJump { c.rect(lx+22,350,192,35,0xEAC792) }
            if event.bar {
                c.rect(lx+22,384-barHeight*32,4,barHeight*32,0xEEEEBD)
                c.rect(lx+23,382-barHeight*32,56,4,0xD36B50)
                c.rect(lx+58,370,87,17,0x758DB5)
            }
        }
        let flying = stage == .flight
        let runnerX = flying && !event.throwing ? release+flightX : pos
        athlete(c,sx(runnerX),386-(event.throwing ? 0 : height*32),0xEDBB4C,Double(feet)*1.3+Double(min(10,cadenceAge))*0.12,height>0)
        if event == .pole && !flying { c.line(sx(pos)-15,342,sx(pos)+65,310,3,0xF5DAB2) }
        if event.throwing {
            let x = flying ? sx(release+flightX) : sx(pos)+5, y = flying ? 386-height*22 : 345
            if event == .javelin { c.line(x-31,y+5,x+17,y-4,2.8,0xF6D78D) }
            else if event == .discus { c.rect(x-7,y-2,14,4,0x2D5D70) }
            else { c.circle(x,y,5,0x384E5F) }
        }
        c.rect(0,436,960,104,0x233A3B)
        c.text(stage == .result ? lastResult : (event.race ? String(format:"赛程   %.0f / %.0f 米",pos,trackLength) : String(format:"距线   %.1f 米     角度 %.0f°",max(0,line-pos),angle)),28,452,22,0xFBE4BA)
        c.text(stage == .result ? "本项积分  +\(points)" : "左右交替踏步    •    主键起跳 / 蓄角",28,499,16,0xC6DACA)
        c.text("速度",644,459,15,0xD3E5D3); c.rect(703,468,204,6,0x566C64); c.rect(703,468,speed/11.8*204,6,0xE4BC57)
        c.text("体能",644,490,15,0xD3E5D3); c.rect(703,498,204,6,0x566C64); c.rect(703,498,energy*204,6,0x87C59B)
        p16HUD(c,"十项全能",level,score,"\(event.rawValue+1) / 10    \(event.title)    •    达标 \(goal)",0xEDBC56)
        p16Result(c,outcome)
    }
}
