import AppKit
import Foundation

private enum MutinyPalette {
    static let barBg = NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.11, green: 0.12, blue: 0.14, alpha: 1)
            : NSColor(srgbRed: 0.96, green: 0.96, blue: 0.97, alpha: 1)
    }
    static let cardBg = NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.17, green: 0.19, blue: 0.22, alpha: 1)
            : NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
    }
    static let border = NSColor(name: nil) { a in
        a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.14)
            : NSColor(white: 0, alpha: 0.12)
    }
    static let accent = NSColor(srgbRed: 0.84, green: 0.18, blue: 0.19, alpha: 1)
    static let accentText = NSColor.white
}

@MainActor
private final class MutinyToolbarButton: NSButton {
    var accented = false { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 1, dy: 1)
        let path = NSBezierPath(roundedRect: rect, xRadius: 7, yRadius: 7)
        (accented ? MutinyPalette.accent : MutinyPalette.cardBg).setFill()
        path.fill()
        (isHighlighted ? MutinyPalette.accent : MutinyPalette.border).setStroke()
        path.lineWidth = isHighlighted ? 1.8 : 1.0
        path.stroke()

        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let color: NSColor = accented ? MutinyPalette.accentText : .labelColor
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.5, weight: .semibold),
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        let text = NSAttributedString(string: title, attributes: attrs)
        let h = ceil(text.size().height)
        text.draw(in: NSRect(x: 4, y: floor((bounds.height - h) / 2), width: bounds.width - 8, height: h + 2))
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
private final class MutinyStageView: NSView {
    static let barHeight: CGFloat = 46
    private let bar = MutinyToolbarBar()
    private let titleLabel = NSTextField(labelWithString: "海盗军团抢宝藏  ·  Mutiny (2008)")
    private let modeButton = MutinyToolbarButton()
    private let restartButton = MutinyToolbarButton()
    private let muteButton = MutinyToolbarButton()
    private let guideButton = MutinyToolbarButton()
    private let surface: NSView
    private var guideView: NSScrollView?
    private var guideText: NSTextView?

    var onToggleMode: (() -> Void)?
    var onRestart: (() -> Void)?
    var onToggleMute: (() -> Void)?
    var onToggleGuide: (() -> Void)?

    init(frame: NSRect, mode: MutinyMode, muted: Bool, surface: NSView) {
        self.surface = surface
        super.init(frame: frame)
        autoresizingMask = [.width, .height]

        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingTail
        bar.addSubview(titleLabel)

        let buttons: [(MutinyToolbarButton, Selector, String)] = [
            (modeButton, #selector(tapMode), "切换经典原版 / 无敌爽玩版（⌘G）"),
            (restartButton, #selector(tapRestart), "重新载入当前模式（⌘R）"),
            (muteButton, #selector(tapMute), "静音 / 恢复原作配乐（⌘⌥M）"),
            (guideButton, #selector(tapGuide), "查看原版 15 种武器与双人操作指南（⌘/）")
        ]
        for (btn, action, tip) in buttons {
            btn.isBordered = false
            btn.focusRingType = .none
            btn.target = self
            btn.action = action
            btn.toolTip = tip
            bar.addSubview(btn)
        }
        restartButton.title = "重新开始"
        guideButton.title = "15 种武器指南"

        addSubview(surface)
        addSubview(bar)
        update(mode: mode, muted: muted, guideOpen: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func update(mode: MutinyMode, muted: Bool, guideOpen: Bool) {
        modeButton.title = mode == .god ? "无敌爽玩 ✓" : "经典原版"
        modeButton.accented = (mode == .god)
        muteButton.title = muted ? "已静音" : "声音"
        guideButton.title = guideOpen ? "收起指南" : "15 种武器指南"
        guideButton.accented = guideOpen
        needsLayout = true
    }

    func setGuideVisible(_ visible: Bool) {
        guideView?.removeFromSuperview()
        guideView = nil
        guideText = nil
        guard visible else { return }

        let scroll = NSScrollView(frame: surface.frame)
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = true
        scroll.backgroundColor = .textBackgroundColor

        let text = NSTextView(frame: NSRect(x: 0, y: 0, width: max(360, bounds.width), height: max(300, surface.frame.height)))
        text.isEditable = false
        text.isSelectable = true
        text.isVerticallyResizable = true
        text.autoresizingMask = [.width]
        text.textContainerInset = NSSize(width: 28, height: 22)
        text.textContainer?.widthTracksTextView = true

        let content = NSMutableAttributedString()
        content.append(NSAttributedString(
            string: "《海盗军团抢宝藏》· Nitrome Mutiny (2008) 15 种原版武器与键位速查\n\n",
            attributes: [.font: NSFont.systemFont(ofSize: 20, weight: .bold), .foregroundColor: NSColor.labelColor]
        ))
        let bodyStyle = NSMutableParagraphStyle()
        bodyStyle.lineSpacing = 4.5
        content.append(NSAttributedString(
            string: Self.guideMarkdownText,
            attributes: [.font: NSFont.systemFont(ofSize: 13.5), .foregroundColor: NSColor.labelColor, .paragraphStyle: bodyStyle]
        ))
        text.textStorage?.setAttributedString(content)
        scroll.documentView = text
        addSubview(scroll, positioned: .above, relativeTo: surface)
        guideView = scroll
        guideText = text
        needsLayout = true
    }

    override func layout() {
        super.layout()
        surface.frame = NSRect(x: 0, y: 0, width: bounds.width, height: max(0, bounds.height - Self.barHeight))
        bar.frame = NSRect(x: 0, y: surface.frame.maxY, width: bounds.width, height: Self.barHeight)

        let items: [(MutinyToolbarButton, CGFloat)] = [
            (modeButton, 98),
            (restartButton, 76),
            (muteButton, 66),
            (guideButton, 108)
        ]
        let gap: CGFloat = 8
        let totalW = items.reduce(0) { $0 + $1.1 } + gap * CGFloat(items.count - 1)
        var x = bar.bounds.width - 16 - totalW
        for (btn, w) in items {
            btn.frame = NSRect(x: x, y: 8, width: w, height: 30)
            x += w + gap
        }
        titleLabel.frame = NSRect(x: 16, y: 12, width: max(80, bar.bounds.width - totalW - 48), height: 22)
        guideView?.frame = surface.frame
        if let guideView, let guideText {
            let w = guideView.contentSize.width
            guideText.frame.size.width = w
            guideText.textContainer?.containerSize.width = w - 56
        }
    }

    @objc private func tapMode() { onToggleMode?() }
    @objc private func tapRestart() { onRestart?() }
    @objc private func tapMute() { onToggleMute?() }
    @objc private func tapGuide() { onToggleGuide?() }

    private static let guideMarkdownText = """
    【模式说明】
    • 经典原版：100% 原始 2008 Nitrome《Mutiny》Flash SWF，原汁原味 15 关单人剧情 + 18 关双人同屏对战，纯离线运行。
    • 无敌爽玩版：己方海盗（1P 红衣军团）承受爆炸/火焰/巨石/船锚/海啸攻击无限生命不掉血，且开局全 15 种武器无限弹药（∞），敌方 AI 正常受击可击杀通关。

    【基础操作（1P / 2P 同屏回合制）】
    • 选人 / 移动跳跃：左键点击己方海盗，按住海盗拖拽设定弹射角度与力度，松手起跳（每回合限移动 1 次）。
    • 选择武器：点击右上角「WEAPONS」打开 5×3 武器抽屉，点选任意武器后在海盗上方按住拖拽蓄力发射。
    • 战场视角滚动：方向键（← → ↑ ↓）或点击左下角小地图拖动视角；手柄左/右摇杆与十字键同步支持滚动视野。
    • 跳过对话 / 取消选择：鼠标点击或按 Space；顶栏快捷键：⌘G 切换原版/无敌版、⌘R 重开、⌘⌥M 静音、⌘/ 开关本指南、⌃⌘F 全屏。

    【全 15 种原版武器一览】
    1. 樱桃炸弹 (Cherry Bomb)：基础弹药，触碰即爆，适合精准点杀。
    2. 炸药棒 (Dynamite)：抛出后滚落并在静止时引爆，擅长沿斜坡滚入敌阵。
    3. 巨石 (Boulder)：超重滚石，强力击退敌人并将其推落大海。
    4. 八枚金币 (Pieces of Eight)：连续 8 次小型抛射，精准补刀或击落残血敌人。
    5. 朗姆酒瓶 (Rum Bottle)：砸碎后在地面燃起持续火焰，持续灼烧范围内海盗。
    6. 弹跳香蕉 (Banana)：高弹性抛射物，飞行中再次点击鼠标左键即可手动引爆。
    7. 降落伞炸弹 (Parachute Bomb)：抛出后开伞缓降，左右移动鼠标充当风扇吹动落点。
    8. 木箱 (Crates)：在场景任意位置放置 3 个木箱，构建掩体或搭桥。
    9. 火药桶 (Gunpowder Barrels)：在场景放置 2 个火药桶，受攻击触发剧烈连锁爆炸。
    10. 海鸥 (Seagull)：点击规划飞行路径，飞过敌军头顶时连续点击鼠标空投炸弹。
    11. 地雷 (Mine)：抛出落地后隐蔽待命，有海盗靠近时自动引爆。
    12. 大炮 (Cannon)：在光圈内拖动摆位，拉动炮尾拉环瞄准松手直射重型炮弹。
    13. 船锚 (Anchor)：点击屏幕任意位置，从高空垂直砸下巨型船锚重创并压塌目标。
    14. 巫毒娃娃 (Voodoo Doll)：先点击锁定一名敌人，再拖拽甩飞娃娃令该敌人同向飞出。
    15. 滔天海啸 (Tidal Wave)：点击发动巨浪横扫全屏底层海面，瞬间卷走低处所有海盗。
    """
}

@MainActor
final class MutinyWindowController: NSWindowController, NSWindowDelegate {
    private let defaults: UserDefaults
    private var resourcesRoot: URL?
    private var gameView: OriginalGameView?
    private var stageView: MutinyStageView?
    private var mode: MutinyMode = .original
    private var muted = false
    private var guideOpen = false

    init(options: MutinyLaunchOptions, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let screen = NSScreen.main?.visibleFrame.size ?? NSSize(width: 1280, height: 860)
        // Native Mutiny stage is 550x400 (11:8). Default window fits cleanly at ~2x (1100x846).
        let targetW = max(770, min(1100, screen.width - 60))
        let targetH = max(606, min(846, screen.height - 60))
        let rect = NSRect(x: 0, y: 0, width: targetW, height: targetH)
        let window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        super.init(window: window)
        window.title = "海盗军团抢宝藏 · Mutiny"
        window.contentMinSize = NSSize(width: 660, height: 526)
        window.collectionBehavior = [.fullScreenPrimary, .managed]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()

        do {
            resourcesRoot = try OriginalResources.directory()
            if options.explicitMode {
                mode = options.mode
            } else if let saved = defaults.string(forKey: "mutinyLastMode"), let parsed = MutinyMode(rawValue: saved) {
                mode = parsed
            } else {
                mode = .original
            }
            muted = options.muted || defaults.bool(forKey: "mutinyMuted")
            loadGame(mode: mode, muted: muted)
        } catch {
            let label = NSTextField(wrappingLabelWithString: error.localizedDescription)
            label.frame = rect.insetBy(dx: 32, dy: 40)
            window.contentView = label
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func shutdownCleanly() {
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
        if !guideOpen {
            window?.makeFirstResponder(gameView)
        }
    }

    func loadGame(mode newMode: MutinyMode, muted newMuted: Bool? = nil) {
        guard let root = resourcesRoot else { return }
        mode = newMode
        if let newMuted { muted = newMuted }
        guideOpen = false
        defaults.set(mode.rawValue, forKey: "mutinyLastMode")
        defaults.set(muted, forKey: "mutinyMuted")

        let bounds = NSRect(origin: .zero, size: window?.contentView?.bounds.size ?? NSSize(width: 1100, height: 846))
        gameView?.stopLoading()
        gameView?.removeFromSuperview()

        let webView = OriginalGameView(frame: bounds, resources: root, mode: mode, startMuted: muted)
        let stage = MutinyStageView(frame: bounds, mode: mode, muted: muted, surface: webView)
        stage.onToggleMode = { [weak self] in self?.handleToggleMode(nil) }
        stage.onRestart = { [weak self] in self?.handleRestart(nil) }
        stage.onToggleMute = { [weak self] in self?.handleToggleMute(nil) }
        stage.onToggleGuide = { [weak self] in self?.handleToggleGuide(nil) }

        gameView = webView
        stageView = stage
        window?.contentView = stage
        window?.title = "海盗军团抢宝藏 · Mutiny（\(mode.displayName)）"
        window?.makeFirstResponder(webView)
    }

    @objc func handleToggleMode(_ sender: Any?) {
        let next: MutinyMode = (mode == .original) ? .god : .original
        loadGame(mode: next)
    }

    @objc func handleRestart(_ sender: Any?) {
        loadGame(mode: mode)
    }

    @objc func handleToggleMute(_ sender: Any?) {
        muted.toggle()
        defaults.set(muted, forKey: "mutinyMuted")
        gameView?.evaluateJavaScript("void window.mutinyHost?.setMuted(\(muted))", completionHandler: nil)
        stageView?.update(mode: mode, muted: muted, guideOpen: guideOpen)
    }

    @objc func handleToggleGuide(_ sender: Any?) {
        guideOpen.toggle()
        stageView?.setGuideVisible(guideOpen)
        stageView?.update(mode: mode, muted: muted, guideOpen: guideOpen)
        gameView?.setNativeInputSuppressed(guideOpen)
        if !guideOpen {
            window?.makeFirstResponder(gameView)
        }
    }
}
