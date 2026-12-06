import Foundation

public enum GameSpeedMultiplier: Int, CaseIterable, Codable, Sendable {
    case x1 = 1
    case x2 = 2
    case x3 = 3

    public var label: String {
        "\(rawValue)x"
    }
}

public struct TrainerState: Codable, Sendable, Equatable {
    public var infiniteSun: Bool
    public var infiniteCoins: Bool
    public var infiniteDiamonds: Bool
    public var noCooldown: Bool
    public var unlockAllUltimateRecipes: Bool
    public var invinciblePlants: Bool
    public var oneHitKill: Bool
    public var autoCollect: Bool
    public var speedMultiplier: GameSpeedMultiplier

    public init(
        infiniteSun: Bool = false,
        infiniteCoins: Bool = false,
        infiniteDiamonds: Bool = false,
        noCooldown: Bool = false,
        unlockAllUltimateRecipes: Bool = false,
        invinciblePlants: Bool = false,
        oneHitKill: Bool = false,
        autoCollect: Bool = false,
        speedMultiplier: GameSpeedMultiplier = .x1
    ) {
        self.infiniteSun = infiniteSun
        self.infiniteCoins = infiniteCoins
        self.infiniteDiamonds = infiniteDiamonds
        self.noCooldown = noCooldown
        self.unlockAllUltimateRecipes = unlockAllUltimateRecipes
        self.invinciblePlants = invinciblePlants
        self.oneHitKill = oneHitKill
        self.autoCollect = autoCollect
        self.speedMultiplier = speedMultiplier
    }

    public mutating func enableGodSuite() {
        infiniteSun = true
        infiniteCoins = true
        infiniteDiamonds = true
        noCooldown = true
        unlockAllUltimateRecipes = true
        invinciblePlants = true
        autoCollect = true
    }

    public mutating func disableAll() {
        infiniteSun = false
        infiniteCoins = false
        infiniteDiamonds = false
        noCooldown = false
        unlockAllUltimateRecipes = false
        invinciblePlants = false
        oneHitKill = false
        autoCollect = false
        speedMultiplier = .x1
    }

    public var activeBadges: [String] {
        var list: [String] = []
        if infiniteSun { list.append("无限阳光") }
        if infiniteCoins { list.append("无限金币") }
        if infiniteDiamonds { list.append("无限钻石") }
        if noCooldown { list.append("零冷却") }
        if unlockAllUltimateRecipes { list.append("全究极解锁") }
        if invinciblePlants { list.append("植物无敌") }
        if oneHitKill { list.append("一击必杀") }
        if autoCollect { list.append("自动收集") }
        if speedMultiplier != .x1 { list.append(speedMultiplier.label) }
        return list
    }
}
