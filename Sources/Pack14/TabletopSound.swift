import OldGamesArcadeCore

struct TabletopSound {
    private var events: [ArcadeTone] = []

    mutating func strike(_ frequency: Double, _ duration: Double, _ volume: Double, _ voice: Int) {
        if events.count < 8 { events.append(ArcadeTone(frequency, duration, volume, voice)) }
    }

    mutating func drain() -> [ArcadeTone] {
        let pending = events
        events.removeAll(keepingCapacity: true)
        return pending
    }
}
