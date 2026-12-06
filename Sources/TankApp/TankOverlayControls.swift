import AppKit
import TankCore

@MainActor
enum TankPalette {
    static func pair(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return color(hex: hex)
        }
    }

    nonisolated static func color(hex: UInt32, alpha: CGFloat = 1) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }

    static func accent(for category: TankCategory) -> NSColor {
        switch category {
        case .fc: return pair(0xC94420, 0xFF7B54)
        case .campaign: return pair(0x267A4B, 0x52D18A)
        case .maze: return pair(0x246BCE, 0x62A8FF)
        case .ballistics: return pair(0xC97D12, 0xFFB84D)
        }
    }

    static let paper = pair(0xF4F3EE, 0x14171A)
    static let surface = pair(0xECEAE2, 0x1B2025)
    static let card = pair(0xFFFFFF, 0x20262C)
    static let ink = pair(0x1C2024, 0xF2F4F7)
    static let muted = pair(0x5A626A, 0xA2ACB6)
    static let border = pair(0xD5D8DC, 0x343D46)
    static let accent = pair(0xC94A1E, 0xFF9B54)
    static let godBadge = pair(0xB85D00, 0xFFB547)
}

@MainActor
final class TankModeSwitch: NSButton {
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let enabled = state == .on
        let track = NSRect(x: 1, y: (bounds.height - 22) / 2, width: 40, height: 22)
        let shape = NSBezierPath(roundedRect: track, xRadius: 11, yRadius: 11)
        (enabled ? TankPalette.accent : TankPalette.border).setFill()
        shape.fill()
        let knob = NSRect(
            x: enabled ? track.maxX - 19 : track.minX + 3,
            y: track.minY + 3,
            width: 16,
            height: 16
        )
        NSColor.white.setFill()
        NSBezierPath(ovalIn: knob).fill()
    }
}

@MainActor
final class CategoryPillButton: NSButton {
    var isSelectedPill = false { didSet { needsDisplay = true } }
    var pillAccent: NSColor = TankPalette.accent { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let rect = bounds.insetBy(dx: 0.5, dy: 1)
        let path = NSBezierPath(roundedRect: rect, xRadius: rect.height / 2, yRadius: rect.height / 2)
        if isSelectedPill {
            pillAccent.setFill()
            path.fill()
        } else {
            TankPalette.card.setFill()
            path.fill()
            TankPalette.border.setStroke()
            path.lineWidth = 1
            path.stroke()
        }
        let color: NSColor = isSelectedPill ? .white : TankPalette.ink
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingTail
        let text = NSAttributedString(
            string: title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: isSelectedPill ? .semibold : .medium),
                .foregroundColor: color,
                .paragraphStyle: style
            ]
        )
        let h = ceil(text.size().height)
        text.draw(in: NSRect(x: 8, y: floor((bounds.height - h) / 2), width: max(10, bounds.width - 16), height: h + 2))
    }
}

@MainActor
final class StageButton: NSButton {
    var selectedForPad = false { didSet { needsDisplay = true } }
    var accent = false { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 7, yRadius: 7)
        (accent ? TankPalette.accent : TankPalette.card).setFill()
        shape.fill()
        (selectedForPad || isHighlighted ? TankPalette.accent : TankPalette.border).setStroke()
        shape.lineWidth = selectedForPad || isHighlighted ? 2.2 : 1
        shape.stroke()
        let color: NSColor = accent ? .white : TankPalette.ink
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let text = NSAttributedString(
            string: title,
            attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: color,
                .paragraphStyle: style
            ]
        )
        let h = ceil(text.size().height)
        text.draw(in: NSRect(x: 4, y: floor((bounds.height - h) / 2), width: max(10, bounds.width - 8), height: h + 2))
    }
}

@MainActor
final class StageBar: NSView {
    override func draw(_ dirtyRect: NSRect) {
        TankPalette.paper.setFill()
        bounds.fill()
        TankPalette.border.setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
    }
}

@MainActor
final class PlayerStage: NSView {
    static let barHeight: CGFloat = 46

    let controls: [StageButton]
    private let heading: NSTextField
    private let badge: NSTextField
    private let bar = StageBar()
    private let surface: NSView
    var activate: ((Int) -> Void)?
    private var help: NSScrollView?
    private var helpBody: NSTextView?

    init(frame: NSRect, game: TankGame, god: Bool, muted: Bool, surface: NSView) {
        heading = NSTextField(labelWithString: "\(game.title)  ·  \(game.englishTitle)")
        badge = NSTextField(labelWithString: "\(game.runtime.badgeText) · \(game.playersBadge)")
        self.surface = surface
        controls = ["合集大厅", "原版模式", "重新开始", "声音", "键位 / 金手指"].map { title in
            let button = StageButton()
            button.title = title
            button.isBordered = false
            button.focusRingType = .none
            return button
        }
        super.init(frame: frame)
        autoresizingMask = [.width, .height]

        heading.font = .systemFont(ofSize: 15, weight: .semibold)
        heading.textColor = TankPalette.ink
        heading.lineBreakMode = .byTruncatingTail
        bar.addSubview(heading)

        badge.font = .monospacedSystemFont(ofSize: 10.5, weight: .medium)
        badge.textColor = TankPalette.muted
        badge.lineBreakMode = .byTruncatingTail
        bar.addSubview(badge)

        for (index, button) in controls.enumerated() {
            button.target = self
            button.action = #selector(clicked(_:))
            button.tag = index
            bar.addSubview(button)
        }
        controls[0].toolTip = "返回经典坦克合集大厅（⌘L）"
        controls[1].toolTip = "切换原版 / 无敌模式并重载本作（⌘G）"
        controls[2].toolTip = "重新开始本作（⌘R）"
        controls[3].toolTip = "静音 / 恢复声音（⌘⌥M）"
        controls[4].toolTip = "查看单双人键位、无敌版说明与秘籍（⌘/）"

        addSubview(surface)
        addSubview(bar)
        updateMode(god, muted: muted)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func updateMode(_ god: Bool, muted: Bool) {
        controls[1].title = god ? "无敌模式 ✓" : "原版模式"
        controls[1].accent = god
        controls[3].title = muted ? "已静音" : "声音"
        controls.forEach { $0.needsDisplay = true }
        needsLayout = true
    }

    @objc private func clicked(_ sender: NSButton) {
        activate?(sender.tag)
    }

    override func layout() {
        super.layout()
        let stageHeight = max(0, bounds.height - Self.barHeight)
        surface.frame = NSRect(x: 0, y: 0, width: bounds.width, height: stageHeight)
        bar.frame = NSRect(x: 0, y: surface.frame.maxY, width: bounds.width, height: Self.barHeight)

        let widths: [CGFloat] = [76, 94, 74, 64, 106]
        let gap: CGFloat = 7
        let totalButtons = widths.reduce(0, +) + gap * CGFloat(widths.count - 1)
        let left = max(200, bar.bounds.width - 16 - totalButtons)
        var x = left
        for (index, button) in controls.enumerated() {
            button.frame = NSRect(x: x, y: 7.5, width: widths[index], height: 31)
            x += widths[index] + gap
        }

        let titleMaxWidth = max(60, left - 28)
        heading.frame = NSRect(x: 16, y: 18, width: titleMaxWidth, height: 21)
        badge.frame = NSRect(x: 16, y: 4, width: titleMaxWidth, height: 14)

        help?.frame = surface.frame
        if let help, let text = helpBody {
            let width = help.contentSize.width
            text.frame.size.width = width
            text.textContainer?.containerSize.width = max(120, width - 56)
        }
    }

    func setFocus(_ index: Int?) {
        for button in controls {
            button.selectedForPad = (button.tag == index)
        }
    }

    func showHelp(_ visible: Bool, game: TankGame, god: Bool) {
        help?.removeFromSuperview()
        help = nil
        helpBody = nil
        guard visible else {
            controls[4].title = "键位 / 金手指"
            return
        }

        let scroll = NSScrollView(frame: surface.frame)
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = true
        scroll.backgroundColor = TankPalette.paper

        let text = NSTextView(frame: NSRect(
            x: 0,
            y: 0,
            width: max(320, bounds.width),
            height: max(260, surface.frame.height)
        ))
        text.isEditable = false
        text.isSelectable = true
        text.isVerticallyResizable = true
        text.drawsBackground = false
        text.autoresizingMask = [.width]
        text.textContainerInset = NSSize(width: 28, height: 24)
        text.textContainer?.widthTracksTextView = true

        let doc = NSMutableAttributedString()
        doc.append(NSAttributedString(
            string: "\(game.title)  ·  \(game.englishTitle)\n",
            attributes: [
                .font: NSFont.systemFont(ofSize: 22, weight: .bold),
                .foregroundColor: TankPalette.ink
            ]
        ))
        let metaLine = "\(game.category.displayName)  ·  \(game.year)  ·  \(game.developer)  ·  \(game.playersBadge)  ·  当前：\(god ? "无敌模式" : "原版模式")\n\n"
        doc.append(NSAttributedString(
            string: metaLine,
            attributes: [
                .font: NSFont.systemFont(ofSize: 12.5, weight: .medium),
                .foregroundColor: TankPalette.muted
            ]
        ))

        let bodyStyle = NSMutableParagraphStyle()
        bodyStyle.lineSpacing = 5
        if !game.summary.isEmpty {
            doc.append(NSAttributedString(
                string: game.summary + "\n\n",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 14.5, weight: .regular),
                    .foregroundColor: TankPalette.ink,
                    .paragraphStyle: bodyStyle
                ]
            ))
        }
        doc.append(NSAttributedString(
            string: game.formattedControls,
            attributes: [
                .font: NSFont.systemFont(ofSize: 14, weight: .regular),
                .foregroundColor: TankPalette.ink,
                .paragraphStyle: bodyStyle
            ]
        ))

        text.textStorage?.setAttributedString(doc)
        scroll.documentView = text
        addSubview(scroll, positioned: .above, relativeTo: surface)
        help = scroll
        helpBody = text
        controls[4].title = "收起"
        needsLayout = true
    }

    var visibleGuide: String? {
        help?.superview == nil ? nil : helpBody?.string
    }

    func scrollHelp(by delta: CGFloat) {
        guard let scroll = help, let document = scroll.documentView else { return }
        let maxY = max(0, document.frame.height - scroll.contentSize.height)
        let nextY = min(max(0, scroll.contentView.bounds.minY + delta), maxY)
        scroll.contentView.scroll(to: NSPoint(x: 0, y: nextY))
        scroll.reflectScrolledClipView(scroll.contentView)
    }
}
