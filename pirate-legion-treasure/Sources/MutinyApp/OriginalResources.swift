import Foundation

enum MutinyMode: String, Sendable {
    case original
    case god

    var displayName: String {
        switch self {
        case .original: return "经典原版"
        case .god: return "无敌全开"
        }
    }
}

struct MutinyLiveState: Codable, Equatable, Sendable {
    var frame: Int = 0
    var gameType: Int = 1
    var level: Int = 1
    var infHP: Bool = false
    var infAmmo: Bool = false
    var allUnlocked: Bool = false
    var u1p: Int = 1
    var u2p: Int = 18
    var t1hp: Int = -1
    var t2hp: Int = -1
    var selHP: Int = -1
    var selWeaps: Int = -1
    var selInf: Int = -1
    var blockedHits: Int = 0
    var normalHits: Int = 0
    var reloadGen: Int = 1

    var isInBattle: Bool { frame == 120 && t1hp >= 0 }
    var is1PMap: Bool { frame == 100 }
    var is2PMap: Bool { frame == 110 }

    var statusBadgeText: String {
        if frame == 100 {
            return "宝藏地图（已解锁 \(u1p)/15）"
        }
        if frame == 110 {
            return "双人选关（18 张地图）"
        }
        if frame == 120 {
            if level >= 1 && level <= 15 {
                return "单人第 \(level) 关"
            } else if level >= 16 && level <= 33 {
                return "双人竞技 \(String(format: "%02d", level - 15))"
            }
        }
        return "2008 原版离线"
    }
}

struct MutinyLevelEntry: Identifiable, Sendable {
    let id: Int
    let isTwoPlayer: Bool
    let title: String
    let enemySummary: String
}

enum MutinyLevelCatalog {
    static let campaignLevels: [MutinyLevelEntry] = [
        .init(id: 1, isTwoPlayer: false, title: "第 01 关 · 见习水手", enemySummary: "Cabin Boys · 新手教学岛"),
        .init(id: 2, isTwoPlayer: false, title: "第 02 关 · 深海乌贼", enemySummary: "Squids · 双礁沉船海湾"),
        .init(id: 3, isTwoPlayer: false, title: "第 03 关 · 盲眼海盗", enemySummary: "Blind Pirates · 断桥浅滩"),
        .init(id: 4, isTwoPlayer: false, title: "第 04 关 · 皇家海军", enemySummary: "Royal Soldiers · 堡垒高台"),
        .init(id: 5, isTwoPlayer: false, title: "第 05 关 · 丛林顽猴", enemySummary: "Monkeys · 椰林高低坡"),
        .init(id: 6, isTwoPlayer: false, title: "第 06 关 · 白胡老海盗", enemySummary: "Old Pirates · 宽幅群岛战"),
        .init(id: 7, isTwoPlayer: false, title: "第 07 关 · 大副首领战", enemySummary: "First Mate Boss · 精英决斗"),
        .init(id: 8, isTwoPlayer: false, title: "第 08 关 · 彩羽鹦鹉", enemySummary: "Parrots · 垂直高崖塔岛"),
        .init(id: 9, isTwoPlayer: false, title: "第 09 关 · 彩虹胡船长", enemySummary: "Rainbow Beard · 黄金宝船"),
        .init(id: 10, isTwoPlayer: false, title: "第 10 关 · 女海盗军团", enemySummary: "Female Pirates · 多层甲板"),
        .init(id: 11, isTwoPlayer: false, title: "第 11 关 · 巨钳海蟹", enemySummary: "Giant Crabs · 低潮礁石阵"),
        .init(id: 12, isTwoPlayer: false, title: "第 12 关 · 骷髅亡灵", enemySummary: "Skeleton Pirates · 幽灵残骸"),
        .init(id: 13, isTwoPlayer: false, title: "第 13 关 · 嗜血狂鲨", enemySummary: "Sharks · 超窄浮板险境"),
        .init(id: 14, isTwoPlayer: false, title: "第 14 关 · 神秘岛部落", enemySummary: "Island Tribe · 图腾高地"),
        .init(id: 15, isTwoPlayer: false, title: "第 15 关 · 僵尸船长终局战", enemySummary: "Zombie Boss Finale · 终极宝藏")
    ]

    static let twoPlayerLevels: [MutinyLevelEntry] = (16...33).map { lv in
        let idx = lv - 15
        return MutinyLevelEntry(
            id: lv,
            isTwoPlayer: true,
            title: String(format: "双人竞技场 %02d（关卡 %d）", idx, lv),
            enemySummary: "1P 红衣军团 vs 2P 蓝衣军团"
        )
    }
}

struct MutinyLaunchOptions: Sendable {
    var mode: MutinyMode = .original
    var explicitMode = false
    var startInfHP = false
    var startInfAmmo = false
    var startUnlockAll = false
    var startLevel: Int?
    var muted = false

    init(_ arguments: [String]) throws {
        var i = 1
        while i < arguments.count {
            let arg = arguments[i]
            switch arg {
            case "--original":
                mode = .original
                explicitMode = true
            case "--god-mode", "--god":
                mode = .god
                explicitMode = true
                startInfHP = true
                startInfAmmo = true
            case "--infinite-hp":
                startInfHP = true
            case "--infinite-ammo":
                startInfAmmo = true
            case "--unlock-all":
                startUnlockAll = true
            case "--level":
                if i + 1 < arguments.count, let lv = Int(arguments[i + 1]), (1...33).contains(lv) {
                    startLevel = lv
                    i += 1
                }
            case "--mute":
                muted = true
            case "--self-test":
                break
            case "--player-snapshot", "--guide-snapshot", "--window-snapshot":
                i += 1
            default:
                if arg.hasPrefix("-psn_") || arg == "-NSDocumentRevisionsDebugMode" {
                    break
                }
            }
            i += 1
        }
    }
}

enum OriginalResources {
    static let originalSHA256 = "85e108e8bd5b14edc46963fc733f4f8f6175c9f9bd9ee70bd28dfc74fd8b3ba1"
    static let liveSHA256 = "ab83f6f7460d514e8f81bef82f9b66de73863979ffa1d258e524ed2cef996a51"

    static let requiredFiles = [
        "index.html",
        "host.js",
        "audio-bridge.js",
        "gamepad.js",
        "NOTICE.txt",
        "original.swf",
        "live.swf",
        "player/ruffle.js",
        "player/LICENSE_MIT",
        "player/LICENSE_APACHE",
        "player/ruffle_web_bg.QDRSAAAZ.wasm",
        "player/ruffle_web-wasm_mvp_bg.UMWKJ7EM.wasm"
    ]

    struct ResourceError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func directory() throws -> URL {
        let fm = FileManager.default
        var candidates: [URL] = []
        if let resURL = Bundle.main.resourceURL {
            candidates.append(resURL.appendingPathComponent("OriginalPlayer", isDirectory: true))
        }
        let execDir = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL.deletingLastPathComponent()
        candidates.append(execDir.appendingPathComponent("../Resources/OriginalPlayer", isDirectory: true).standardizedFileURL)
        candidates.append(URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("OriginalPlayer", isDirectory: true))
        candidates.append(URL(fileURLWithPath: "/Users/djf/develop/CS/Aexus-Game/pirate-legion-treasure/OriginalPlayer", isDirectory: true))

        for dir in candidates {
            let check = dir.appendingPathComponent("live.swf")
            if fm.fileExists(atPath: check.path) {
                for rel in requiredFiles {
                    let f = dir.appendingPathComponent(rel)
                    guard fm.fileExists(atPath: f.path) else {
                        throw ResourceError(message: "缺少离线运行资源: \(rel)")
                    }
                }
                return dir
            }
        }
        throw ResourceError(message: "未找到 OriginalPlayer 离线资源目录，请重新打包安装。")
    }
}
