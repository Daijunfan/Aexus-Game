import Foundation
import CoreGraphics
import OldGamesArcadeCore

struct V {
    var x, y: Double
    init(_ x: Double = 0, _ y: Double = 0) { self.x=x; self.y=y }
    static func +(a: V, b: V) -> V { V(a.x+b.x,a.y+b.y) }
    static func -(a: V, b: V) -> V { V(a.x-b.x,a.y-b.y) }
    static func *(a: V, s: Double) -> V { V(a.x*s,a.y*s) }
    var length: Double { hypot(x,y) }
    var unit: V { self * (1/max(0.00001,length)) }
    func dot(_ b: V) -> Double { x*b.x+y*b.y }
    var key: String { "\(Int(x.rounded())),\(Int(y.rounded()))" }
}
func clamp(_ v: Double,_ lo: Double,_ hi: Double) -> Double { min(hi,max(lo,v)) }
func nearest(_ p: V,_ a: V,_ b: V) -> V { let d=b-a; return a+d*clamp((p-a).dot(d)/max(1,d.dot(d)),0,1) }
struct Orb {
    var p: V, v: V
    init(_ p: V,_ v: V = V()) { self.p=p; self.v=v }
    mutating func fall(_ g: Double) { v.y += g; p=p+v }
    @discardableResult mutating func hit(_ a: V,_ b: V,_ r: Double,_ bounce: Double) -> Bool {
        let close=nearest(p,a,b), d=p-close
        guard d.length < r else { return false }
        let n=d.length < 0.00001 ? V(0,-1) : d.unit
        p=close+n*r
        let speed=v.dot(n)
        if speed < 0 { v=v-n*((1+bounce)*speed) }
        return true
    }
}
extension InputFrame {
    var mouse: V { V(x,y) }
    var fire: Bool { !pressed.isDisjoint(with: [.action,.click]) }
    var drag: Bool { held.contains(.click) || pressed.contains(.click) }
    var dx: Double { (held.contains(.right) ? 1.0 : 0) - (held.contains(.left) ? 1.0 : 0) }
    var dy: Double { (held.contains(.down) ? 1.0 : 0) - (held.contains(.up) ? 1.0 : 0) }
}
extension Canvas {
    func stroke(_ a: V,_ b: V,_ width: Double,_ color: UInt32) { line(a.x,a.y,b.x,b.y,width,color) }
    func disc(_ p: V,_ r: Double,_ color: UInt32) { circle(p.x,p.y,r,color) }
    func poly(_ points: [V],_ rgb: UInt32) {
        guard let a=points.first else {return}
        context.beginPath(); context.move(to: CGPoint(x:a.x,y:a.y))
        for p in points.dropFirst(){ context.addLine(to:CGPoint(x:p.x,y:p.y)) }
        context.closePath(); context.setFillColor(color(rgb)); context.fillPath()
    }
    func jewel(_ p: V,_ r: Double,_ rgb: UInt32) {
        poly([p+V(0,-r),p+V(r,0),p+V(0,r),p+V(-r,0)],rgb)
        poly([p+V(0,-r),p,p+V(-r,0)],0xffe8a7)
    }
    func ring(_ p: V,_ r: Double,_ width: Double,_ rgb: UInt32) {
        context.setStrokeColor(color(rgb)); context.setLineWidth(width)
        context.strokeEllipse(in: CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2))
    }
    func cloud(_ p: V,_ r: Double,_ rgb: UInt32) {
        disc(p,r,rgb);disc(p+V(r,2),r*1.3,rgb);disc(p+V(r*2.2,3),r*0.85,rgb)
    }
    func wood(_ a: V,_ b: V,_ w: Double) {
        stroke(a,b,w,0x704532);stroke(a+V(0,-2),b+V(0,-2),w*0.58,0xd79d5a)
        disc(a,w*0.12,0x5d443e);disc(b,w*0.12,0x5d443e)
    }
}
class StudioGame: ArcadeGame, ArcadeAudioSource {
    private var tones:[ArcadeTone]=[]
    func cue(_ hz:Double,_ seconds:Double,_ voice:Int,_ volume:Double=0.13){
        if tones.count<6 {tones.append(ArcadeTone(hz,seconds,volume,voice))}
    }
    func drainAudioEvents()->[ArcadeTone]{let ready=tones;tones.removeAll(keepingCapacity:true);return ready}
    let level: Int
    var score=0
    var outcome: Outcome = .playing
    init(_ level: Int) { self.level=max(1,min(level,12)) }
    var stateKey: String { "\(score) \(outcome)" }
    func step(_ input: InputFrame) {}
    func draw(_ c: Canvas) {}
    func plate(_ c: Canvas,_ small: String,_ heading: String,_ color: UInt32) {
        c.rect(24,22,284,60,0x122333,0.94);c.rect(24,22,4,60,color)
        c.text(small.uppercased()+"  /  0"+String(level),40,29,11,color)
        c.text(heading,40,46,20,0xfff6db)
    }
    func hills(_ c: Canvas,_ sky: UInt32,_ far: UInt32,_ near: UInt32) {
        c.rect(0,0,960,540,sky)
        for i in 0..<6 { let x=Double(i)*218-68; c.poly([V(x-100,458),V(x+95,182+Double((i*31)%77)),V(x+260,458)],far) }
        for i in 0..<8 { let x=Double(i)*151-30; c.poly([V(x-100,483),V(x+65,310+Double((i*41)%65)),V(x+200,483)],near) }
    }
}
