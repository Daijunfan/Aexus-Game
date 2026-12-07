import AppKit
import Foundation
import FusionCore
import FusionStorage
import FusionAudio

public enum ActiveLawnTool: Equatable, Sendable {
    case none
    case seedCard(String)
    case shovel
    case glove(pickedRow: Int?, pickedCol: Int?)
    case cobAim(fromRow: Int, fromCol: Int)
}

@MainActor
public final class GameSessionController {
    public private(set) var engine: BattleEngine
    public let saveDB: SaveDatabase
    public private(set) var profile: PlayerProfileRecord

    public var activeTool: ActiveLawnTool = .none {
        didSet { onStateChanged?() }
    }
    public var hoveredCell: (row: Int, col: Int)? = nil {
        didSet { onStateChanged?() }
    }
    public var showModeHubOverlay: Bool = false {
        didSet { onStateChanged?() }
    }
    public var showDeckEditorOverlay: Bool = false {
        didSet { onStateChanged?() }
    }
    public var showBuffPopover: Bool = false {
        didSet { onStateChanged?() }
    }
    public var deckEditorPage: Int = 0 {
        didSet { onStateChanged?() }
    }
    public var statusToast: (text: String, expireAt: TimeInterval)? = nil

    public var onStateChanged: (() -> Void)?
    public var onOpenAlmanacRequested: ((String?) -> Void)?
    public var onOpenTrainerRequested: (() -> Void)?

    private var frameTimer: Timer?
    private var autosaveCounter: Int = 0

    public init(saveDB: SaveDatabase? = nil, initialLevelId: String? = nil) {
        let db = (try? saveDB ?? SaveDatabase()) ?? (try! SaveDatabase(path: ":memory:"))
        self.saveDB = db
        let loaded = db.loadProfile()
        self.profile = loaded

        let targetId = initialLevelId ?? loaded.lastLevelId
        let level = LevelCatalog.byId[targetId] ?? LevelCatalog.adventureLevels[0]
        self.engine = BattleEngine(
            level: level,
            trainer: TrainerState(),
            initialCoins: loaded.coins,
            initialDiamonds: loaded.diamonds,
            discoveredFusionIds: loaded.discoveredRecipes
        )
    }

    public func startLoop(fps: Double = 60.0) {
        stopLoop()
        let interval = 1.0 / max(30.0, min(120.0, fps))
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tickFrame()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.frameTimer = timer
    }

    public func stopLoop() {
        frameTimer?.invalidate()
        frameTimer = nil
    }

    public func tickFrame() {
        let prevPhase = engine.phase
        engine.advanceVisualFrame()
        for cue in engine.drainAudioCues() {
            FusionSoundEngine.shared.play(cue)
        }
        if prevPhase != .victory && engine.phase == .victory {
            profile.completedLevels.insert(engine.level.id)
            if engine.level.subMode == .endlessSurvival {
                profile.endlessBestFlags = max(profile.endlessBestFlags, engine.survivalFlagsCleared)
            }
            syncAndSaveProfile()
            showToast("🎉 关卡胜利！\(engine.level.rewardNote)")
        }
        autosaveCounter += 1
        if autosaveCounter >= 300 {
            autosaveCounter = 0
            syncAndSaveProfile()
        }
        onStateChanged?()
    }

    public func syncAndSaveProfile() {
        profile.coins = engine.coins
        profile.diamonds = engine.diamonds
        profile.lastLevelId = engine.level.id
        profile.discoveredRecipes.formUnion(engine.discoveredFusionIds)
        profile.totalFusionsCount = max(profile.totalFusionsCount, engine.totalFusionsPerformed)
        profile.totalZombiesSlain = max(profile.totalZombiesSlain, engine.totalZombiesDefeated)
        profile.endlessBestFlags = max(profile.endlessBestFlags, engine.survivalFlagsCleared)
        profile.savedTrainer = engine.trainer
        saveDB.saveProfile(profile)
    }

    public func showToast(_ message: String, duration: TimeInterval = 2.6) {
        statusToast = (message, ProcessInfo.processInfo.systemUptime + duration)
        onStateChanged?()
    }

    public func updateTrainer(_ mutate: (inout TrainerState) -> Void) {
        var next = engine.trainer
        mutate(&next)
        engine.trainer = next
        syncAndSaveProfile()
        onStateChanged?()
    }

    public func jumpToLevel(_ level: LevelSpec, offerOpeningBuffDraft: Bool = true) {
        activeTool = .none
        showModeHubOverlay = false
        showDeckEditorOverlay = false
        engine.switchStage(level)
        if offerOpeningBuffDraft && level.mode == .odyssey && engine.activeOdysseyBuffs.isEmpty {
            engine.triggerOdysseyBuffDraft()
        }
        saveDB.logStageJump(level.id)
        syncAndSaveProfile()
        showToast("已自由切换至【\(level.mode.displayName) · \(level.code) \(level.title)】")
        onStateChanged?()
    }

    public func restartCurrentLevel() {
        jumpToLevel(engine.level)
        showToast("🔄 已重新开始本关【\(engine.level.code) \(engine.level.title)】")
    }

    public func selectSeedCard(_ cardId: String) {
        if case .seedCard(let current) = activeTool, current == cardId {
            activeTool = .none
        } else {
            activeTool = .seedCard(cardId)
        }
    }

    public func toggleShovel() {
        if engine.level.subMode == .iZombie {
            showToast("⚠️ 我是僵尸模式不可铲除守方植物")
            return
        }
        if activeTool == .shovel {
            activeTool = .none
        } else {
            activeTool = .shovel
        }
    }

    public func toggleGlove() {
        if engine.level.subMode == .iZombie {
            showToast("⚠️ 我是僵尸模式不可挪动守方植物")
            return
        }
        if case .glove = activeTool {
            activeTool = .none
        } else {
            activeTool = .glove(pickedRow: nil, pickedCol: nil)
        }
    }

    public func handleCellClick(row: Int, col: Int) {
        switch activeTool {
        case .none:
            if let mp = engine.grid[row][col].mainPlant, let sp = PlantCatalog.spec(mp.specId) {
                if sp.attackPattern == .cobArtillery && (mp.attackTimer <= 1.2 || engine.trainer.noCooldown) {
                    activeTool = .cobAim(fromRow: row, fromCol: col)
                    showToast("🎯 已锁定【\(sp.name)】：点击任意格子发射重炮（右键取消）")
                } else {
                    showToast("当前驻防：\(sp.name) (\(mp.hp)/\(mp.maxHP) HP)")
                }
            }
        case .cobAim(let fr, let fc):
            if fr == row && fc == col {
                activeTool = .none
                showToast("已取消手动瞄准")
                return
            }
            if engine.fireCobManual(fromRow: fr, fromCol: fc, targetRow: row, targetCol: col) {
                for cue in engine.drainAudioCues() { FusionSoundEngine.shared.play(cue) }
                showToast("🚀 重炮定点轰击 (\(row + 1)行 \(col + 1)列)！")
            } else {
                for cue in engine.drainAudioCues() { FusionSoundEngine.shared.play(cue) }
                showToast("⏳ 加农炮装填冷却中")
            }
            activeTool = .none

        case .seedCard(let cardId):
            let outcome = engine.plantCard(cardId, row: row, col: col)
            for cue in engine.drainAudioCues() { FusionSoundEngine.shared.play(cue) }
            switch outcome {
            case .planted:
                if !engine.trainer.noCooldown { activeTool = .none }
            case .stacked(_, let cnt):
                showToast("同格叠种成功 (\(cnt)/3)！")
                if !engine.trainer.noCooldown { activeTool = .none }
            case .fedBoost(let pid):
                let nm = PlantCatalog.spec(pid)?.name ?? pid
                showToast("✨ 已为【\(nm)】注入特殊淬炼/充能强化！")
                if !engine.trainer.noCooldown { activeTool = .none }
            case .fused(let resId, let isUlt):
                let nm = PlantCatalog.spec(resId)?.name ?? resId
                showToast(isUlt ? "🌟 究极进化成功：【\(nm)】降临！" : "✨ 实时叠种融合：【\(nm)】！")
                syncAndSaveProfile()
                if !engine.trainer.noCooldown { activeTool = .none }
            case .spawnedIZombie(let zid):
                let nm = ZombieCatalog.spec(zid)?.name ?? zid
                showToast("投放融合僵尸：\(nm)")
            case .shoveled:
                break
            case .failed(let reason):
                showToast("⚠️ \(reason)")
            }
        case .shovel:
            let outcome = engine.shovelCell(row: row, col: col)
            for cue in engine.drainAudioCues() { FusionSoundEngine.shared.play(cue) }
            if case .shoveled(let pid) = outcome {
                showToast("已铲除 \(PlantCatalog.spec(pid)?.name ?? pid)")
                activeTool = .none
            } else if case .failed(let r) = outcome {
                showToast(r)
            }
        case .glove(let pickedRow, let pickedCol):
            if let pr = pickedRow, let pc = pickedCol {
                if pr == row && pc == col {
                    activeTool = .glove(pickedRow: nil, pickedCol: nil)
                    showToast("🧤 已放回原位（未消耗冷却）")
                    return
                }
                let outcome = engine.moveOrFuseWithGlove(fromRow: pr, fromCol: pc, toRow: row, toCol: col)
                for cue in engine.drainAudioCues() { FusionSoundEngine.shared.play(cue) }
                switch outcome {
                case .fused(let resId, let isUlt):
                    let nm = PlantCatalog.spec(resId)?.name ?? resId
                    showToast(isUlt ? "🌟 手套跨格究极合体：【\(nm)】！" : "🧤 手套跨格融合：【\(nm)】！")
                    syncAndSaveProfile()
                    activeTool = .none
                case .planted(let pid):
                    showToast("🧤 已挪移 \(PlantCatalog.spec(pid)?.name ?? pid)")
                    activeTool = .none
                case .stacked(_, let cnt):
                    showToast("🧤 手套合并叠栈 (\(cnt)/3)")
                    activeTool = .none
                case .fedBoost(let pid):
                    let nm = PlantCatalog.spec(pid)?.name ?? pid
                    showToast("✨ 已强化【\(nm)】！")
                    activeTool = .none
                case .failed(let reason):
                    showToast("⚠️ \(reason)")
                    activeTool = .glove(pickedRow: nil, pickedCol: nil)
                default:
                    activeTool = .none
                }
            } else {
                let cell = engine.grid[row][col]
                if cell.mainPlant != nil || cell.shell != nil || cell.carrier != nil {
                    activeTool = .glove(pickedRow: row, pickedCol: col)
                    let pid = cell.mainPlant?.specId ?? cell.shell?.specId ?? cell.carrier?.specId ?? ""
                    showToast("🧤 已抓起【\(PlantCatalog.spec(pid)?.name ?? pid)】，点击空位挪移或点击兼容植物合成！")
                } else {
                    showToast("请先点击一株已在草坪上的植物")
                }
            }
        }
        onStateChanged?()
    }
}
