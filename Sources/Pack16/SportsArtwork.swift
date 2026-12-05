import OldGamesArcadeCore

func p16HUD(_ c: Canvas, _ title: String, _ level: Int, _ score: Int, _ detail: String, _ accent: UInt32) {
    c.rect(0, 0, 960, 48, 0x111D28)
    c.rect(0, 45, 960, 3, accent)
    c.rect(21, 12, 4, 21, accent)
    c.text(title, 36, 9, 22, 0xFFF8E9)
    c.text(detail, 245, 13, 16, 0xDCE8EC)
    c.text("级别 \(level)   •   得分 \(score)", 740, 13, 16, 0xFFF2BF)
}

func p16Result(_ c: Canvas, _ outcome: Outcome) {
    guard outcome != .playing else { return }
    let label = outcome == .won ? "胜" : "终"
    let color: UInt32 = outcome == .won ? 0xB78332 : 0x83514D
    c.circle(922, 73, 17, color)
    c.text(label, 913, 61, 19, 0xFFF3CF)
}

class SportsAudioBank: ArcadeAudioSource {
    private var events: [ArcadeTone] = []

    func tone(_ frequency: Double, _ duration: Double, voice: Int = 0) {
        // Headless previews can advance without a sound consumer.
        guard events.count < 12 else { return }
        events.append(ArcadeTone(frequency, duration, 0.16, voice))
    }

    func drainAudioEvents() -> [ArcadeTone] {
        let pending = events
        events.removeAll(keepingCapacity: true)
        return pending
    }
}
