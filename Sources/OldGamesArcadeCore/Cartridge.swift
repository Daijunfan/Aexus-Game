import Foundation
import CoreGraphics
import CoreText

/// The playfield is 960 × 540 points. Origin is at the upper left.
public enum Button: String, CaseIterable, Hashable, Sendable, Codable {
    case left, right, up, down, action, alt, click, secondary
    case p2Left, p2Right, p2Up, p2Down, p2Action, p2Alt
}
public struct InputFrame: Equatable, Sendable, Codable {
    public var held: Set<Button>
    public var pressed: Set<Button>
    public var x, y: Double
    public init(held: Set<Button> = [], pressed: Set<Button> = [], x: Double = 480, y: Double = 270) {
        self.held = held; self.pressed = pressed; self.x = x; self.y = y
    }
}
public enum Outcome: String, Sendable { case playing, won, lost, draw }
public protocol ArcadeGame: AnyObject {
    var score: Int { get }
    var outcome: Outcome { get }
    /// Encodes rule-relevant state (board, actor, inventory, etc). Exclude clocks and idle art.
    var stateKey: String { get }
    func step(_ input: InputFrame)
    func draw(_ c: Canvas)
}
public struct Cartridge: Sendable {
    public let id, title, english, category, instructions: String
    public let make: @Sendable (Int) -> any ArcadeGame
    /// Deterministic input sequence for the first 120 ticks on level 1.
    public let demo: @Sendable (Int) -> InputFrame
    public init(_ id: String, _ title: String, _ english: String, _ category: String, _ instructions: String,
                make: @escaping @Sendable (Int) -> any ArcadeGame, demo: @escaping @Sendable (Int) -> InputFrame) {
        self.id = id; self.title = title; self.english = english; self.category = category
        self.instructions = instructions; self.make = make; self.demo = demo
    }
}
public struct Canvas {
    public let context: CGContext
    public init(_ context: CGContext) { self.context = context }
    public func color(_ rgb: UInt32, _ alpha: Double = 1) -> CGColor {
        CGColor(srgbRed: Double((rgb >> 16) & 255)/255, green: Double((rgb >> 8) & 255)/255,
                blue: Double(rgb & 255)/255, alpha: alpha)
    }
    public func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ rgb: UInt32, _ alpha: Double = 1) {
        context.setFillColor(color(rgb, alpha)); context.fill(CGRect(x: x,y: y,width: w,height: h))
    }
    public func circle(_ x: Double, _ y: Double, _ radius: Double, _ rgb: UInt32, _ alpha: Double = 1) {
        context.setFillColor(color(rgb, alpha))
        context.fillEllipse(in: CGRect(x:x-radius,y:y-radius,width:2*radius,height:2*radius))
    }
    public func line(_ x: Double, _ y: Double, _ endX: Double, _ endY: Double, _ width: Double, _ rgb: UInt32, _ alpha: Double = 1) {
        context.setStrokeColor(color(rgb, alpha)); context.setLineWidth(width); context.setLineCap(.round)
        context.beginPath(); context.move(to: CGPoint(x:x,y:y)); context.addLine(to: CGPoint(x:endX,y:endY)); context.strokePath()
    }
    public func text(_ value: String, _ x: Double, _ y: Double, _ size: Double, _ rgb: UInt32) {
        let font = CTFontCreateWithName("HelveticaNeue-Medium" as CFString, size, nil)
        let attributes = [kCTFontAttributeName:font, kCTForegroundColorAttributeName:color(rgb)] as CFDictionary
        guard let str = CFAttributedStringCreate(nil, value as CFString, attributes) else { return }
        context.saveGState(); context.translateBy(x:x,y:y+size); context.scaleBy(x:1,y:-1)
        context.textMatrix = .identity; context.textPosition = .zero
        CTLineDraw(CTLineCreateWithAttributedString(str),context); context.restoreGState()
    }
}
