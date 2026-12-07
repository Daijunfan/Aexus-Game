import Foundation

public struct PlayerProfileSnapshot: Sendable, Codable {
    public var highestAdventureIndex: Int
    public var coins: Int
    public var diamonds: Int
    public var endlessBestFlags: Int
    public var totalZombiesDefeated: Int
    public var totalBlindBoxesOpened: Int
    public var unlockedPlants: Set<HybridPlantID>
    public var completedStageIDs: Set<String>
    public var savedCheats: LiveCheatState
    public var lastStageID: String

    public var bestEndlessFlags: Int {
        get { endlessBestFlags }
        set { endlessBestFlags = newValue }
    }

    public init(
        highestAdventureIndex: Int = 0,
        coins: Int = 1200,
        diamonds: Int = 3,
        endlessBestFlags: Int = 0,
        totalZombiesDefeated: Int = 0,
        totalBlindBoxesOpened: Int = 0,
        unlockedPlants: Set<HybridPlantID> = HybridCatalog.starterUnlockedPlants,
        completedStageIDs: Set<String> = [],
        savedCheats: LiveCheatState = LiveCheatState(),
        lastStageID: String = "adv_1_1"
    ) {
        self.highestAdventureIndex = highestAdventureIndex
        self.coins = coins
        self.diamonds = diamonds
        self.endlessBestFlags = endlessBestFlags
        self.totalZombiesDefeated = totalZombiesDefeated
        self.totalBlindBoxesOpened = totalBlindBoxesOpened
        self.unlockedPlants = unlockedPlants
        self.completedStageIDs = completedStageIDs
        self.savedCheats = savedCheats
        self.lastStageID = lastStageID
    }
}

public typealias PlayerProfileRecord = PlayerProfileSnapshot
