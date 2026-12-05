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
    private var help: NSScrollView?
    private var helpBody: NSView?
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
        help?.frame = surface.frame
        if let help, let text = helpBody as? NSTextView {
            let width = help.contentSize.width
            text.frame.size.width = width
            text.textContainer?.containerSize.width = width - 48
        }
    }

    func setFocus(_ index: Int?) {
        for button in controls { button.selectedForPad = button.tag == index }
    }

    func showHelp(_ visible: Bool, edition: HoboEdition, mark: Int) {
        help?.removeFromSuperview(); help = nil; helpBody = nil
        guard visible else { return }
        let scroll = NSScrollView(frame: surface.frame)
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = true
        scroll.backgroundColor = .textBackgroundColor
        let text = NSTextView(frame: NSRect(x: 0, y: 0, width: max(300, bounds.width), height: max(260, surface.frame.height)))
        text.isEditable = false
        text.isSelectable = true
        text.isVerticallyResizable = true
        text.autoresizingMask = [.width]
        text.textContainerInset = NSSize(width: 24, height: 20)
        text.textContainer?.widthTracksTextView = true
        let heading = NSAttributedString(string: edition.fullName + "　" + edition.chinese + "\n\n",
                                        attributes: [.font: NSFont.systemFont(ofSize: 23, weight: .bold), .foregroundColor: NSColor.labelColor])
        let guide = NSMutableAttributedString(attributedString: heading)
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 4
        let progress = "本机进度　" + (edition.progressLabel(mark) ?? "尚未标记") + "　·　按 ⌘⇧P 或手柄 X 依次标记检查点 1–3、通关或清除。\n\n"
        guide.append(NSAttributedString(string: progress + edition.controls, attributes: [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.labelColor, .paragraphStyle: style]))
        text.textStorage?.setAttributedString(guide)
        scroll.documentView = text
        addSubview(scroll, positioned: .above, relativeTo: surface)
        help = scroll; helpBody = text
        controls[4].title = "收起"
        needsLayout = true
    }

    var visibleGuide: String? { help?.superview == nil ? nil : (helpBody as? NSTextView)?.string }

    func scrollHelp(by delta: CGFloat) {
        guard let scroll = help, let document = scroll.documentView else { return }
        let y = min(max(0, scroll.contentView.bounds.minY + delta), max(0, document.frame.height - scroll.contentSize.height))
        scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
        scroll.reflectScrolledClipView(scroll.contentView)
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
    private var helpOpen = false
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
        window?.contentView = nil
    }
    func windowWillClose(_ notification: Notification) { shutdownCleanly() }
    func windowDidBecomeKey(_ notification: Notification) {
        if let lobby { window?.makeFirstResponder(lobby) }
        else if !helpOpen && stripFocus == nil { window?.makeFirstResponder(game) }
    }
    private func teardownPlayer() {
        game?.stopLoading()
        game?.removeFromSuperview()
        game = nil; stage = nil; helpOpen = false; stripFocus = nil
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
        helpOpen.toggle()
        stage?.showHelp(helpOpen, edition: selection, mark: marks[selection.id] ?? 0)
        if !helpOpen { stage?.controls[4].title = "出招表" }
        setStripFocus(nil)
    }
    @objc func handleProgress(_ sender: Any?) {
        guard game != nil else { return }
        var values = marks
        let next = ((values[selection.id] ?? 0) + 1) % 5
        values[selection.id] = next
        defaults.set(values, forKey: "localProgressMarks")
        if helpOpen { stage?.showHelp(true, edition: selection, mark: next) }
        else { handleHelp(nil) }
    }
    @objc func handleReturnToTitle(_ sender: Any?) { if game != nil { play(selection, record: false) } }
    @objc func handleTogglePause(_ sender: Any?) {
        if helpOpen { handleHelp(nil) }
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
        game?.setNativeInputSuppressed(index != nil || helpOpen)
        if index == nil && !helpOpen { window?.makeFirstResponder(game) }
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
        } else if helpOpen {
            if pressed(8) { handleProgress(nil) }
            if pressed(2) { stage?.scrollHelp(by: 130) }
            if pressed(3) { stage?.scrollHelp(by: -130) }
            if pressed(4) || pressed(5) || pressed(7) { handleHelp(nil) }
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
        guard controller.helpOpen, let text = controller.stage?.visibleGuide,
              text.contains("ASAS"), text.contains("DROPSOAP") else { throw failure("edition-specific move list missing") }
        controller.handleProgress(nil)
        guard preferences.dictionary(forKey: "localProgressMarks")?["hobo2"] as? Int == 1 else {
            throw failure("checkpoint not saved in isolated suite")
        }
        try click(4)
        guard !controller.helpOpen else { throw failure("guide did not close") }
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
