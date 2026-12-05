import OldGamesArcadeCore

/// Cartridge rules only emit musical cues. The host decides when to play them.
class P17Sound: ArcadeAudioSource {
    private var pending: [ArcadeTone] = []

    func tone(_ frequency: Double, _ duration: Double, _ volume: Double = 0.18, _ voice: Int = 0) {
        if pending.count >= 12 { pending.removeFirst() }
        pending.append(ArcadeTone(frequency, duration, volume, voice))
    }

    func drainAudioEvents() -> [ArcadeTone] {
        let result = pending
        pending.removeAll(keepingCapacity: true)
        return result
    }
}
