import OldGamesArcadeCore

protocol CabinetSound: ArcadeAudioSource {
    var notes: [ArcadeTone] { get set }
}

extension CabinetSound {
    func tone(_ frequency: Double, _ duration: Double, _ voice: Int = 0) {
        if notes.count == 16 { notes.removeFirst() }
        notes.append(ArcadeTone(frequency, duration, 0.17, voice))
    }
    func drainAudioEvents() -> [ArcadeTone] {
        let result = notes
        notes.removeAll(keepingCapacity: true)
        return result
    }
}
