import Foundation

public struct GameControl: Codable, Sendable, Equatable {
    public let action: String
    public let key: String

    public init(action: String, key: String) {
        self.action = action
        self.key = key
    }
}

public struct GameEdition: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let title: String
    public let titleZh: String
    public let year: Int
    public let creator: String
    public let description: String
    public let tags: [String]
    public let controls: [GameControl]
    public let players: Int
    public let width: Int
    public let height: Int
    public let fps: Double
    public let accent: String
    public let sourceURL: String
    public let originalSHA256: String
    public let invincibleSHA256: String
    public let original: String
    public let invincible: String
    public let cover: String
    public let combos: [String]
    public let gamepad: [String]
    public let gamepadP2: [String]

    public init(
        id: String,
        title: String,
        titleZh: String,
        year: Int,
        creator: String,
        description: String,
        tags: [String],
        controls: [GameControl],
        players: Int,
        width: Int,
        height: Int,
        fps: Double,
        accent: String,
        sourceURL: String,
        originalSHA256: String,
        invincibleSHA256: String,
        original: String,
        invincible: String,
        cover: String,
        combos: [String],
        gamepad: [String],
        gamepadP2: [String]
    ) {
        self.id = id
        self.title = title
        self.titleZh = titleZh
        self.year = year
        self.creator = creator
        self.description = description
        self.tags = tags
        self.controls = controls
        self.players = players
        self.width = width
        self.height = height
        self.fps = fps
        self.accent = accent
        self.sourceURL = sourceURL
        self.originalSHA256 = originalSHA256
        self.invincibleSHA256 = invincibleSHA256
        self.original = original
        self.invincible = invincible
        self.cover = cover
        self.combos = combos
        self.gamepad = gamepad
        self.gamepadP2 = gamepadP2
    }

    public func movie(invincible: Bool) -> String {
        invincible ? self.invincible : original
    }

    public func sha256(invincible: Bool) -> String {
        invincible ? invincibleSHA256 : originalSHA256
    }
}
