import Foundation
import CryptoKit

enum PlayMode: String { case original, god }
struct Edition: Codable {
    let id: String
    let title: String
    let english: String
    let engine: String
    let year: Int
    let stages: Int
    let controls: String
    let hash: String
    let avm: String?
    var isNES: Bool { engine == "nes" }
}
struct Collection {
    let root: URL
    let engine: URL
    let games: [Edition]
    init() throws {
        let fm = FileManager.default
        let candidates = [Bundle.main.resourceURL, URL(fileURLWithPath: fm.currentDirectoryPath)].compactMap { $0 }
        guard let dir = candidates.first(where: { fm.fileExists(atPath: $0.appendingPathComponent("Engine/catalog.json").path) }) else { throw Failure("找不到合集资源") }
        root = dir
        engine = dir.appendingPathComponent("Engine")
        games = try JSONDecoder().decode([Edition].self, from: Data(contentsOf: engine.appendingPathComponent("catalog.json")))
    }
    func check(_ game: Edition) throws {
        let data = try Data(contentsOf: engine.appendingPathComponent("games/\(game.id).\(game.engine)"))
        let digest = SHA256.hash(data: data).map { String(format:"%02x",$0) }.joined()
        guard digest == game.hash else { throw Failure("\(game.title) 文件校验失败") }
    }
}
struct Failure: LocalizedError { let reason:String; init(_ s:String){reason=s}; var errorDescription:String? {reason} }
