import Foundation
import CoreGraphics

public struct TileMap {
    public let columns, rows: Int
    public let size: CGFloat
    private var tiles: [UInt8]
    public init(columns: Int, rows: Int, size: CGFloat, fill: UInt8 = 0) {
        precondition(columns > 0 && rows > 0 && size > 0)
        self.columns = columns; self.rows = rows; self.size = size
        tiles = Array(repeating:fill,count:columns*rows)
    }
    public subscript(_ x: Int, _ y: Int) -> UInt8 {
        get { guard (0..<columns).contains(x),(0..<rows).contains(y) else { return 0 }; return tiles[y*columns+x] }
        set { guard (0..<columns).contains(x),(0..<rows).contains(y) else { return }; tiles[y*columns+x] = newValue }
    }
    /// Resolve each axis at crossed tile boundaries, including a displacement greater than one tile.
    public func move(_ body: CGRect, dx: CGFloat, dy: CGFloat, solid: (UInt8)->Bool) -> CGRect {
        var result = body
        func hit(_ probe: CGRect) -> Bool {
            let minX=Int(floor(probe.minX/size)), maxX=Int(floor((probe.maxX-0.0001)/size))
            let minY=Int(floor(probe.minY/size)), maxY=Int(floor((probe.maxY-0.0001)/size))
            guard minX<=maxX,minY<=maxY else { return false }
            for y in minY...maxY { for x in minX...maxX where solid(self[x,y]) { return true } }; return false
        }
        for axis in 0...1 {
            var left = axis == 0 ? dx:dy
            while abs(left)>0.0001 {
                let shift = max(-size,min(size,left))
                let next = result.offsetBy(dx:axis == 0 ? shift:0,dy:axis == 1 ? shift:0)
                if hit(next) {
                    let edge: CGFloat = axis == 0 ? (shift>0 ? next.maxX:next.minX) : (shift>0 ? next.maxY:next.minY)
                    let limit = shift>0 ? floor((edge-0.0001)/size)*size : ceil((edge+0.0001)/size)*size
                    let correction = limit-edge
                    result = next.offsetBy(dx:axis == 0 ? correction:0,dy:axis == 1 ? correction:0); break
                }
                result = next; left -= shift
            }
        }
        return result
    }
}
extension Canvas {
    /// Index zero is transparent. Each other index selects an RGB swatch.
    public func sprite(_ pixels: [UInt8], columns: Int, palette: [UInt32], x: Double, y: Double, scale: Double = 1) {
        guard columns > 0,scale > 0 else { return }
        for (index,pixel) in pixels.enumerated() where pixel > 0 && Int(pixel) <= palette.count {
            rect(x+Double(index%columns)*scale,y+Double(index/columns)*scale,scale,scale,palette[Int(pixel)-1])
        }
    }
}
public struct ParticleBurst {
    private struct Spark {
        var x,y,vx,vy,life: Double
        let color: UInt32
    }
    private var sparks = [Spark]()
    public init() {}
    public mutating func emit(x: Double, y: Double, count: Int, color: UInt32, speed: Double = 3) {
        for i in 0..<min(128,max(0,count)) {
            let a=Double(i)*2.39996, v=speed*(0.45+Double((i*13)%17)/24)
            sparks.append(Spark(x:x,y:y,vx:cos(a)*v,vy:sin(a)*v,life:1,color:color))
        }
    }
    public mutating func step() {
        for i in sparks.indices { sparks[i].x += sparks[i].vx; sparks[i].y += sparks[i].vy; sparks[i].vy += 0.08; sparks[i].life -= 0.027 }
        sparks.removeAll { $0.life <= 0 }
    }
    public func draw(_ c: Canvas) {
        for s in sparks { c.circle(s.x,s.y,0.5+s.life*2,s.color,s.life) }
    }
    public static func shake(ticksRemaining: Int, strength: Double) -> CGPoint {
        let t=Double(max(0,ticksRemaining)), a=min(1,t/16)*strength
        return CGPoint(x:sin(t*2.91)*a,y:cos(t*3.71)*a)
    }
}
