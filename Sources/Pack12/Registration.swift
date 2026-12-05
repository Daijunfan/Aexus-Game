import OldGamesArcadeCore

public enum Pack12Games {
    public static let all: [Cartridge] = {
        var games = TrickTables12.all
        games.append(contentsOf: Solitaire12.all)
        games.append(contentsOf: Parlor12.all)
        games.append(contentsOf: [Domino12.item, Gammon12.item])
        return games.sorted { $0.id < $1.id }.enumerated().map { index, game in
            Cartridge(game.id, game.title, game.english, game.category, game.instructions,
                      make: { level in
                          TableSound12(game.make(level), table: index + 1)
                      }, demo: game.demo)
        }
    }()
}

// The Mac view drains these descriptions after a simulation step. Preview rendering
// and headless sessions do not attach any sound device.
private final class TableSound12: ArcadeGame, ArcadeAudioSource {
    let game: any ArcadeGame
    let pitch: Double
    let voice: Int
    let wooden: Bool
    private var current: [ArcadeTone] = []
    var outcome: Outcome { game.outcome }
    var score: Int { game.score }
    var stateKey: String { game.stateKey }

    init(_ game: any ArcadeGame, table: Int) {
        self.game = game
        let pitches: [Double] = [262,392,330,440,349,494,294,415,370,523,311,466,220,175,196]
        pitch = pitches[min(pitches.count-1,max(0,table-1))]
        voice = (table+1)%4
        wooden = table >= 13
    }
    func step(_ input: InputFrame) {
        current.removeAll(keepingCapacity: true)
        let oldScore = game.score
        let active = !input.pressed.isEmpty
        let before = active ? game.stateKey : nil
        game.step(input)
        if game.score != oldScore {
            current.append(ArcadeTone(pitch*1.5, 0.12, 0.13, voice))
            current.append(ArcadeTone(pitch*2, 0.17, 0.065, 1))
        } else if let before, before != game.stateKey {
            current.append(ArcadeTone(pitch, wooden ? 0.085 : 0.047, wooden ? 0.16 : 0.11, voice))
            if wooden { current.append(ArcadeTone(pitch*2.37, 0.032, 0.06, 3)) }
        }
    }
    func drainAudioEvents() -> [ArcadeTone] {
        defer { current.removeAll(keepingCapacity: true) }
        return current
    }
    func draw(_ c: Canvas) { game.draw(c) }
}
