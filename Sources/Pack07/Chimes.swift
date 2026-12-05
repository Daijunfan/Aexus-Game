import OldGamesArcadeCore

enum Pack07Cue {
    case recruit, claim, strike, upgrade, pulse, launch, win, loss
}

final class Pack07Chimes {
    private var pending: [ArcadeTone] = []

    func play(_ cue: Pack07Cue) {
        // A headless session may never drain its queue.
        guard pending.count < 12 else { return }
        let notes: [ArcadeTone]
        switch cue {
        case .recruit: notes = [ArcadeTone(392, 0.07, 0.11, 0)]
        case .claim:   notes = [ArcadeTone(659.25, 0.16, 0.12, 0), ArcadeTone(987.77, 0.09, 0.05, 1)]
        case .strike:  notes = [ArcadeTone(82.41, 0.055, 0.13, 2)]
        case .upgrade: notes = [ArcadeTone(523.25, 0.18, 0.11, 1), ArcadeTone(783.99, 0.12, 0.07, 0)]
        case .pulse:   notes = [ArcadeTone(293.66, 0.075, 0.08, 1)]
        case .launch:  notes = [ArcadeTone(174.61, 0.09, 0.1, 2)]
        case .win:     notes = [ArcadeTone(523.25, 0.26, 0.13), ArcadeTone(659.25, 0.26, 0.09, 1)]
        case .loss:    notes = [ArcadeTone(164.81, 0.22, 0.12, 2), ArcadeTone(196, 0.13, 0.06, 1)]
        }
        pending.append(contentsOf: notes.prefix(12-pending.count))
    }

    func drain() -> [ArcadeTone] {
        let result = pending
        pending.removeAll(keepingCapacity: true)
        return result
    }
}

protocol Pack07SoundGame: ArcadeAudioSource {
    var chimes: Pack07Chimes { get }
}

extension Pack07SoundGame {
    func drainAudioEvents() -> [ArcadeTone] { chimes.drain() }
}
