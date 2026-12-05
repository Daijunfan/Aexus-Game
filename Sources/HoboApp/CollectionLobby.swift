import AppKit

@MainActor
enum Palette {
    static func pair(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                           green: CGFloat((hex >> 8) & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
    }
    static let paper = pair(0xF5F3EC, 0x181918)
    static let card = pair(0xFFFDF8, 0x262725)
    static let ink = pair(0x22231F, 0xF3F1E7)
    static let muted = pair(0x555951, 0xBCBEB4)
    static let border = pair(0xD5D6CC, 0x42453E)
    static let accent = pair(0xA33E1D, 0xFF9D72)
}

@MainActor
private func drawLine(_ value: String, in rect: NSRect, font: NSFont, color: NSColor,
                      alignment: NSTextAlignment = .left, spacing: CGFloat = 0) {
    let style = NSMutableParagraphStyle()
    style.alignment = alignment
    style.lineBreakMode = .byTruncatingTail
    (value as NSString).draw(in: rect, withAttributes: [
        .font: font, .foregroundColor: color, .paragraphStyle: style, .kern: spacing
    ])
}

@MainActor
private final class EditionCard: NSButton {
    let edition: HoboEdition
    let cover: NSImage?
    let starts: Int
    let progress: String?
    var isCurrent = false { didSet { needsDisplay = true } }
    init(edition: HoboEdition, root: URL, starts: Int, mark: Int) {
        self.edition = edition
        self.cover = edition.image("cover", at: root)
        self.starts = starts
        self.progress = edition.progressLabel(mark)
        super.init(frame: .zero)
        title = edition.fullName
        isBordered = false
        focusRingType = .none
        setAccessibilityLabel("\(edition.fullName)，\(edition.chinese)，\(edition.year) 年，已打开 \(starts) 次")
        toolTip = edition.fullName + " · " + edition.summary + (edition.number == 7 ? "（Armor Games 2012 / Newgrounds 2013）" : "")
    }
    @available(*, unavailable) required init?(coder: NSCoder) { return nil }
    override func draw(_ dirtyRect: NSRect) {
        let body = bounds.insetBy(dx: 2, dy: 2)
        let shape = NSBezierPath(roundedRect: body, xRadius: 10, yRadius: 10)
        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        Palette.card.setFill()
        body.fill()
        // NSButton draws in flipped coordinates. Anchor the real title art at its upper edge so wide cards retain the complete logo.
        let artHeight = max(72, body.height - 94)
        let art = NSRect(x: body.minX, y: body.minY, width: body.width, height: artHeight)
        NSColor(white: 0.095, alpha: 1).setFill()
        art.fill()
        if let cover, cover.size.width > 0, cover.size.height > 0 {
            let scale = max(art.width / cover.size.width, art.height / cover.size.height)
            let sourceSize = NSSize(width: art.width / scale, height: art.height / scale)
            let source = NSRect(x: (cover.size.width - sourceSize.width) / 2,
                                y: cover.size.height - sourceSize.height,
                                width: sourceSize.width, height: sourceSize.height)
            cover.draw(in: art, from: source, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        let textX = body.minX + 13
        let textW = body.width - 26
        drawLine(edition.fullName.uppercased(), in: NSRect(x: textX, y: art.maxY + 9, width: textW, height: 14),
                 font: .monospacedSystemFont(ofSize: 10, weight: .semibold), color: Palette.muted, spacing: 0.6)
        drawLine(edition.chinese, in: NSRect(x: textX, y: art.maxY + 26, width: textW - 53, height: 28),
                 font: .systemFont(ofSize: 20, weight: .bold), color: Palette.ink)
        drawLine(String(edition.year), in: NSRect(x: textX + textW - 50, y: art.maxY + 32, width: 50, height: 14),
                 font: .monospacedDigitSystemFont(ofSize: 11, weight: .medium), color: Palette.muted, alignment: .right)
        drawLine(edition.summary, in: NSRect(x: textX, y: art.maxY + 54, width: textW, height: 17),
                 font: .systemFont(ofSize: 12), color: Palette.muted)
        let record = progress ?? (starts == 0 ? "未游玩" : "已打开 \(starts) 次")
        drawLine(record, in: NSRect(x: textX, y: art.maxY + 75, width: textW, height: 14),
                 font: .systemFont(ofSize: 10, weight: .medium), color: starts == 0 ? Palette.muted : Palette.accent)
        NSGraphicsContext.restoreGraphicsState()
        (isCurrent || isHighlighted ? Palette.accent : Palette.border).setStroke()
        shape.lineWidth = isCurrent || isHighlighted ? 2.5 : 0.7
        shape.stroke()
    }
    override var isFlipped: Bool { true }
}

@MainActor
final class CollectionLobby: NSView {
    private var cards: [EditionCard] = []
    private let modeSwitch = GallerySwitch()
    private let modeText = NSTextField(labelWithString: "无限生命")
    private var selected: Int
    private var godMode: Bool
    var onChoose: ((HoboEdition) -> Void)?
    var onMode: (() -> Void)?
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(frame: NSRect, root: URL, selected: Int, godMode: Bool, history: [String: Int], marks: [String: Int] = [:]) {
        self.selected = selected
        self.godMode = godMode
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
        for edition in HoboEdition.all {
            let card = EditionCard(edition: edition, root: root, starts: history[edition.id] ?? 0, mark: marks[edition.id] ?? 0)
            card.tag = edition.number - 1
            card.target = self
            card.action = #selector(chooseCard(_:))
            card.isCurrent = card.tag == selected
            cards.append(card)
            addSubview(card)
        }
        modeSwitch.setButtonType(.pushOnPushOff)
        modeSwitch.isBordered = false
        modeSwitch.title = ""
        modeSwitch.focusRingType = .none
        modeSwitch.setAccessibilityRole(.checkBox)
        modeSwitch.target = self
        modeSwitch.action = #selector(changeMode(_:))
        modeSwitch.state = godMode ? .on : .off
        modeSwitch.controlSize = .regular
        modeSwitch.setAccessibilityLabel("无限生命")
        modeSwitch.identifier = NSUserInterfaceItemIdentifier("infinite-lives")
        addSubview(modeSwitch)
        modeText.font = .systemFont(ofSize: 13, weight: .semibold)
        modeText.textColor = Palette.ink
        addSubview(modeText)
        setAccessibilityLabel("无敌流浪汉版本大厅")
    }

    @available(*, unavailable) required init?(coder: NSCoder) { return nil }

    override func layout() {
        super.layout()
        let margin: CGFloat = bounds.width < 960 ? 22 : 32
        let gap: CGFloat = 12
        let top: CGFloat = 108
        let bottom: CGFloat = 45
        let h = floor((bounds.height - top - bottom - gap) / 2)
        for index in cards.indices {
            let row = index / 4, col = row == 0 ? index : index - 4
            let columns: CGFloat = row == 0 ? 4 : 3
            let width = (bounds.width - 2 * margin - (columns - 1) * gap) / columns
            cards[index].frame = NSRect(x: margin + CGFloat(col) * (width + gap),
                                       y: top + CGFloat(row) * (h + gap), width: width, height: h).integral
        }
        modeSwitch.frame = NSRect(x: bounds.width - margin - 41, y: 45, width: 40, height: 25)
        modeText.frame = NSRect(x: bounds.width - margin - 106, y: 47, width: 64, height: 20)
    }

    override func draw(_ dirtyRect: NSRect) {
        Palette.paper.setFill(); bounds.fill()
        let margin: CGFloat = bounds.width < 960 ? 24 : 34
        drawLine("HOBO  /  SEETHINGSWARM", in: NSRect(x: margin, y: 21, width: 400, height: 15),
                 font: .monospacedSystemFont(ofSize: 10, weight: .semibold), color: Palette.accent, spacing: 1.8)
        drawLine("无敌流浪汉", in: NSRect(x: margin - 1, y: 40, width: 185, height: 45),
                 font: .systemFont(ofSize: 32, weight: .heavy), color: Palette.ink)
        drawLine("全系列合集", in: NSRect(x: margin + 177, y: 57, width: 200, height: 23),
                 font: .systemFont(ofSize: 16, weight: .medium), color: Palette.muted)
        Palette.border.setFill()
        NSRect(x: margin, y: 95, width: bounds.width - 2 * margin, height: 1).fill()
        drawLine("← ↑ ↓ →  选择       ↩  开始       G  切换模式", in: NSRect(x: margin, y: bounds.height - 30, width: 450, height: 18),
                 font: .systemFont(ofSize: 11, weight: .medium), color: Palette.muted)
        drawLine("\(selected + 1) / 7", in: NSRect(x: bounds.width - margin - 90, y: bounds.height - 30, width: 90, height: 18),
                 font: .monospacedSystemFont(ofSize: 11, weight: .medium), color: Palette.muted, alignment: .right)
    }

    @objc private func chooseCard(_ sender: NSButton) {
        setSelection(sender.tag)
        confirm()
    }
    @objc private func changeMode(_ sender: Any?) { onMode?() }
    func setMode(_ enabled: Bool) { godMode = enabled; modeSwitch.state = enabled ? .on : .off }
    private func setSelection(_ index: Int) {
        selected = max(0, min(cards.count - 1, index))
        for card in cards { card.isCurrent = card.tag == selected }
        needsDisplay = true
    }
    func move(_ key: UInt16) {
        switch key {
        case 123: setSelection((selected + 6) % 7)
        case 124: setSelection((selected + 1) % 7)
        case 125: if selected < 4 { setSelection(min(6, selected + 4)) }
        case 126: if selected >= 4 { setSelection(selected - 4) }
        default: break
        }
    }
    func confirm() { onChoose?(HoboEdition.all[selected]) }
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123...126: move(event.keyCode)
        case 36, 76, 49: confirm()
        case 5: onMode?()
        default: super.keyDown(with: event)
        }
    }
}
