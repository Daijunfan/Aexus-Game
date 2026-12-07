import AppKit
import Foundation

private enum MutinyPalette {
    static let barBg = NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.10, green: 0.11, blue: 0.14, alpha: 1)
            : NSColor(srgbRed: 0.95, green: 0.96, blue: 0.97, alpha: 1)
    }
    static let cardBg = NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.17, green: 0.19, blue: 0.23, alpha: 1)
            : NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    }
    static let badgeBg = NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.20, green: 0.24, blue: 0.30, alpha: 1)
            : NSColor(srgbRed: 0.89, green: 0.91, blue: 0.95, alpha: 1)
    }
    static let border = NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.14)
            : NSColor(white: 0, alpha: 0.12)
    }
    static let redAccent = NSColor(srgbRed: 0.84, green: 0.18, blue: 0.19, alpha: 1)
    static let goldAccent = NSColor(srgbRed: 0.82, green: 0.54, blue: 0.06, alpha: 1)
    static let tealAccent = NSColor(srgbRed: 0.13, green: 0.56, blue: 0.44, alpha: 1)
    static let blueAccent = NSColor(srgbRed: 0.18, green: 0.48, blue: 0.82, alpha: 1)
}

@MainActor
final class MutinyToolbarButton: NSButton {
    var activeFill: NSColor? { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let path = NSBezierPath(roundedRect: rect, xRadius: 7, yRadius: 7)
        (activeFill ?? MutinyPalette.cardBg).setFill()
        path.fill()
        (isHighlighted ? MutinyPalette.redAccent : MutinyPalette.border).setStroke()
        path.lineWidth = isHighlighted ? 1.6 : 1.0
        path.stroke()

        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let color: NSColor = (activeFill != nil) ? .white : .labelColor
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        let text = NSAttributedString(string: title, attributes: attrs)
        let h = ceil(text.size().height)
        text.draw(in: NSRect(x: 3, y: floor((bounds.height - h) / 2), width: bounds.width - 6, height: h + 2))
    }
}

@MainActor
private final class MutinyToolbarBar: NSView {
    override func draw(_ dirtyRect: NSRect) {
        MutinyPalette.barBg.setFill()
        bounds.fill()
        MutinyPalette.border.setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
    }
}

@MainActor
final class MutinyStageView: NSView {
    static let barHeight: CGFloat = 46

    private let bar = MutinyToolbarBar()
    private let titleLabel = NSTextField(labelWithString: "海盗军团抢宝藏")
    private let statusLabel = NSTextField(labelWithString: "2008 原版离线")
    private let infHPButton = MutinyToolbarButton()
    private let infAmmoButton = MutinyToolbarButton()
    private let unlockButton = MutinyToolbarButton()
    private let levelMenuButton = MutinyToolbarButton()
    private let restartButton = MutinyToolbarButton()
    private let muteButton = MutinyToolbarButton()
    private let guideButton = MutinyToolbarButton()
    private let surface: NSView

    var onToggleInfHP: (() -> Void)?
    var onToggleInfAmmo: (() -> Void)?
    var onToggleUnlockAll: (() -> Void)?
    var onShowLevelMenu: ((NSButton) -> Void)?
    var onRestart: (() -> Void)?
    var onToggleMute: (() -> Void)?
    var onToggleGuide: (() -> Void)?

    init(frame: NSRect, state: MutinyLiveState, muted: Bool, guideOpen: Bool, surface: NSView) {
        self.surface = surface
        super.init(frame: frame)
        autoresizingMask = [.width, .height]

        titleLabel.font = .systemFont(ofSize: 14.5, weight: .bold)
        titleLabel.lineBreakMode = .byTruncatingTail
        bar.addSubview(titleLabel)

        statusLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        bar.addSubview(statusLabel)

        let specs: [(MutinyToolbarButton, Selector, String)] = [
            (infHPButton, #selector(tapInfHP), "己方海盗无限生命：承受爆炸/火焰/海啸零扣血，随时开关不重载（⌘1）"),
            (infAmmoButton, #selector(tapInfAmmo), "全 15 种原版武器无限弹药：回合内即时生效与还原，零重载（⌘2）"),
            (unlockButton, #selector(tapUnlock), "一键解锁单人 15 关宝藏地图与双人 18 关竞技场（⌘U）"),
            (levelMenuButton, #selector(tapLevelMenu), "自由挑选单人 15 关或双人 18 关任意地图直接开打（⌘L）"),
            (restartButton, #selector(tapRestart), "重新载入游戏（⌘R）"),
            (muteButton, #selector(tapMute), "静音 / 恢复原作配乐（⌥⌘M）"),
            (guideButton, #selector(tapGuide), "打开独立非激活「15 种武器与双人键位」辅助窗口，主游戏零冻结（⌘/）")
        ]
        for (btn, action, tip) in specs {
            btn.isBordered = false
            btn.focusRingType = .none
            btn.target = self
            btn.action = action
            btn.toolTip = tip
            bar.addSubview(btn)
        }
        levelMenuButton.title = "选关直达 ▾"
        restartButton.title = "重开"

        addSubview(surface)
        addSubview(bar)
        update(state: state, muted: muted, guideOpen: guideOpen)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func update(state: MutinyLiveState, muted: Bool, guideOpen: Bool) {
        infHPButton.title = state.infHP ? "无限生命 ✓" : "无限生命"
        infHPButton.activeFill = state.infHP ? MutinyPalette.redAccent : nil

        infAmmoButton.title = state.infAmmo ? "无限弹药 ✓" : "无限弹药"
        infAmmoButton.activeFill = state.infAmmo ? MutinyPalette.goldAccent : nil

        let unlockedAll = state.allUnlocked || state.u1p >= 15
        unlockButton.title = unlockedAll ? "全关已开 ✓" : "全关解锁"
        unlockButton.activeFill = unlockedAll ? MutinyPalette.tealAccent : nil

        muteButton.title = muted ? "静音" : "声音"
        muteButton.activeFill = muted ? MutinyPalette.blueAccent : nil

        guideButton.title = guideOpen ? "武器键位 ✓" : "武器与键位"
        guideButton.activeFill = guideOpen ? MutinyPalette.blueAccent : nil

        statusLabel.stringValue = state.statusBadgeText
        needsLayout = true
    }

    override func layout() {
        super.layout()
        surface.frame = NSRect(x: 0, y: 0, width: bounds.width, height: max(0, bounds.height - Self.barHeight))
        bar.frame = NSRect(x: 0, y: surface.frame.maxY, width: bounds.width, height: Self.barHeight)

        let items: [(MutinyToolbarButton, CGFloat)] = [
            (infHPButton, 84),
            (infAmmoButton, 84),
            (unlockButton, 84),
            (levelMenuButton, 88),
            (restartButton, 52),
            (muteButton, 52),
            (guideButton, 88)
        ]
        let gap: CGFloat = 6
        let totalW = items.reduce(0) { $0 + $1.1 } + gap * CGFloat(items.count - 1)
        var x = bar.bounds.width - 14 - totalW
        for (btn, w) in items {
            btn.frame = NSRect(x: x, y: 8, width: w, height: 30)
            x += w + gap
        }

        let availLeft = max(90, bar.bounds.width - totalW - 36)
        titleLabel.stringValue = availLeft >= 310 ? "海盗军团抢宝藏 · Mutiny" : "海盗军团抢宝藏"
        titleLabel.sizeToFit()
        let titleW = min(availLeft, ceil(titleLabel.frame.width))
        titleLabel.frame = NSRect(x: 14, y: 13, width: titleW, height: 20)

        let remainStatusW = availLeft - titleW - 10
        if remainStatusW >= 80 {
            statusLabel.isHidden = false
            statusLabel.frame = NSRect(x: titleLabel.frame.maxX + 10, y: 14, width: remainStatusW, height: 18)
        } else {
            statusLabel.isHidden = true
        }
    }

    @objc private func tapInfHP() { onToggleInfHP?() }
    @objc private func tapInfAmmo() { onToggleInfAmmo?() }
    @objc private func tapUnlock() { onToggleUnlockAll?() }
    @objc private func tapLevelMenu() { onShowLevelMenu?(levelMenuButton) }
    @objc private func tapRestart() { onRestart?() }
    @objc private func tapMute() { onToggleMute?() }
    @objc private func tapGuide() { onToggleGuide?() }
}

@MainActor
final class MutinyWindowController: NSWindowController, NSWindowDelegate {
    private let defaults: UserDefaults
    private var resourcesRoot: URL?
    private(set) var gameView: OriginalGameView?
    private(set) var stageView: MutinyStageView?
    private var guidePanel: MutinyGuidePanel?
    private var muted = false
    private(set) var guideOpen = false
    private var launchOptions: MutinyLaunchOptions

    init(options: MutinyLaunchOptions, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.launchOptions = options
        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1280, height: 860)
        // Native Mutiny stage is 550x400 (11:8). Default window fits cleanly at 2x (1100x846).
        let targetW = max(780, min(1100, screen.width - 60))
        let targetH = max(610, min(846, screen.height - 60))
        let rect = NSRect(x: 0, y: 0, width: targetW, height: targetH)
        let window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        super.init(window: window)
        window.title = "海盗军团抢宝藏 · Mutiny"
        window.contentMinSize = NSSize(width: 760, height: 560)
        window.collectionBehavior = [.fullScreenPrimary, .managed]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()

        do {
            resourcesRoot = try OriginalResources.directory()
            muted = options.muted || defaults.bool(forKey: "mutinyMuted")
            mountLiveStage(options: options, muted: muted)
        } catch {
            let label = NSTextField(wrappingLabelWithString: error.localizedDescription)
            label.frame = rect.insetBy(dx: 32, dy: 40)
            window.contentView = label
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func shutdownCleanly() {
        guidePanel?.orderOut(nil)
        guidePanel = nil
        gameView?.stopLoading()
        gameView?.removeFromSuperview()
        gameView = nil
        stageView = nil
        window?.contentView = nil
    }

    func windowWillClose(_ notification: Notification) {
        shutdownCleanly()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        window?.makeFirstResponder(gameView)
    }

    private func mountLiveStage(options: MutinyLaunchOptions, muted newMuted: Bool) {
        guard let root = resourcesRoot else { return }
        muted = newMuted
        defaults.set(muted, forKey: "mutinyMuted")

        let bounds = NSRect(origin: .zero, size: window?.contentView?.bounds.size ?? NSSize(width: 1100, height: 846))
        gameView?.stopLoading()
        gameView?.removeFromSuperview()

        let webView = OriginalGameView(frame: bounds, resources: root, options: options, startMuted: muted)
        let stage = MutinyStageView(frame: bounds, state: webView.liveState, muted: muted, guideOpen: guideOpen, surface: webView)

        webView.onLiveStateChanged = { [weak self] st in
            guard let self else { return }
            self.stageView?.update(state: st, muted: self.muted, guideOpen: self.guideOpen)
            self.updateWindowTitle(with: st)
        }

        stage.onToggleInfHP = { [weak self] in self?.handleToggleInfiniteHealth(nil) }
        stage.onToggleInfAmmo = { [weak self] in self?.handleToggleInfiniteAmmo(nil) }
        stage.onToggleUnlockAll = { [weak self] in self?.handleToggleUnlockAll(nil) }
        stage.onShowLevelMenu = { [weak self] btn in self?.presentLevelMenu(anchoredTo: btn) }
        stage.onRestart = { [weak self] in self?.handleRestart(nil) }
        stage.onToggleMute = { [weak self] in self?.handleToggleMute(nil) }
        stage.onToggleGuide = { [weak self] in self?.handleToggleGuide(nil) }

        gameView = webView
        stageView = stage
        window?.contentView = stage
        updateWindowTitle(with: webView.liveState)
        window?.makeFirstResponder(webView)
    }

    private func updateWindowTitle(with st: MutinyLiveState) {
        var tags: [String] = []
        if st.infHP { tags.append("无限生命") }
        if st.infAmmo { tags.append("无限弹药") }
        if st.allUnlocked || st.u1p >= 15 { tags.append("全33关已开") }
        let suffix = tags.isEmpty ? "经典原版" : tags.joined(separator: " + ")
        window?.title = "海盗军团抢宝藏 · Mutiny（\(suffix)）"
    }

    func applyURLCommand(mode: MutinyMode, muted: Bool?, level: Int?) {
        self.muted = muted ?? self.muted
        defaults.set(self.muted, forKey: "mutinyMuted")
        gameView?.setMuted(self.muted)
        if mode == .god {
            gameView?.evaluateJavaScript("void window.mutinyHost?.setGodMode(true)", completionHandler: nil)
        } else {
            gameView?.evaluateJavaScript("void window.mutinyHost?.setGodMode(false)", completionHandler: nil)
        }
        if let level, (1...33).contains(level) {
            gameView?.jumpTo(String(level))
        }
        if let st = gameView?.liveState {
            stageView?.update(state: st, muted: self.muted, guideOpen: guideOpen)
        }
    }

    private func ensureGuidePanel() -> MutinyGuidePanel {
        if let panel = guidePanel { return panel }
        let panel = MutinyGuidePanel()
        panel.onVisibilityChanged = { [weak self] visible in
            guard let self else { return }
            self.guideOpen = visible
            if let st = self.gameView?.liveState {
                self.stageView?.update(state: st, muted: self.muted, guideOpen: visible)
            }
        }
        guidePanel = panel
        return panel
    }

    func buildLevelSelectMenu(includeKeyEquivalents: Bool = false) -> NSMenu {
        let menu = NSMenu(title: "选关直达")
        let curState = gameView?.liveState ?? MutinyLiveState()

        let map1p = NSMenuItem(
            title: "单人宝藏地图（15 关总览）",
            action: #selector(handleOpen1PMap(_:)),
            keyEquivalent: includeKeyEquivalents ? "l" : ""
        )
        map1p.target = self
        map1p.state = curState.is1PMap ? .on : .off
        menu.addItem(map1p)

        let map2p = NSMenuItem(
            title: "双人同屏选关页（18 张地图）",
            action: #selector(handleOpen2PMap(_:)),
            keyEquivalent: includeKeyEquivalents ? "l" : ""
        )
        if includeKeyEquivalents { map2p.keyEquivalentModifierMask = [.command, .shift] }
        map2p.target = self
        map2p.state = curState.is2PMap ? .on : .off
        menu.addItem(map2p)

        let replay = NSMenuItem(
            title: "重玩当前关卡（零重载保留作弊）",
            action: #selector(handleReplayCurrentStage(_:)),
            keyEquivalent: includeKeyEquivalents ? "r" : ""
        )
        if includeKeyEquivalents { replay.keyEquivalentModifierMask = [.command, .shift] }
        replay.target = self
        menu.addItem(replay)

        menu.addItem(.separator())

        let campaignSub = NSMenu(title: "单人战役 15 关直达")
        for entry in MutinyLevelCatalog.campaignLevels {
            let item = NSMenuItem(
                title: "\(entry.title)  —  \(entry.enemySummary)",
                action: #selector(handleJumpToLevelItem(_:)),
                keyEquivalent: ""
            )
            item.tag = entry.id
            item.target = self
            item.state = (curState.frame == 120 && curState.level == entry.id) ? .on : .off
            campaignSub.addItem(item)
        }
        let campaignRoot = NSMenuItem(title: "单人战役 15 关直达", action: nil, keyEquivalent: "")
        campaignRoot.submenu = campaignSub
        menu.addItem(campaignRoot)

        let versusSub = NSMenu(title: "双人同屏对战 18 关直达")
        for entry in MutinyLevelCatalog.twoPlayerLevels {
            let item = NSMenuItem(
                title: entry.title,
                action: #selector(handleJumpToLevelItem(_:)),
                keyEquivalent: ""
            )
            item.tag = entry.id
            item.target = self
            item.state = (curState.frame == 120 && curState.level == entry.id) ? .on : .off
            versusSub.addItem(item)
        }
        let versusRoot = NSMenuItem(title: "双人同屏对战 18 关直达", action: nil, keyEquivalent: "")
        versusRoot.submenu = versusSub
        menu.addItem(versusRoot)

        return menu
    }

    private func presentLevelMenu(anchoredTo button: NSButton) {
        let menu = buildLevelSelectMenu(includeKeyEquivalents: false)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
        // Return first responder immediately to gameView so camera keys stay active
        window?.makeFirstResponder(gameView)
    }

    @objc func handleToggleInfiniteHealth(_ sender: Any?) {
        gameView?.toggleInfiniteHealth()
        window?.makeFirstResponder(gameView)
    }

    @objc func handleToggleInfiniteAmmo(_ sender: Any?) {
        gameView?.toggleInfiniteAmmo()
        window?.makeFirstResponder(gameView)
    }

    @objc func handleToggleMode(_ sender: Any?) {
        gameView?.toggleGodCombo()
        window?.makeFirstResponder(gameView)
    }

    @objc func handleToggleUnlockAll(_ sender: Any?) {
        gameView?.toggleAllLevelsUnlocked()
        window?.makeFirstResponder(gameView)
    }

    @objc func handleOpen1PMap(_ sender: Any?) {
        gameView?.jumpTo("map1p")
        window?.makeFirstResponder(gameView)
    }

    @objc func handleOpen2PMap(_ sender: Any?) {
        gameView?.jumpTo("map2p")
        window?.makeFirstResponder(gameView)
    }

    @objc func handleReplayCurrentStage(_ sender: Any?) {
        gameView?.replayCurrentStageZeroReload()
        window?.makeFirstResponder(gameView)
    }

    @objc func handleJumpToLevelItem(_ sender: NSMenuItem) {
        let lv = sender.tag
        guard (1...33).contains(lv) else { return }
        gameView?.jumpTo(String(lv))
        window?.makeFirstResponder(gameView)
    }

    @objc func handleRestart(_ sender: Any?) {
        gameView?.restartFullSession()
        window?.makeFirstResponder(gameView)
    }

    @objc func handleToggleMute(_ sender: Any?) {
        muted.toggle()
        defaults.set(muted, forKey: "mutinyMuted")
        gameView?.setMuted(muted)
        if let st = gameView?.liveState {
            stageView?.update(state: st, muted: muted, guideOpen: guideOpen)
        }
        window?.makeFirstResponder(gameView)
    }

    @objc func handleToggleGuide(_ sender: Any?) {
        let panel = ensureGuidePanel()
        if panel.isVisible {
            panel.hideGuide()
        } else {
            panel.showAlongside(parentWindow: window)
        }
        // Main game window remains key & unpaused!
        window?.makeFirstResponder(gameView)
    }
}
