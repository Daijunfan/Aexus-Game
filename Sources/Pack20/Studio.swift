import Foundation
import CoreGraphics
import OldGamesArcadeCore

let night: UInt32 = 0x10172C
let ivory: UInt32 = 0xFFF4D6
let mint: UInt32 = 0x6DF3C1
let gold: UInt32 = 0xFFCC64
let red: UInt32 = 0xFF776C
let blue: UInt32 = 0x64B8FE
let lilac: UInt32 = 0xCD9DFF
let lanes: [Button] = [.left, .down, .up, .right]
let arrows = ["←", "↓", "↑", "→"]
let inks: [UInt32] = [red, blue, mint, gold]

extension Canvas {
    func panel(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ radius: Double,_ ink: UInt32,_ opacity: Double = 1) {
        context.setFillColor(color(ink,opacity))
        context.addPath(CGPath(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerWidth:radius,cornerHeight:radius,transform:nil))
        context.fillPath()
    }
    func ring(_ x: Double,_ y: Double,_ r: Double,_ width: Double,_ ink: UInt32,_ alpha: Double = 1) {
        context.setStrokeColor(color(ink,alpha)); context.setLineWidth(width)
        context.strokeEllipse(in: CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
    }
    func poly(_ points: [CGPoint],_ ink: UInt32) {
        guard let first = points.first else { return }
        context.beginPath(); context.move(to:first)
        for p in points.dropFirst() { context.addLine(to:p) }
        context.closePath(); context.setFillColor(color(ink)); context.fillPath()
    }
    func arrow(_ x: Double,_ y: Double,_ lane: Int,_ size: Double,_ ink: UInt32) {
        let rot = [-Double.pi/2, Double.pi, 0, Double.pi/2][lane]
        let shape = [(0.0,-1.0),(1.0,-0.05),(0.42,-0.05),(0.42,0.85),(-0.42,0.85),(-0.42,-0.05),(-1.0,-0.05)]
        poly(shape.map { CGPoint(x:x + ($0.0*cos(rot)-$0.1*sin(rot))*size,y:y + ($0.0*sin(rot)+$0.1*cos(rot))*size) },ink)
    }
}
class Session20: ArcadeGame, ArcadeAudioSource {
    private var sounds: [ArcadeTone] = []
    func tone(_ hz: Double,_ time: Double = 0.09,_ voice: Int = 0) {
        if sounds.count < 24 { sounds.append(ArcadeTone(hz,time,0.18,voice)) }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let output = sounds; sounds.removeAll(keepingCapacity: true); return output
    }
    let level: Int, period: Int
    var tick = 0, score = 0, combo = 0, misses = 0, hits = 0, progress = 0
    var outcome: Outcome = .playing
    var feedback = "", feedbackEnd = 0
    var stateKey: String { "\(score)|\(combo)|\(misses)|\(hits)|\(progress)|\(outcome.rawValue)" }
    init(_ level: Int) { self.level = min(3,max(1,level)); period = [64,53,44][min(3,max(1,level))-1] }
    func step(_ i: InputFrame) {}
    func draw(_ c: Canvas) {}
    func point(_ grade: String = "PERFECT",_ amount: Int = 100) {
        combo += 1; hits += 1; score += amount + min(25,combo-1)*2; flash(grade)
    }
    func miss(_ reason: String = "MISS") { misses += 1; combo = 0; flash(reason) }
    func flash(_ value: String) { feedback = value; feedbackEnd = tick + 72 }
    func grade(_ delta: Int) { point(abs(delta) <= 5 ? "PERFECT" : "GOOD",abs(delta) <= 5 ? 100 : 65) }
    func finish(_ threshold: Double = 0.55) { outcome = Double(hits)/Double(max(1,hits+misses)) >= threshold ? .won : .lost }
    func backdrop(_ c: Canvas,_ accent: UInt32,_ stageName: String,_ subtitle: String) {
        c.rect(0,0,960,540,night)
        for k in 0..<9 {
            c.line(Double(k*125-130),95,Double(k*125+175),467,1,accent,0.08)
        }
        c.panel(32,25,7,43,3,accent); c.text(stageName,54,19,31,ivory); c.text(subtitle,55,61,14,accent)
        c.panel(738,27,190,44,14,0x222D47); c.text(String(format:"%06d",score),762,32,26,ivory)
        c.rect(32,465,896,1,0x38445E)
        drawFooter(c,accent)
    }
    func drawFooter(_ c: Canvas,_ accent: UInt32) {
        c.text("STAGE 0\(level)",35,486,14,0xB6C0DA)
        c.text("CHAIN  ×\(combo)",153,481,20,ivory)
        if feedbackEnd > tick { c.text(feedback,420,483,20,feedback == "MISS" ? red : accent) }
        c.text("HIT  \(hits)     MISS  \(misses)",720,485,16,0xBAC4DE)
    }
    func counters(_ c:Canvas,_ sections:[(String,String,UInt32)]) {
        let width=896.0/Double(max(1,sections.count))
        for (j,s) in sections.enumerated() {
            let x=36+Double(j)*width
            if j>0 { c.rect(x-14,482,1,37,0x38445E) }
            c.text(s.0,x,476,13,0xBCC8DF); c.text(s.1,x,496,19,s.2)
        }
    }
    func accentTrack(_ notes:[Int],_ interval:Int,_ root:Double,_ voice:Int,_ volume:Double = 0.048) {
        guard tick%interval == 0, !notes.isEmpty else { return }
        let semitone = notes[(tick/interval)%notes.count]
        if semitone >= 0 && sounds.count < 24 {
            sounds.append(ArcadeTone(root*pow(2,Double(semitone)/12),min(0.36,Double(interval)/155),volume,voice))
        }
    }
    func hitButton(_ i: InputFrame,_ b: Button) -> Bool { i.pressed.contains(b) }
    func ready(_ i: InputFrame) -> Bool { i.pressed.contains(.action) || i.pressed.contains(.click) }
}
