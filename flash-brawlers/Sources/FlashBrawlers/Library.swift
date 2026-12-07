import AppKit
import SwiftUI

struct Move: Codable { let name: String; let keys: [String] }
struct FighterGuide: Codable { let name: String; let moves: [Move] }
struct Edition: Codable, Identifiable {
    let id, title, subtitle, edition, summary, resource: String
    let players: Int
    let stages: [String]
    let moves: [Move]
    let fighters: [FighterGuide]?
    var versus: Bool { players == 2 }
}
struct CollectionData {
    let root: URL
    let games: [Edition]
    init() throws {
        let fm = FileManager.default
        let installed = Bundle.main.resourceURL?.appendingPathComponent("OriginalPlayer")
        let working = URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("OriginalPlayer")
        let path = [installed, working].compactMap { $0 }.first { fm.fileExists(atPath: $0.appendingPathComponent("catalog.json").path) }
        guard let path else { throw NSError(domain:"缺少合集资源",code:1) }
        root = path
        games = try JSONDecoder().decode([Edition].self, from: Data(contentsOf: path.appendingPathComponent("catalog.json")))
        guard (6...8).contains(games.count), Set(games.map(\.id)).count == games.count else { throw NSError(domain:"无效的游戏目录",code:2) }
    }
    func cover(_ game: Edition) -> NSImage? { NSImage(contentsOf: root.appendingPathComponent("movies/\(game.id)/cover.png")) }
}
let lacquer = Color(red:0.075,green:0.082,blue:0.096)
let ink = Color(red:0.115,green:0.126,blue:0.141)
let ember = Color(red:1,green:0.48,blue:0.30)
let paper = Color(red:0.96,green:0.94,blue:0.87)
@MainActor final class Session: ObservableObject {
    let library: CollectionData
    @Published var selected: Edition?
    @Published var guideEdition: Edition
    @Published var flags = Set<String>()
    @Published var ready = false
    @Published var message = ""
    @Published var two = false
    weak var host: GameWindow?
    init(_ library: CollectionData) { self.library=library; guideEdition=library.games[0] }
    func play(_ game: Edition) { host?.play(game) }
}
