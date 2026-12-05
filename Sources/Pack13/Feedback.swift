import OldGamesArcadeCore

private struct P13Voice: Sendable {
    let root: Double
    let response: Double
    let decay: Double
    let wave: Int
    let tint: UInt32
    init(_ root: Double, _ response: Double, _ decay: Double, _ wave: Int, _ tint: UInt32) {
        self.root = root; self.response = response; self.decay = decay; self.wave = wave; self.tint = tint
    }
}

private final class P13Feedback: ArcadeGame, ArcadeAudioSource {
    private let inner: any ArcadeGame
    private let voice: P13Voice
    private var events: [ArcadeTone] = []
    private var wasDown = false
    private var pulse = 0
    private var x = 0.0
    private var y = 0.0
    private var taps = 0
    var stateKey: String { inner.stateKey }
    var score: Int { inner.score }
    var outcome: Outcome { inner.outcome }

    init(_ inner: any ArcadeGame, _ voice: P13Voice) {
        self.inner = inner; self.voice = voice
    }

    func step(_ input: InputFrame) {
        if pulse > 0 { pulse -= 1 }
        let down = input.held.contains(.click)
        let released = wasDown && !down
        wasDown = down
        guard !input.pressed.isEmpty || released else { inner.step(input); return }
        let key = inner.stateKey
        let previousScore = score, previousOutcome = outcome
        inner.step(input)
        guard key != inner.stateKey || outcome != previousOutcome else { return }
        let chord = outcome == .won
        let low = outcome == .lost || score < previousScore
        taps = (taps + 1) % 4
        let ratio = low ? 0.70 : (score > previousScore || taps == 0 ? voice.response : 1.0)
        // A headless caller can leave these unread indefinitely without accumulating sound.
        events = [ArcadeTone(voice.root * ratio, voice.decay, 0.13, voice.wave)]
        if chord { events.append(ArcadeTone(voice.root * 1.5, 0.23, 0.09, 1)) }
        let pointer = released || input.pressed.contains(.click) || input.pressed.contains(.secondary)
        if pointer, input.x.isFinite, input.y.isFinite, (12...948).contains(input.x), (67...506).contains(input.y) {
            pulse = 20; x = input.x; y = input.y
        }
    }

    func draw(_ c: Canvas) {
        inner.draw(c)
        guard pulse > 0, outcome == .playing else { return }
        let opacity = Double(pulse) / 20
        let d = 5 + 10 * (1 - opacity)
        c.line(x - d - 3, y, x - d, y, 1.4, voice.tint, opacity)
        c.line(x + d, y, x + d + 3, y, 1.4, voice.tint, opacity)
        c.line(x, y - d - 3, x, y - d, 1.4, voice.tint, opacity)
        c.line(x, y + d, x, y + d + 3, 1.4, voice.tint, opacity)
    }

    func drainAudioEvents() -> [ArcadeTone] {
        let result = events; events.removeAll(keepingCapacity: true); return result
    }
}

enum P13FeedbackLibrary {
    private static let voices: [P13Voice] = [
        .init(247, 1.33, 0.045, 2, 0xffd47c), .init(523, 1.25, 0.060, 0, 0x96dfcf),
        .init(165, 1.50, 0.095, 1, 0xffbd7f), .init(392, 1.33, 0.045, 2, 0x9adeeb),
        .init(330, 1.25, 0.068, 0, 0xe8b777), .init(415, 1.50, 0.075, 3, 0xbaacec),
        .init(220, 1.50, 0.100, 1, 0x8eddda), .init(294, 1.33, 0.046, 2, 0xffcd8c),
        .init(196, 1.25, 0.092, 1, 0x93cacc), .init(698, 1.50, 0.100, 0, 0xffd881),
        .init(349, 1.25, 0.060, 3, 0xafdb98), .init(440, 1.33, 0.073, 1, 0x9dd8ee),
        .init(185, 1.50, 0.062, 3, 0x9ed8bc), .init(587, 1.25, 0.080, 2, 0xeac98b),
        .init(262, 1.50, 0.110, 1, 0xf1c38c)
    ]

    static func dress(_ items: [Cartridge]) -> [Cartridge] {
        items.enumerated().map { entry in
            let (index, item) = entry
            let voice = voices[index % voices.count]
            return Cartridge(item.id, item.title, item.english, item.category, item.instructions,
                             make: { level in P13Feedback(item.make(level), voice) }, demo: item.demo)
        }
    }
}
