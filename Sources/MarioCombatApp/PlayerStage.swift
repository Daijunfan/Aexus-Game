import AppKit
import MarioCombatCore

enum PlayerStageAction: Int, CaseIterable {
    case lobby, mode, restart, mute, controls
}

/// Native chrome remains outside the original movie and its input surface.
@MainActor
final class PlayerStage: NSView {
    static let barHeight: CGFloat = 68

    private let edition: GameEdition
    private let surface: NSView
    private let bar = FlippedStageBar()
    private let heading = NSTextField(labelWithString: "")
    private let subtitle = NSTextField(labelWithString: "")
    private var buttons: [NSButton] = []
    private var help: ControlsPanel?
    private var toolbarSelection: Int?
    private var invincible: Bool
    private var muted: Bool
    var onAction: ((PlayerStageAction) -> Void)?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(frame: NSRect, edition: GameEdition, invincible: Bool, muted: Bool, surface: NSView) {
        self.edition = edition
        self.surface = surface
        self.invincible = invincible
        self.muted = muted
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
        wantsLayer = true
        layer?.backgroundColor = NSColor(srgbRed: 0.055, green: 0.049, blue: 0.047, alpha: 1).cgColor
        bar.wantsLayer = true
        bar.layer?.backgroundColor = NSColor(srgbRed: 0.105, green: 0.088, blue: 0.080, alpha: 1).cgColor
        heading.stringValue = edition.titleZh
        heading.font = .systemFont(ofSize: 17, weight: .bold)
        heading.textColor = NSColor(white: 0.96, alpha: 1)
        heading.lineBreakMode = .byTruncatingTail
        subtitle.stringValue = "\(edition.title)  ·  \(edition.year)"
        subtitle.font = .systemFont(ofSize: 11, weight: .medium)
        subtitle.textColor = NSColor(white: 0.66, alpha: 1)
        subtitle.lineBreakMode = .byTruncatingTail
        bar.addSubview(heading)
        bar.addSubview(subtitle)

        let titles = ["返回大厅", "原版模式", "重新开始", "声音", "操作指南"]
        let tips = ["版本大厅（⌘L）", "切换模式并重新开始本作（⌘G）",
                    "重新开始本作（⌘R）", "静音 / 恢复声音（⌘⌥M）",
                    "查看键位、连招和手柄映射（⌘/）"]
        for (index, title) in titles.enumerated() {
            let button = NSButton(title: title, target: self, action: #selector(activate(_:)))
            button.tag = index
            button.bezelStyle = .rounded
            button.controlSize = .regular
            button.font = .systemFont(ofSize: 12, weight: .semibold)
            button.focusRingType = .exterior
            button.toolTip = tips[index]
            button.setAccessibilityLabel(title)
            button.identifier = NSUserInterfaceItemIdentifier("stage-\(index)")
            buttons.append(button)
            bar.addSubview(button)
        }
        addSubview(surface)
        addSubview(bar)
        update(invincible: invincible, muted: muted)
        setAccessibilityLabel("\(edition.titleZh) 游戏界面")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    override func layout() {
        super.layout()
        let width = bounds.width
        let height = bounds.height
        bar.frame = NSRect(x: 0, y: 0, width: width, height: Self.barHeight)
        surface.frame = NSRect(x: 0, y: Self.barHeight, width: width,
                               height: max(0, height - Self.barHeight))
        let buttonWidths: [CGFloat] = [84, 100, 84, 70, 90]
        let gap: CGFloat = 7
        let total = buttonWidths.reduce(0, +) + gap * CGFloat(buttonWidths.count - 1)
        let start = max(230, width - total - 18)
        heading.frame = NSRect(x: 21, y: 14, width: max(120, start - 38), height: 24)
        subtitle.frame = NSRect(x: 21, y: 39, width: max(120, start - 38), height: 17)
        var x = start
        for (index, button) in buttons.enumerated() {
            button.frame = NSRect(x: x, y: 20, width: buttonWidths[index], height: 29)
            x += buttonWidths[index] + gap
        }
        help?.frame = surface.frame
    }

    func update(invincible: Bool, muted: Bool) {
        self.invincible = invincible
        self.muted = muted
        buttons[PlayerStageAction.mode.rawValue].title = invincible ? "无限生命 ✓" : "原版模式"
        buttons[PlayerStageAction.mute.rawValue].title = muted ? "已静音" : "声音"
        for button in buttons {
            let selected = button.tag == toolbarSelection
            button.bezelColor = selected
                ? NSColor(srgbRed: 0.77, green: 0.25, blue: 0.17, alpha: 1)
                : NSColor(srgbRed: 0.22, green: 0.18, blue: 0.16, alpha: 1)
            button.contentTintColor = selected
                ? NSColor.white
                : (button.tag == PlayerStageAction.mode.rawValue && invincible
                   ? NSColor(srgbRed: 1, green: 0.76, blue: 0.35, alpha: 1)
                   : NSColor(white: 0.92, alpha: 1))
            button.setAccessibilityLabel(button.title)
        }
    }

    func setToolbarFocus(_ index: Int?) {
        toolbarSelection = index
        update(invincible: invincible, muted: muted)
        if let index, buttons.indices.contains(index) {
            window?.makeFirstResponder(buttons[index])
        }
    }

    func showControls(_ visible: Bool) {
        help?.removeFromSuperview()
        help = nil
        let helpButton = buttons[PlayerStageAction.controls.rawValue]
        helpButton.title = visible ? "继续游戏" : "操作指南"
        helpButton.setAccessibilityLabel(helpButton.title)
        guard visible else { return }
        let panel = ControlsPanel(frame: surface.frame, edition: edition)
        panel.onClose = { [weak self] in self?.onAction?(.controls) }
        addSubview(panel, positioned: .above, relativeTo: surface)
        help = panel
        window?.makeFirstResponder(self)
        needsLayout = true
    }

    func scrollControls(by delta: CGFloat) {
        help?.scroll(by: delta)
    }

    override func keyDown(with event: NSEvent) {
        if help != nil {
            switch event.keyCode {
            case 53: onAction?(.controls)
            case 125: scrollControls(by: 36)
            case 126: scrollControls(by: -36)
            case 116: scrollControls(by: -max(60, bounds.height - 180))
            case 121: scrollControls(by: max(60, bounds.height - 180))
            case 115: scrollControls(by: -1_000_000)
            case 119: scrollControls(by: 1_000_000)
            default: super.keyDown(with: event)
            }
            return
        }
        super.keyDown(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor(srgbRed: 0.055, green: 0.049, blue: 0.047, alpha: 1).setFill()
        bounds.fill()
    }

    @objc private func activate(_ sender: NSButton) {
        guard let action = PlayerStageAction(rawValue: sender.tag) else { return }
        onAction?(action)
    }
}

@MainActor
private final class ControlsPanel: NSView {
    private let scroll = NSScrollView()
    private let text = NSTextView()
    private let title = NSTextField(labelWithString: "操作指南")
    private let note = NSTextField(labelWithString: "游戏已暂停 · 关闭指南后继续")
    private let close = NSButton(title: "继续游戏  Esc", target: nil, action: nil)
    var onClose: (() -> Void)?
    override var isFlipped: Bool { true }

    init(frame: NSRect, edition: GameEdition) {
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
        wantsLayer = true
        layer?.backgroundColor = NSColor(srgbRed: 0.075, green: 0.064, blue: 0.059, alpha: 1).cgColor
        title.font = .systemFont(ofSize: 26, weight: .bold)
        title.textColor = NSColor(white: 0.97, alpha: 1)
        note.font = .systemFont(ofSize: 12, weight: .medium)
        note.textColor = NSColor(srgbRed: 0.90, green: 0.66, blue: 0.31, alpha: 1)
        close.target = self
        close.action = #selector(closePanel(_:))
        close.bezelStyle = .rounded
        close.keyEquivalent = "\u{1b}"
        close.font = .systemFont(ofSize: 13, weight: .semibold)
        close.setAccessibilityLabel("关闭操作指南并继续游戏")
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        text.isEditable = false
        text.isSelectable = true
        text.drawsBackground = false
        text.isHorizontallyResizable = false
        text.isVerticallyResizable = true
        text.minSize = .zero
        text.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        text.autoresizingMask = [.width]
        text.textContainerInset = NSSize(width: 0, height: 8)
        text.textContainer?.widthTracksTextView = true
        text.textContainer?.lineFragmentPadding = 0
        text.textStorage?.setAttributedString(Self.guide(for: edition))
        scroll.documentView = text
        addSubview(title)
        addSubview(note)
        addSubview(close)
        addSubview(scroll)
        setAccessibilityLabel("\(edition.titleZh) 操作指南，游戏已暂停")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    override func layout() {
        super.layout()
        let bodyWidth = min(820, max(320, bounds.width - 88))
        let left = (bounds.width - bodyWidth) / 2
        title.frame = NSRect(x: left, y: 31, width: max(160, bodyWidth - 170), height: 38)
        note.frame = NSRect(x: left, y: 76, width: max(160, bodyWidth - 170), height: 20)
        close.frame = NSRect(x: left + bodyWidth - 142, y: 43, width: 142, height: 32)
        scroll.frame = NSRect(x: left, y: 114, width: bodyWidth, height: max(80, bounds.height - 144))
        let contentWidth = max(100, scroll.contentSize.width)
        text.frame.size.width = contentWidth
        text.textContainer?.containerSize = NSSize(width: contentWidth, height: CGFloat.greatestFiniteMagnitude)
        if let manager = text.layoutManager, let container = text.textContainer {
            manager.ensureLayout(for: container)
            text.frame.size.height = max(scroll.contentSize.height, manager.usedRect(for: container).height + 22)
        }
    }

    func scroll(by delta: CGFloat) {
        let upper = max(0, text.frame.height - scroll.contentSize.height)
        let y = min(upper, max(0, scroll.contentView.bounds.minY + delta))
        scroll.contentView.scroll(to: NSPoint(x: 0, y: y))
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    @objc private func closePanel(_ sender: Any?) { onClose?() }

    private static func guide(for edition: GameEdition) -> NSAttributedString {
        let result = NSMutableAttributedString(string: "")
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 5
        paragraph.paragraphSpacing = 8
        let body: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14),
            .foregroundColor: NSColor(white: 0.86, alpha: 1),
            .paragraphStyle: paragraph
        ]
        func append(_ value: String) { result.append(NSAttributedString(string: value, attributes: body)) }
        func heading(_ value: String) {
            result.append(NSAttributedString(string: "\n\(value)\n", attributes: [
                .font: NSFont.systemFont(ofSize: 18, weight: .bold),
                .foregroundColor: NSColor(white: 0.98, alpha: 1),
                .paragraphStyle: paragraph
            ]))
        }
        append("\(edition.titleZh)  /  \(edition.title)\n\(edition.description)\n")
        heading("键盘")
        for control in edition.controls { append("\(control.action)　\(control.key)\n") }
        if !edition.combos.isEmpty {
            heading("连招与提示")
            for combo in edition.combos { append("• \(combo)\n") }
        }
        let padLabels = ["十字键 / 左摇杆 ←", "十字键 / 左摇杆 →",
                         "十字键 / 左摇杆 ↑", "十字键 / 左摇杆 ↓",
                         "X", "Y", "Menu", "A", "LB", "RB", "RT", "LT"]
        func mappings(_ codes: [String]) {
            for (index, code) in codes.prefix(padLabels.count).enumerated() where !code.isEmpty {
                append("\(padLabels[index])　→　\(readableKey(code))\n")
            }
        }
        heading("手柄 · 玩家 1")
        mappings(edition.gamepad)
        if edition.gamepad.contains("MouseLeft") || edition.gamepadP2.contains("MouseLeft") {
            append("右摇杆　移动瞄准点；使用上方映射的射击键开火。\n")
        }
        if !edition.gamepadP2.isEmpty {
            heading("手柄 · 玩家 2")
            mappings(edition.gamepadP2)
        }
        heading("合集操作")
        append("Options 或同时按下双摇杆：打开顶部操作栏。\n方向键选择，A 确认，B 返回。\n")
        append("⌘L 返回大厅　⌘G 切换模式　⌘R 重新开始\n⌘⌥M 静音　⌘/ 显示或关闭本指南\n")
        return result
    }

    private static func readableKey(_ code: String) -> String {
        switch code {
        case "ArrowLeft": return "←"
        case "ArrowRight": return "→"
        case "ArrowUp": return "↑"
        case "ArrowDown": return "↓"
        case "Space": return "空格"
        case "MouseLeft": return "鼠标左键"
        case "MouseRight": return "鼠标右键"
        case "Enter": return "回车"
        case "Escape": return "Esc"
        case "ShiftLeft", "ShiftRight": return "Shift"
        default:
            if code.hasPrefix("Key") { return String(code.dropFirst(3)) }
            if code.hasPrefix("Digit") { return String(code.dropFirst(5)) }
            return code
        }
    }
}

@MainActor
private final class FlippedStageBar: NSView {
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        NSColor(srgbRed: 0.105, green: 0.088, blue: 0.080, alpha: 1).setFill()
        bounds.fill()
        NSColor(srgbRed: 0.26, green: 0.21, blue: 0.18, alpha: 1).setFill()
        NSRect(x: 0, y: max(0, bounds.height - 1), width: bounds.width, height: 1).fill()
    }
}
