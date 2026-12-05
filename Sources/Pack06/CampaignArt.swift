import Foundation
import CoreGraphics
import OldGamesArcadeCore

struct CampaignPoint {
    var x: Double
    var y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func distance(_ other: CampaignPoint) -> Double { hypot(x - other.x, y - other.y) }
}

final class CampaignSound {
    private var pending: [ArcadeTone] = []

    func cue(_ pitch: Double, _ seconds: Double, _ gain: Double, _ voice: Int) {
        if pending.count < 20 { pending.append(ArcadeTone(pitch, seconds, gain, voice)) }
    }

    func drain() -> [ArcadeTone] {
        let events = pending
        pending.removeAll(keepingCapacity: true)
        return events
    }
}

enum CampaignArt {
    static func polygon(_ c: Canvas, _ points: [CampaignPoint], _ color: UInt32) {
        guard let first = points.first else { return }
        let g = c.context
        g.beginPath()
        g.move(to: CGPoint(x: first.x, y: first.y))
        for point in points.dropFirst() { g.addLine(to: CGPoint(x: point.x, y: point.y)) }
        g.closePath()
        g.setFillColor(c.color(color))
        g.fillPath()
    }

    static func meter(_ c: Canvas, x: Double, y: Double, width: Double, value: Double, color: UInt32) {
        c.rect(x, y, width, 5, 0x202935)
        c.rect(x, y, width * max(0, min(1, value)), 5, color)
    }

    static func screen(_ c: Canvas, _ outcome: Outcome, _ won: String, _ lost: String) {
        guard outcome != .playing else { return }
        c.rect(0, 0, 960, 540, 0x0b1423, 0.76)
        c.rect(280, 196, 400, 130, 0x1b2838)
        c.rect(280, 196, 6, 130, outcome == .won ? 0x9cdbb0 : 0xeb896b)
        c.text(outcome == .won ? won : lost, 320, 220, 28, 0xffffff)
        c.text(outcome == .won ? "按行动键进入下一次挑战" : "按行动键重新挑战", 320, 277, 16, 0xd1dbe4)
    }
}
