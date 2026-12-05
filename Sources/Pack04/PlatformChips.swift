import OldGamesArcadeCore

/// Carries short rule-triggered tones to the arcade host. Headless sessions never open a device.
final class PlatformChips {
    private var pending: [ArcadeTone] = []

    func note(_ frequency: Double, _ duration: Double, _ voice: Int) {
        guard pending.count < 8 else { return }
        pending.append(ArcadeTone(frequency, duration, 0.17, voice))
    }

    func drain() -> [ArcadeTone] {
        let result = pending
        pending.removeAll(keepingCapacity: true)
        return result
    }
}
