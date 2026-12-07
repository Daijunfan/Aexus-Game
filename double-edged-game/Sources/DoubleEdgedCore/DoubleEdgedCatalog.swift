import Foundation

public enum DoubleEdgedMetadata {
    public static let gameID = "double-edged"
    public static let title = "Double Edged"
    public static let chineseTitle = "双刃战士"
    public static let version = "1.0.0"
    public static let releaseYear = 2009
    public static let developer = "Nitrome"
    public static let soundtrackComposer = "Lee Nicklen"
    public static let bundleIdentifier = "com.oldgames.doubleedged"
    public static let appBundleName = "Double Edged.app"
    public static let cliExecutableName = "double-edged"

    public static let stageWidth = 550
    public static let stageHeight = 400
    public static let nativeFPS = 30

    public static let wrapperSWFSHA256 = "5a071ad83c4eb4a686123a5e3db308c587718d49e7483e6ae766da40a7750341"
    public static let unpackedInnerSWFSHA256 = "60d59c82311f24b95a3a6e722d144605b7b66816f9ce1e58259ebe3442d7da84"
    public static let controllableSWFSHA256 = "2e4eed486ab2eee3c34f11adea0a85f12193305d734d2d0bd4231625caecced9"
    public static let controllableSWFSize = 3_563_947
}

public struct TrainerState: Codable, Equatable, Sendable {
    public var infHealth: Bool
    public var infWeapon: Bool
    public var oneHitKill: Bool
    public var unlockAllLevels: Bool

    public init(
        infHealth: Bool = false,
        infWeapon: Bool = false,
        oneHitKill: Bool = false,
        unlockAllLevels: Bool = false
    ) {
        self.infHealth = infHealth
        self.infWeapon = infWeapon
        self.oneHitKill = oneHitKill
        self.unlockAllLevels = unlockAllLevels
    }
}

public struct LaunchConfiguration: Codable, Equatable, Sendable {
    public var initialStage: Int?
    public var players: Int
    public var trainer: TrainerState
    public var startMuted: Bool
    public var silentAudio: Bool

    public init(
        initialStage: Int? = nil,
        players: Int = 1,
        trainer: TrainerState = TrainerState(),
        startMuted: Bool = false,
        silentAudio: Bool = false
    ) {
        if let stage = initialStage, (1...12).contains(stage) {
            self.initialStage = stage
        } else {
            self.initialStage = nil
        }
        self.players = players == 2 ? 2 : 1
        self.trainer = trainer
        self.startMuted = startMuted
        self.silentAudio = silentAudio
    }

    public static func fromCommandLine(
        arguments: [String] = CommandLine.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> LaunchConfiguration {
        var config = LaunchConfiguration()
        if environment["DOUBLE_EDGED_SILENT"] == "1" {
            config.silentAudio = true
            config.startMuted = true
        }
        if environment["DOUBLE_EDGED_MUTED"] == "1" {
            config.startMuted = true
        }

        var idx = 1
        while idx < arguments.count {
            let arg = arguments[idx]
            switch arg {
            case "--inf-health":
                config.trainer.infHealth = true
            case "--inf-weapon":
                config.trainer.infWeapon = true
            case "--one-hit-kill":
                config.trainer.oneHitKill = true
            case "--unlock-all":
                config.trainer.unlockAllLevels = true
            case "--mute", "--silent":
                config.startMuted = true
                if arg == "--silent" { config.silentAudio = true }
            case "--players" where idx + 1 < arguments.count:
                idx += 1
                config.players = Int(arguments[idx]) == 2 ? 2 : 1
            case "--stage" where idx + 1 < arguments.count:
                idx += 1
                config.initialStage = StageCatalog.resolveStageNumber(arguments[idx])
            default:
                break
            }
            idx += 1
        }
        return config
    }
}

public struct BridgeTelemetry: Codable, Equatable, Sendable {
    public var frameLabel: String
    public var currentFrame: Int
    public var selectedLevel: Int
    public var startPlayers: Int
    public var paused: Bool
    public var infHealth: Bool
    public var infWeapon: Bool
    public var oneHitKill: Bool
    public var allUnlocked: Bool
    public var p1HP: Int
    public var p2HP: Int
    public var p1Weapon: Int
    public var p2Weapon: Int
    public var baddiesAlive: Int
    public var talosHP: Int
    public var cyclopsHP: Int
    public var p1X: Int
    public var p2X: Int
}

public struct StageDescriptor: Codable, Identifiable, Equatable, Sendable {
    public let number: Int
    public let code: String
    public let world: Int
    public let title: String
    public let chineseTitle: String
    public let bossName: String?
    public let bossChineseName: String?
    public let bossHPNote: String?
    public let highlights: String
    public let strategyTip: String

    public var id: Int { number }
}

public struct WeaponDescriptor: Codable, Identifiable, Equatable, Sendable {
    public let typeID: Int
    public let name: String
    public let chineseName: String
    public let damage: Int
    public let reach: Int
    public let specialMove: String
    public let notes: String

    public var id: Int { typeID }
}

public struct ControlBindingSpec: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let action: String
    public let p1Keys: [String]
    public let p2Keys: [String]
    public let padButtons: [String]
}

public enum StageCatalog {
    public static let stages: [StageDescriptor] = [
        StageDescriptor(
            number: 1,
            code: "1-1",
            world: 1,
            title: "Forest Outskirts",
            chineseTitle: "古林前哨",
            bossName: nil,
            bossChineseName: nil,
            bossHPNote: nil,
            highlights: "士兵、指挥官、巨汉、野猪冲撞与盗金羊男",
            strategyTip: "利用纵深 Z 轴错位躲避野猪直线冲撞，眩晕野猪可举起投掷清场。"
        ),
        StageDescriptor(
            number: 2,
            code: "1-2",
            world: 1,
            title: "Golden Courtyard",
            chineseTitle: "点金庭院",
            bossName: "Midas",
            bossChineseName: "点金王迈达斯",
            bossHPNote: "HP 40 · 点金接触反制",
            highlights: "黄金雕像群与中 Boss 迈达斯国王",
            strategyTip: "切勿近身平砍迈达斯（触碰即化为金像）！举起场上的黄金雕像或弓箭远程投射破敌。"
        ),
        StageDescriptor(
            number: 3,
            code: "1-3",
            world: 1,
            title: "Spike Canyon",
            chineseTitle: "尖刺峡谷",
            bossName: nil,
            bossChineseName: nil,
            bossHPNote: nil,
            highlights: "地刺陷阱、巨石投掷与可骑乘猛虎 Stripes",
            strategyTip: "按跳跃键骑上猛虎 Stripes，虎爪扑击高伤且机动性极强。"
        ),
        StageDescriptor(
            number: 4,
            code: "1-4",
            world: 1,
            title: "Colossus Shore",
            chineseTitle: "青铜巨像海岸",
            bossName: "Talos",
            bossChineseName: "青铜巨人塔罗斯",
            bossHPNote: "左脚 50 + 右脚 50",
            highlights: "第一世界守关巨型 Boss 青铜巨人塔罗斯",
            strategyTip: "趁巨脚踩落硬直时猛攻脚后跟弱点（阿喀琉斯之踵），双脚归零即触发崩塌过场。"
        ),
        StageDescriptor(
            number: 5,
            code: "2-1",
            world: 2,
            title: "Sunken Colonnade",
            chineseTitle: "神庙柱廊",
            bossName: nil,
            bossChineseName: nil,
            bossHPNote: nil,
            highlights: "双猛虎坐骑与手持三叉戟的绿/红蜥蜴人军团",
            strategyTip: "双人可一人一虎并肩推进；三叉戟旋风必杀适合聚怪连击。"
        ),
        StageDescriptor(
            number: 6,
            code: "2-2",
            world: 2,
            title: "Labyrinth Gate",
            chineseTitle: "迷宫斗兽门",
            bossName: "Minotaur",
            bossChineseName: "牛头怪弥诺陶洛斯",
            bossHPNote: "HP 100 · 蛮牛冲撞 20 伤",
            highlights: "重锤（Mallet）首次登场与中 Boss 牛头怪",
            strategyTip: "拾取重锤可单次打出 10 点高伤与大范围震地必杀；上下走位避开牛角直线猛冲。"
        ),
        StageDescriptor(
            number: 7,
            code: "2-3",
            world: 2,
            title: "Archers' Terrace",
            chineseTitle: "神弓露台",
            bossName: nil,
            bossChineseName: nil,
            bossHPNote: nil,
            highlights: "神弓（Bow）首次登场、蜥蜴人伏击与 6 只盗金羊男",
            strategyTip: "长弓射程达 100 像素，满能量齐射箭雨可无伤压制远程敌人。"
        ),
        StageDescriptor(
            number: 8,
            code: "2-4",
            world: 2,
            title: "Arena of Olympus",
            chineseTitle: "奥林匹斯角斗场",
            bossName: "Hercules",
            bossChineseName: "大力神赫拉克勒斯",
            bossHPNote: "HP 100 · 投摔与召唤角斗士",
            highlights: "赫卡忒祭司（变鸡法阵）与第二世界守关 Boss 赫拉克勒斯",
            strategyTip: "避开地面紫光变鸡法阵；与赫拉克勒斯保持中距，趁其挥空后摇用重锤或跳斩输出。"
        ),
        StageDescriptor(
            number: 9,
            code: "3-1",
            world: 3,
            title: "Underworld Necropolis",
            chineseTitle: "冥界墓园",
            bossName: nil,
            bossChineseName: nil,
            bossHPNote: nil,
            highlights: "全游唯一神器「雄狮战锤（Lion Hammer）」与不死骷髅海",
            strategyTip: "开场第一名指挥官必掉全游孤品「雄狮战锤」（12 伤 / 80 射程），开启「武器不坏」可一路带入终局！"
        ),
        StageDescriptor(
            number: 10,
            code: "3-2",
            world: 3,
            title: "Gorgon's Sanctum",
            chineseTitle: "戈耳工圣殿",
            bossName: "Medusa",
            bossChineseName: "蛇发女妖美杜莎",
            bossHPNote: "HP 100 · 石化凝视闪光",
            highlights: "亡灵巫师、伸缩地刺阵与中 Boss 美杜莎",
            strategyTip: "美杜莎眼部蓄光时立即背身转向即可完全免疫石化；若被石化连按方向键挣脱。"
        ),
        StageDescriptor(
            number: 11,
            code: "3-3",
            world: 3,
            title: "Stygian Gauntlet",
            chineseTitle: "冥河死斗廊",
            bossName: nil,
            bossChineseName: nil,
            bossHPNote: nil,
            highlights: "双亡灵巫师复活阵、四大重装指挥官与猛虎助战",
            strategyTip: "优先击倒后排召唤骷髅的亡灵巫师，夺取重锤或长弓清理重装指挥官。"
        ),
        StageDescriptor(
            number: 12,
            code: "3-4",
            world: 3,
            title: "precipice of the Behemoth".capitalized,
            chineseTitle: "比蒙巨兽绝壁",
            bossName: "Behemoth",
            bossChineseName: "独眼巨兽比蒙",
            bossHPNote: "HP 100 · 击中下巴垂头后跳斩独眼",
            highlights: "滚石骷髅坡、终局巨兽比蒙与双人公主争夺决斗彩蛋",
            strategyTip: "躲开双拳砸地，连续攻击下巴使其吃痛垂头，随即跳起猛砍中央独眼；双人通关后还将触发经典的公主归属决斗！"
        )
    ]

    public static let weapons: [WeaponDescriptor] = [
        WeaponDescriptor(
            typeID: 4,
            name: "Lion Hammer",
            chineseName: "雄狮战锤（3-1 孤品神器）",
            damage: 12,
            reach: 80,
            specialMove: "雄狮震地冲击波",
            notes: "全游最高单发伤害与最远近战判定，仅在 3-1 开场指挥官掉落。"
        ),
        WeaponDescriptor(
            typeID: 3,
            name: "Hammer",
            chineseName: "青铜重锤",
            damage: 10,
            reach: 65,
            specialMove: "大地碎裂震击",
            notes: "2-2 起登场，高伤带强力击飞与纵深 Z 轴判定。"
        ),
        WeaponDescriptor(
            typeID: 2,
            name: "Axe",
            chineseName: "双刃战斧",
            damage: 5,
            reach: 65,
            specialMove: "狂风回旋斩",
            notes: "攻速与威力均衡的主力神兵，1-1 起即可夺取。"
        ),
        WeaponDescriptor(
            typeID: 6,
            name: "Bow",
            chineseName: "阿波罗长弓",
            damage: 5,
            reach: 100,
            specialMove: "漫天箭雨齐射",
            notes: "2-3 起登场，克制迈达斯与美杜莎等近战高危 Boss。"
        ),
        WeaponDescriptor(
            typeID: 5,
            name: "Trident",
            chineseName: "波塞冬三叉戟",
            damage: 3,
            reach: 50,
            specialMove: "海神突刺连舞",
            notes: "2-1 蜥蜴人军团佩兵，出招迅捷硬直小。"
        ),
        WeaponDescriptor(
            typeID: 1,
            name: "Sword",
            chineseName: "斯巴达短剑（初始佩剑）",
            damage: 2,
            reach: 65,
            specialMove: "旋风双刃斩",
            notes: "双人开局标配武器，连段流畅稳定。"
        ),
        WeaponDescriptor(
            typeID: 0,
            name: "Dagger",
            chineseName: "贴身短匕",
            damage: 1,
            reach: 25,
            specialMove: "疾刺突进",
            notes: "武器被打落后的保底贴身短刃，永不掉落。"
        ),
        WeaponDescriptor(
            typeID: 7,
            name: "Chicken",
            chineseName: "变身小鸡（法阵状态）",
            damage: 1,
            reach: 25,
            specialMove: "扑腾啄击",
            notes: "踩中 2-4 赫卡忒祭司紫圈后短暂触发，计时结束自动恢复。"
        )
    ]

    public static let controls: [ControlBindingSpec] = [
        ControlBindingSpec(
            id: "move",
            action: "八向移动 / 背身防石化",
            p1Keys: ["↑", "↓", "←", "→"],
            p2Keys: ["W", "S", "A", "D"],
            padButtons: ["十字键", "左摇杆"]
        ),
        ControlBindingSpec(
            id: "attack",
            action: "挥砍 / 拾取神兵 / 投掷巨石金像",
            p1Keys: [","],
            p2Keys: ["G"],
            padButtons: ["X", "B"]
        ),
        ControlBindingSpec(
            id: "jump",
            action: "跳跃 / 骑乘或跳下猛虎",
            p1Keys: ["."],
            p2Keys: ["H"],
            padButtons: ["A"]
        ),
        ControlBindingSpec(
            id: "special",
            action: "满怒气武器必杀技（红槽满时）",
            p1Keys: [", + ."],
            p2Keys: ["G + H"],
            padButtons: ["Y", "R1"]
        ),
        ControlBindingSpec(
            id: "jump_attack",
            action: "空中跳劈（专破独眼巨兽比蒙）",
            p1Keys: [". → ,"],
            p2Keys: ["H → G"],
            padButtons: ["A → X"]
        ),
        ControlBindingSpec(
            id: "global",
            action: "暂停继续 / 结算翻页",
            p1Keys: ["P", "Space"],
            p2Keys: ["P", "Space"],
            padButtons: ["Menu / Options"]
        )
    ]

    public static func stage(number: Int) -> StageDescriptor? {
        stages.first { $0.number == number }
    }

    public static func resolveStageNumber(_ token: String) -> Int? {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = Int(trimmed), (1...12).contains(direct) {
            return direct
        }
        return stages.first { $0.code.caseInsensitiveCompare(trimmed) == .orderedSame }?.number
    }

    public static func weaponName(for typeID: Int) -> String {
        weapons.first { $0.typeID == typeID }?.chineseName ?? "斯巴达短剑"
    }
}
