import OldGamesArcadeCore

struct CartridgeToneQueue {
    private var pending: [ArcadeTone] = []

    mutating func send(_ tone: ArcadeTone) {
        if pending.count == 8 { pending.removeFirst() }
        pending.append(tone)
    }

    mutating func cue(_ frequency: Double, _ duration: Double, _ voice: Int) {
        send(ArcadeTone(frequency, duration, 0.17, voice))
    }

    mutating func drain() -> [ArcadeTone] {
        let result = pending
        pending.removeAll(keepingCapacity: true)
        return result
    }
}
