import AppKit
import GameController
import HoboRenderer
import WebKit

@MainActor
final class PlayerStage: NSView {
    let controls: [StageButton]
    private let heading: NSTextField
    private let bar = StageBar()
    private let surface: NSView
    var activate: ((Int) -> Void)?
    static let barHeight: CGFloat = 47

    init(frame: NSRect, edition: HoboEdition, god: Bool, muted: Bool, surface: NSView) {
        heading = NSTextField(labelWithString: "Hobo \(edition.number)  ·  \(edition.chinese)")
        self.surface = surface
        controls = ["版本大厅", "原版模式", "重新开始", "声音", "键位 / 出招表"].map { title in
            let button = StageButton()
            button.title = title
            button.isBordered = false
            button.focusRingType = .none
            return button
        }
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
        heading.font = .systemFont(ofSize: 16, weight: .semibold)
        heading.lineBreakMode = .byTruncatingTail
        bar.addSubview(heading)
        for (index, button) in controls.enumerated() {
            button.target = self
            button.action = #selector(clicked(_:))
            button.tag = index
            bar.addSubview(button)
        }
        controls[0].toolTip = "返回版本大厅（⌘L）"
        controls[1].toolTip = "切换模式并重新开始本作（⌘G）"
        controls[2].toolTip = "重新开始本作（⌘R）"
        controls[3].toolTip = "静音 / 恢复声音（⌘⌥M）"
        controls[4].toolTip = "键位与本作完整出招表（⌘/）"
        addSubview(surface)
        addSubview(bar)
        updateMode(god, muted: muted)
    }
    @available(*, unavailable) required init?(coder: NSCoder) { return nil }
    func updateMode(_ god: Bool, muted: Bool) {
        controls[1].title = god ? "无限生命 ✓" : "原版模式"
        controls[1].accent = god
        controls[3].title = muted ? "已静音" : "声音"
        controls.forEach { $0.needsDisplay = true }
        needsLayout = true
    }
    @objc private func clicked(_ sender: NSButton) { activate?(sender.tag) }

    override func layout() {
        super.layout()
        surface.frame = NSRect(x: 0, y: 0, width: bounds.width, height: bounds.height - Self.barHeight)
        bar.frame = NSRect(x: 0, y: surface.frame.maxY, width: bounds.width, height: Self.barHeight)
        let widths: [CGFloat] = [76, 96, 75, 66, 100]
        let gap: CGFloat = 7
        let left = bar.bounds.width - 16 - widths.reduce(0, +) - gap * CGFloat(widths.count - 1)
        var x = left
        for (index, button) in controls.enumerated() {
            button.frame = NSRect(x: x, y: 8, width: widths[index], height: 31)
            x += widths[index] + gap
        }
        heading.frame = NSRect(x: 19, y: 12, width: max(50, left - 30), height: 24)
    }

    func setFocus(_ index: Int?) {
        for button in controls { button.selectedForPad = button.tag == index }
    }


}

@MainActor
final class HoboWindowController: NSWindowController, NSWindowDelegate {
    private let defaults: UserDefaults
    private var root: URL?
    private var game: OriginalGameView?
    private var stage: PlayerStage?
    private var lobby: CollectionLobby?
    private var selection: HoboEdition = HoboEdition.all[0]
    private var god = false
    private var muted = false
    private var guidePanel: HoboGuidePanelController?
    private var stripFocus: Int?
    private var timer: Timer?
    private var previousPad: UInt16 = 0
    private var marks: [String: Int] { defaults.dictionary(forKey: "localProgressMarks") as? [String: Int] ?? [:] }
    private var history: [String: Int] { defaults.dictionary(forKey: "localEditionLaunches") as? [String: Int] ?? [:] }

    init(options: HoboLaunchOptions, defaults: UserDefaults = .standard, resourceDirectory: () throws -> URL = { try OriginalResources.directory() }) {
        self.defaults = defaults
        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1200, height: 850)
        let frame = NSRect(x: 0, y: 0, width: max(760, min(1110, screen.width - 50)),
                           height: max(545, min(716, screen.height - 78)))
        let window = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        super.init(window: window)
        window.title = "无敌流浪汉  ·  Hobo Brawl"
        window.contentMinSize = NSSize(width: 760, height: 545)
        window.collectionBehavior = [.fullScreenPrimary, .managed]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        do {
            root = try resourceDirectory()
            god = options.edition == nil && !options.godMode ? defaults.bool(forKey: "lobbyGodMode") : options.godMode
            muted = options.muted || defaults.bool(forKey: "collectionMuted")
            if let id = defaults.string(forKey: "lastOpenedEdition"), let last = HoboEdition.named(id) { selection = last }
            if let edition = options.edition { play(edition) } else { showLobby() }
            timer = Timer(timeInterval: 1.0 / 40, target: self, selector: #selector(pollPad(_:)), userInfo: nil, repeats: true)
            if let timer { RunLoop.main.add(timer, forMode: .common) }
        } catch {
            let message = NSTextField(wrappingLabelWithString: error.localizedDescription)
            message.frame = frame.insetBy(dx: 32, dy: 40)
            window.contentView = message
        }
    }
    @available(*, unavailable) required init?(coder: NSCoder) { return nil }
    private var frame: NSRect { NSRect(origin: .zero, size: window?.contentView?.bounds.size ?? NSSize(width: 1100, height: 710)) }
    func shutdownCleanly() {
        timer?.invalidate(); timer = nil
        teardownPlayer()
        guidePanel?.close(); guidePanel = nil
        window?.contentView = nil
    }
    func windowWillClose(_ notification: Notification) { shutdownCleanly() }
    func windowDidBecomeKey(_ notification: Notification) {
        if let lobby { window?.makeFirstResponder(lobby) }
        else if stripFocus == nil { window?.makeFirstResponder(game) }
    }
    private func teardownPlayer() {
        game?.stopLoading()
        game?.removeFromSuperview()
        game = nil; stage = nil; stripFocus = nil
    }

    func play(_ edition: HoboEdition, godMode: Bool? = nil, forceMute: Bool = false, record: Bool = true) {
        guard let root else { return }
        if let godMode { god = godMode }
        if forceMute { muted = true }
        let bounds = frame
        teardownPlayer(); lobby = nil
        selection = edition
        let player = OriginalGameView(frame: bounds, resources: root, edition: edition, godMode: god, startMuted: muted)
        let content = PlayerStage(frame: bounds, edition: edition, god: god, muted: muted, surface: player)
        content.activate = { [weak self] in self?.performControl($0) }
        game = player; stage = content
        guidePanel?.update(edition: edition)
        window?.contentView = content
        window?.title = edition.fullName + (god ? " · 无限生命" : " · 原版")
        if record {
            var values = history
            values[edition.id, default: 0] += 1
            defaults.set(values, forKey: "localEditionLaunches")
            defaults.set(edition.id, forKey: "lastOpenedEdition")
        }
        window?.makeFirstResponder(player)
    }
    private func showLobby() {
        guard let root else { return }
        let bounds = frame
        teardownPlayer()
        let gallery = CollectionLobby(frame: bounds, root: root, selected: selection.number - 1, godMode: god, history: history, marks: marks)
        gallery.onChoose = { [weak self] in self?.play($0) }
        gallery.onMode = { [weak self] in self?.handleToggleMode(nil) }
        lobby = gallery
        window?.contentView = gallery
        window?.title = "无敌流浪汉  ·  Hobo Brawl"
        window?.makeFirstResponder(gallery)
    }
    private func performControl(_ index: Int) {
        switch index {
        case 0: handleLobby(nil)
        case 1: handleToggleMode(nil)
        case 2: handleReturnToTitle(nil)
        case 3: handleToggleMute(nil)
        case 4: handleHelp(nil)
        default: break
        }
    }
    @objc func handleLobby(_ sender: Any?) { showLobby() }
    @objc func handleToggleMode(_ sender: Any?) {
        god.toggle()
        defaults.set(god, forKey: "lobbyGodMode")
        if let lobby { lobby.setMode(god) }
        else if game != nil {
            play(selection, record: false)
            window?.title = selection.fullName + (god ? " · 已重载为无限生命" : " · 已重载为原版")
        }
    }
    @objc func handleHelp(_ sender: Any?) {
        guard game != nil else { return }
        if let guidePanel, guidePanel.window?.isVisible == true {
            guidePanel.close()
            self.guidePanel = nil
        } else {
            if guidePanel == nil { guidePanel = HoboGuidePanelController(edition: selection) }
            guidePanel?.update(edition: selection)
            guidePanel?.showWindow(nil)
            guidePanel?.window?.orderFrontRegardless()
        }
        stage?.controls[4].title = "键位 / 出招表"
    }
    @objc func handleProgress(_ sender: Any?) {
        guard game != nil else { return }
        var values = marks
        let next = ((values[selection.id] ?? 0) + 1) % 5
        values[selection.id] = next
        defaults.set(values, forKey: "localProgressMarks")
    }
    @objc func handleReturnToTitle(_ sender: Any?) { if game != nil { play(selection, record: false) } }
    @objc func handleTogglePause(_ sender: Any?) {
        game?.evaluateJavaScript("void window.hoboHost?.key('p')", completionHandler: nil)
    }
    @objc func handleToggleQuality(_ sender: Any?) { game?.evaluateJavaScript("void window.hoboHost?.key('q')", completionHandler: nil) }
    @objc func handleToggleMute(_ sender: Any?) {
        muted.toggle()
        defaults.set(muted, forKey: "collectionMuted")
        game?.evaluateJavaScript("void window.hoboHost?.setMuted(\(muted))", completionHandler: nil)
        stage?.updateMode(god, muted: muted)
    }
    private func setStripFocus(_ index: Int?) {
        stripFocus = index
        stage?.setFocus(index)
        game?.setNativeInputSuppressed(index != nil)
        if index == nil { window?.makeFirstResponder(game) }
    }
    @objc private func pollPad(_ timer: Timer) {
        guard window?.isKeyWindow == true else { previousPad = 0; return }
        var mask: UInt16 = 0
        for controller in GCController.controllers() {
            guard let pad = controller.extendedGamepad else { continue }
            let x = pad.leftThumbstick.xAxis.value, y = pad.leftThumbstick.yAxis.value
            let items: [Bool] = [
                pad.dpad.left.isPressed || x < -0.55, pad.dpad.right.isPressed || x > 0.55,
                pad.dpad.down.isPressed || y < -0.55, pad.dpad.up.isPressed || y > 0.55,
                pad.buttonA.isPressed, pad.buttonB.isPressed, pad.buttonY.isPressed,
                pad.buttonOptions?.isPressed == true || (pad.leftThumbstickButton?.isPressed == true && pad.rightThumbstickButton?.isPressed == true),
                pad.buttonX.isPressed
            ]
            for (i, value) in items.enumerated() where value { mask |= UInt16(1) << i }
        }
        let fresh = mask & ~previousPad
        previousPad = mask
        guard fresh != 0 else { return }
        func pressed(_ i: Int) -> Bool { fresh & (UInt16(1) << i) != 0 }
        if let lobby {
            for i in 0..<4 where pressed(i) { lobby.move(UInt16(123 + i)) }
            if pressed(6) { handleToggleMode(nil) }
            if pressed(4) { lobby.confirm() }
        } else if pressed(7) { setStripFocus(stripFocus == nil ? 0 : nil) }
        else if let focus = stripFocus {
            if pressed(0) { setStripFocus((focus + 4) % 5) }
            if pressed(1) { setStripFocus((focus + 1) % 5) }
            if pressed(5) { setStripFocus(nil) }
            if pressed(4) { setStripFocus(nil); performControl(focus) }
        }
    }
}

extension HoboWindowController {
    /// Exercise the same selectors, keyboard handling and WebKit routes as an interactive window.
    /// The unordered window never activates, and the disposable defaults suite holds every local change.
    static func checkLobbyRouting() throws {
        func failure(_ reason: String) -> NSError {
            NSError(domain: "HoboCollection.SelfTest", code: 1, userInfo: [NSLocalizedDescriptionKey: reason])
        }
        let suite = "HoboBrawl.Offscreen." + UUID().uuidString
        guard let preferences = UserDefaults(suiteName: suite) else { throw failure("isolated defaults unavailable") }
        let controller = HoboWindowController(options: try HoboLaunchOptions([]), defaults: preferences)
        defer {
            controller.shutdownCleanly()
            controller.window?.close()
            preferences.removePersistentDomain(forName: suite)
        }
        guard let lobby = controller.lobby, let window = controller.window, !window.isVisible else {
            throw failure("unordered collection window did not open to the lobby")
        }
        func key(_ code: UInt16, characters: String) throws {
            guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code) else {
                throw failure("could not create key \(code)")
            }
            lobby.keyDown(with: event)
        }
        func click(_ index: Int) throws {
            guard let button = controller.stage?.controls[index], let action = button.action,
                  button.sendAction(action, to: button.target) else { throw failure("toolbar action \(index) unavailable") }
        }
        func checkRoute(_ mode: String) throws {
            guard let player = controller.game else { throw failure("player missing after navigation") }
            let script = """
                (() => {
                   const h = window.hoboHost;
                   if (h?.error) return 'error: ' + h.error;
                   if (!h?.ready || !h.player?.ruffle().metadata) return 'loading';
                   return [h.edition,h.mode,h.source,h.player.ruffle().volume].join('|');
                })()
                """
            let expected = "hobo2|\(mode)|./editions/hobo2/\(mode).swf|0"
            var last = "loading"
            var inFlight = false
            let deadline = ProcessInfo.processInfo.systemUptime + 40
            while ProcessInfo.processInfo.systemUptime < deadline {
                if !inFlight, !player.isLoading {
                    inFlight = true
                    player.evaluateJavaScript(script) { result, _ in
                        if let value = result as? String { last = value }
                        inFlight = false
                    }
                }
                _ = RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.035))
                if last == expected {
                    print("LOBBY_ROUTE \(last)")
                    return
                }
                if last != "loading" { throw failure("expected \(expected), observed \(last)") }
            }
            throw failure("timed out waiting for \(expected): \(last)")
        }
        try key(124, characters: "")
        try key(5, characters: "g")
        try key(36, characters: "\r")
        try checkRoute("god")
        try click(3)
        guard controller.muted, controller.stage?.controls[3].title == "已静音" else { throw failure("mute action failed") }
        try click(4)
        guard controller.guidePanel != nil else { throw failure("independent guide panel was not created") }
        controller.handleProgress(nil)
        guard preferences.dictionary(forKey: "localProgressMarks")?["hobo2"] as? Int == 1 else {
            throw failure("checkpoint not saved in isolated suite")
        }
        try click(4)
        guard controller.guidePanel == nil else { throw failure("guide panel did not close") }
        try click(1)
        try checkRoute("original")
        let oldPlayer = controller.game
        try click(2)
        guard controller.game !== oldPlayer else { throw failure("restart did not replace the player") }
        try checkRoute("original")
        try click(0)
        guard controller.lobby != nil, controller.game == nil, !window.isVisible,
              controller.history["hobo2"] == 1 else { throw failure("return to collection or launch record failed") }
        print("LOBBY_ACTIONS_OK edition=hobo2 help=combos,passwords checkpoint=1 mute=on restart=ok back=ok")
    }
}
