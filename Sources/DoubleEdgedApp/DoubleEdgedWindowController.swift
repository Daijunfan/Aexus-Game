import AppKit
import DoubleEdgedCore
import SwiftUI

@MainActor
final class PlayerStageModel: ObservableObject {
    @Published var infHealth: Bool
    @Published var infWeapon: Bool
    @Published var oneHitKill: Bool
    @Published var allUnlocked: Bool
    @Published var coopPlayers: Int
    @Published var selectedStage: Int
    @Published var muted: Bool
    @Published var paused: Bool = false
    @Published var guideVisible: Bool = false

    init(configuration: LaunchConfiguration) {
        self.infHealth = configuration.trainer.infHealth
        self.infWeapon = configuration.trainer.infWeapon
        self.oneHitKill = configuration.trainer.oneHitKill
        self.allUnlocked = configuration.trainer.unlockAllLevels
        self.coopPlayers = configuration.players
        self.selectedStage = configuration.initialStage ?? 1
        self.muted = configuration.startMuted || configuration.silentAudio
    }

    var trainerState: TrainerState {
        TrainerState(
            infHealth: infHealth,
            infWeapon: infWeapon,
            oneHitKill: oneHitKill,
            unlockAllLevels: allUnlocked
        )
    }
}

struct TrainerToolbarStrip: View {
    @ObservedObject var model: PlayerStageModel
    let onToggleInfHealth: () -> Void
    let onToggleInfWeapon: () -> Void
    let onToggleOneHitKill: () -> Void
    let onUnlockAll: () -> Void
    let onSelectPlayers: (Int) -> Void
    let onJumpStage: (Int) -> Void
    let onOpenWorldMap: () -> Void
    let onTogglePause: () -> Void
    let onToggleMute: () -> Void
    let onRestart: () -> Void
    let onToggleGuide: () -> Void

    private let gold = Color(red: 0.96, green: 0.78, blue: 0.36)

    var body: some View {
        HStack(spacing: 8) {
            // Live Zero-Restart Cheat Toggles
            TrainerPillButton(
                title: "无限生命",
                shortcut: "⌘1",
                icon: "heart.fill",
                isActive: model.infHealth,
                activeColor: Color(red: 0.24, green: 0.82, blue: 0.48),
                action: onToggleInfHealth
            )
            TrainerPillButton(
                title: "武器不坏",
                shortcut: "⌘2",
                icon: "shield.fill",
                isActive: model.infWeapon,
                activeColor: Color(red: 0.32, green: 0.68, blue: 0.98),
                action: onToggleInfWeapon
            )
            TrainerPillButton(
                title: "一击必杀",
                shortcut: "⌘3",
                icon: "bolt.fill",
                isActive: model.oneHitKill,
                activeColor: Color(red: 0.96, green: 0.46, blue: 0.26),
                action: onToggleOneHitKill
            )
            TrainerPillButton(
                title: "全关解锁",
                shortcut: "⌘U",
                icon: "lock.open.fill",
                isActive: model.allUnlocked,
                activeColor: gold,
                action: onUnlockAll
            )

            Divider()
                .frame(height: 20)
                .overlay(Color.white.opacity(0.14))

            // 1P / 2P Co-Op Mode Switch
            HStack(spacing: 2) {
                ForEach([1, 2], id: \.self) { count in
                    let selected = model.coopPlayers == count
                    Button {
                        onSelectPlayers(count)
                    } label: {
                        Text(count == 1 ? "1P" : "2P")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(selected ? gold.opacity(0.26) : Color.clear)
                            )
                            .foregroundStyle(selected ? gold : Color.white.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))

            // Direct Stage Selector Menu (1-1 .. 3-4 + World Map)
            Menu {
                Button("打开古希腊选关大地图（全 12 关解锁）") {
                    onOpenWorldMap()
                }
                Divider()
                ForEach(StageCatalog.stages) { stage in
                    Button {
                        onJumpStage(stage.number)
                    } label: {
                        if let boss = stage.bossChineseName {
                            Text("\(stage.code) \(stage.chineseTitle) · [Boss: \(boss)]")
                        } else {
                            Text("\(stage.code) \(stage.chineseTitle)")
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "map.fill")
                        .font(.system(size: 11, weight: .semibold))
                    let code = StageCatalog.stage(number: model.selectedStage)?.code ?? "1-1"
                    Text("选关 \(code)")
                        .font(.system(size: 11.5, weight: .bold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9.5, weight: .bold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).stroke(gold.opacity(0.38), lineWidth: 1))
                .foregroundStyle(gold)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer(minLength: 4)

            // Utility Pills: Pause, Mute, Restart, Non-Activating Guide Window
            CompactActionPill(
                title: model.paused ? "继续" : "暂停",
                icon: model.paused ? "play.fill" : "pause.fill",
                highlighted: model.paused,
                action: onTogglePause
            )
            CompactActionPill(
                title: model.muted ? "已静音" : "声音",
                icon: model.muted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                highlighted: model.muted,
                action: onToggleMute
            )
            CompactActionPill(
                title: "重开",
                icon: "arrow.counterclockwise",
                highlighted: false,
                action: onRestart
            )
            TrainerPillButton(
                title: "出招表",
                shortcut: "⌘/",
                icon: "book.pages.fill",
                isActive: model.guideVisible,
                activeColor: gold,
                action: onToggleGuide
            )
        }
        .padding(.horizontal, 12)
        .frame(height: 46)
        .background(
            LinearGradient(
                colors: [Color(red: 0.13, green: 0.09, blue: 0.08), Color(red: 0.08, green: 0.06, blue: 0.06)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(gold.opacity(0.24))
                .frame(height: 1)
        }
    }
}

private struct TrainerPillButton: View {
    let title: String
    let shortcut: String
    let icon: String
    let isActive: Bool
    let activeColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Circle()
                    .fill(isActive ? activeColor : Color.white.opacity(0.25))
                    .frame(width: 6.5, height: 6.5)
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 11.5, weight: .bold))
                Text(shortcut)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isActive ? activeColor.opacity(0.9) : Color.white.opacity(0.42))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isActive ? activeColor.opacity(0.20) : Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(isActive ? activeColor.opacity(0.75) : Color.white.opacity(0.12), lineWidth: 1)
            )
            .foregroundStyle(isActive ? activeColor : Color(red: 0.92, green: 0.89, blue: 0.84))
        }
        .buttonStyle(.plain)
    }
}

private struct CompactActionPill: View {
    let title: String
    let icon: String
    let highlighted: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(highlighted ? Color.orange.opacity(0.22) : Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(highlighted ? Color.orange.opacity(0.7) : Color.white.opacity(0.12), lineWidth: 1)
            )
            .foregroundStyle(highlighted ? Color.orange : Color(red: 0.90, green: 0.87, blue: 0.82))
        }
        .buttonStyle(.plain)
    }
}

@MainActor
final class DoubleEdgedStageView: NSView {
    static let toolbarHeight: CGFloat = 46

    let model: PlayerStageModel
    let gameView: OriginalGameView
    let toolbarHosting: NSHostingView<TrainerToolbarStrip>
    weak var ownerController: DoubleEdgedWindowController?

    init(configuration: LaunchConfiguration) {
        let stageModel = PlayerStageModel(configuration: configuration)
        self.model = stageModel
        self.gameView = OriginalGameView(configuration: configuration)

        weak var weakSelf: DoubleEdgedStageView?
        let strip = TrainerToolbarStrip(
            model: stageModel,
            onToggleInfHealth: { weakSelf?.toggleInfHealth() },
            onToggleInfWeapon: { weakSelf?.toggleInfWeapon() },
            onToggleOneHitKill: { weakSelf?.toggleOneHitKill() },
            onUnlockAll: { weakSelf?.unlockAllStages() },
            onSelectPlayers: { weakSelf?.setPlayers($0) },
            onJumpStage: { weakSelf?.jumpToStage($0) },
            onOpenWorldMap: { weakSelf?.openWorldMap() },
            onTogglePause: { weakSelf?.togglePause() },
            onToggleMute: { weakSelf?.toggleMute() },
            onRestart: { weakSelf?.restartGame() },
            onToggleGuide: { weakSelf?.ownerController?.toggleGuidePanel() }
        )
        self.toolbarHosting = NSHostingView(rootView: strip)
        super.init(frame: NSRect(x: 0, y: 0, width: 1100, height: 800 + Self.toolbarHeight))
        weakSelf = self

        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        toolbarHosting.translatesAutoresizingMaskIntoConstraints = false
        gameView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(toolbarHosting)
        addSubview(gameView)

        NSLayoutConstraint.activate([
            toolbarHosting.leadingAnchor.constraint(equalTo: leadingAnchor),
            toolbarHosting.trailingAnchor.constraint(equalTo: trailingAnchor),
            toolbarHosting.topAnchor.constraint(equalTo: topAnchor),
            toolbarHosting.heightAnchor.constraint(equalToConstant: Self.toolbarHeight),

            gameView.leadingAnchor.constraint(equalTo: leadingAnchor),
            gameView.trailingAnchor.constraint(equalTo: trailingAnchor),
            gameView.topAnchor.constraint(equalTo: toolbarHosting.bottomAnchor),
            gameView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        gameView.onTelemetryUpdate = { [weak self] telemetry in
            guard let self else { return }
            self.model.infHealth = telemetry.infHealth
            self.model.infWeapon = telemetry.infWeapon
            self.model.oneHitKill = telemetry.oneHitKill
            self.model.allUnlocked = telemetry.allUnlocked
            self.model.paused = telemetry.paused
            if (1...12).contains(telemetry.selectedLevel) {
                self.model.selectedStage = telemetry.selectedLevel
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func toggleInfHealth() {
        model.infHealth.toggle()
        gameView.setCheats(model.trainerState)
        ownerController?.refreshWindowTitle()
    }

    func toggleInfWeapon() {
        model.infWeapon.toggle()
        gameView.setCheats(model.trainerState)
        ownerController?.refreshWindowTitle()
    }

    func toggleOneHitKill() {
        model.oneHitKill.toggle()
        gameView.setCheats(model.trainerState)
        ownerController?.refreshWindowTitle()
    }

    func unlockAllStages() {
        model.allUnlocked = true
        gameView.unlockAllLevels()
        ownerController?.refreshWindowTitle()
    }

    func setPlayers(_ players: Int) {
        model.coopPlayers = players == 2 ? 2 : 1
        gameView.focusCanvas()
    }

    func jumpToStage(_ stage: Int, playersOverride: Int? = nil) {
        let p = playersOverride ?? model.coopPlayers
        model.coopPlayers = p == 2 ? 2 : 1
        model.selectedStage = max(1, min(12, stage))
        model.allUnlocked = true
        gameView.jumpToStage(stage: model.selectedStage, players: model.coopPlayers)
        ownerController?.refreshWindowTitle()
    }

    func openWorldMap() {
        model.allUnlocked = true
        gameView.openWorldMap()
    }

    func togglePause() {
        model.paused.toggle()
        gameView.togglePause()
    }

    func toggleMute() {
        model.muted = gameView.toggleMute()
        ownerController?.refreshWindowTitle()
    }

    func restartGame() {
        gameView.restartGame()
        // Re-apply active trainer flags smoothly once rebooted
        let state = model.trainerState
        if state.infHealth || state.infWeapon || state.oneHitKill || state.unlockAllLevels {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.gameView.setCheats(state)
            }
        }
    }

    func shutdown() {
        gameView.shutdown()
    }
}

@MainActor
final class DoubleEdgedWindowController: NSWindowController, NSWindowDelegate {
    let stageView: DoubleEdgedStageView
    private(set) lazy var guidePanel: DoubleEdgedGuidePanel = {
        let panel = DoubleEdgedGuidePanel(
            onJumpStage: { [weak self] stage, players in
                self?.stageView.jumpToStage(stage, playersOverride: players)
            },
            onRefocusGame: { [weak self] in
                self?.stageView.gameView.focusCanvas()
            }
        )
        panel.onVisibilityChange = { [weak self] visible in
            self?.stageView.model.guideVisible = visible
        }
        return panel
    }()

    init(configuration: LaunchConfiguration) {
        let stage = DoubleEdgedStageView(configuration: configuration)
        self.stageView = stage

        let contentRect = NSRect(
            x: 0,
            y: 0,
            width: 1100,
            height: 800 + DoubleEdgedStageView.toolbarHeight
        )
        let win = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        win.minSize = NSSize(width: 880, height: 640 + DoubleEdgedStageView.toolbarHeight)
        win.collectionBehavior = [.fullScreenPrimary]
        win.appearance = NSAppearance(named: .darkAqua)
        win.backgroundColor = .black
        win.contentView = stage
        win.center()

        super.init(window: win)
        stage.ownerController = self
        win.delegate = self
        refreshWindowTitle()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func showGameWindow() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        stageView.gameView.focusCanvas()
    }

    func toggleGuidePanel() {
        if guidePanel.isVisible {
            guidePanel.close()
        } else {
            guidePanel.showAlongside(mainWindow: window)
        }
        stageView.gameView.focusCanvas()
    }

    func refreshWindowTitle() {
        var badges: [String] = []
        if stageView.model.infHealth { badges.append("无限生命") }
        if stageView.model.infWeapon { badges.append("武器不坏") }
        if stageView.model.oneHitKill { badges.append("一击必杀") }
        if stageView.model.muted { badges.append("静音") }
        let suffix = badges.isEmpty ? "" : " · [" + badges.joined(separator: " / ") + "]"
        window?.title = "Double Edged · 双刃战士\(suffix)"
    }

    func windowWillClose(_ notification: Notification) {
        if guidePanel.isVisible {
            guidePanel.close()
        }
        stageView.shutdown()
    }
}
