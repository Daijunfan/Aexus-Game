import Foundation

public struct TankLaunchOptions: Equatable, Sendable {
    public var gameID: String?
    public var godMode: Bool = false
    public var modeExplicitlySet: Bool = false
    public var muted: Bool = false
    public var selfTest: Bool = false
    public var selfTestLobby: Bool = false
    public var playerSnapshotPath: String?
    public var renderCollectionUIDir: String?

    public var playMode: TankPlayMode {
        godMode ? .god : .original
    }

    public init(
        gameID: String? = nil,
        godMode: Bool = false,
        modeExplicitlySet: Bool = false,
        muted: Bool = false,
        selfTest: Bool = false,
        selfTestLobby: Bool = false,
        playerSnapshotPath: String? = nil,
        renderCollectionUIDir: String? = nil
    ) {
        self.gameID = gameID
        self.godMode = godMode
        self.modeExplicitlySet = modeExplicitlySet
        self.muted = muted
        self.selfTest = selfTest
        self.selfTestLobby = selfTestLobby
        self.playerSnapshotPath = playerSnapshotPath
        self.renderCollectionUIDir = renderCollectionUIDir
    }

    public init(_ args: [String]) throws {
        var index = (args.first?.hasPrefix("--") == true || args.first?.hasPrefix("tank-classics://") == true) ? 0 : 1
        while index < args.count {
            let arg = args[index]
            switch arg {
            case "--game", "--edition":
                guard index + 1 < args.count, !args[index + 1].hasPrefix("--") else {
                    throw TankCoreError.invalidArgument("\(arg) requires a game id")
                }
                gameID = args[index + 1]
                index += 2
            case "--mode":
                guard index + 1 < args.count, let parsed = TankPlayMode(rawValue: args[index + 1]) else {
                    throw TankCoreError.invalidArgument("--mode requires 'original' or 'god'")
                }
                godMode = (parsed == .god)
                modeExplicitlySet = true
                index += 2
            case "--god-mode":
                godMode = true
                modeExplicitlySet = true
                index += 1
            case "--original":
                godMode = false
                modeExplicitlySet = true
                index += 1
            case "--mute":
                muted = true
                index += 1
            case "--self-test":
                selfTest = true
                index += 1
            case "--self-test-lobby":
                selfTestLobby = true
                index += 1
            case "--player-snapshot":
                guard index + 1 < args.count, !args[index + 1].hasPrefix("--") else {
                    throw TankCoreError.invalidArgument("--player-snapshot requires an output PNG path")
                }
                playerSnapshotPath = args[index + 1]
                index += 2
            case "--render-collection-ui":
                guard index + 1 < args.count, !args[index + 1].hasPrefix("--") else {
                    throw TankCoreError.invalidArgument("--render-collection-ui requires an output directory")
                }
                renderCollectionUIDir = args[index + 1]
                index += 2
            default:
                if arg.hasPrefix("tank-classics://"), let url = URL(string: arg) {
                    apply(url: url)
                }
                index += 1
            }
        }
    }

    public mutating func apply(url: URL) {
        guard url.scheme?.lowercased() == "tank-classics",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return
        }
        let items = components.queryItems ?? []
        if let id = items.first(where: { $0.name == "game" || $0.name == "edition" })?.value, !id.isEmpty {
            gameID = id
        } else if let host = url.host, !host.isEmpty, host != "play", host != "open" {
            gameID = host
        }
        if let modeValue = items.first(where: { $0.name == "mode" })?.value,
           let parsed = TankPlayMode(rawValue: modeValue) {
            godMode = (parsed == .god)
            modeExplicitlySet = true
        }
        if let muteValue = items.first(where: { $0.name == "mute" })?.value {
            muted = (muteValue == "1" || muteValue.lowercased() == "true")
        }
    }

    public func resolveGame(in catalog: TankCatalog) throws -> TankGame? {
        guard let gameID else { return nil }
        guard let found = catalog.game(id: gameID) else {
            throw TankCoreError.unknownGame(gameID)
        }
        return found
    }
}
