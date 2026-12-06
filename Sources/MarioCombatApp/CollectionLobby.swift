import AppKit
import MarioCombatCore

@MainActor
private enum LobbyInk {
    static let background = color(0x141211)
    static let panel = color(0x211D1B)
    static let raised = color(0x2A2421)
    static let border = color(0x42352F)
    static let white = color(0xFFF4E8)
    static let muted = color(0xBEADA1)
    static let quiet = color(0x8D7D73)
    static let coral = color(0xFF6B4B)
    static let gold = color(0xEBC079)

    static func color(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }

    static func accent(_ value: String) -> NSColor {
        let raw = value.hasPrefix("#") ? String(value.dropFirst()) : value
        guard raw.count == 6, let hex = UInt32(raw, radix: 16) else { return coral }
        return color(hex)
    }
}

@MainActor
private func lobbyText(_ value: String, rect: NSRect, font: NSFont, color: NSColor,
                       alignment: NSTextAlignment = .left, spacing: CGFloat = 0,
                       wraps: Bool = false) {
    let style = NSMutableParagraphStyle()
    style.alignment = alignment
    style.lineBreakMode = wraps ? .byWordWrapping : .byTruncatingTail
    (value as NSString).draw(in: rect, withAttributes: [
        .font: font, .foregroundColor: color, .paragraphStyle: style, .kern: spacing
    ])
}

@MainActor
private func lobbyMove(_ edition: GameEdition) -> String {
    // Prefer a self-contained first instruction; several catalog entries combine
    // independent techniques with a semicolon. Keep the original key names.
    if let combo = edition.combos.first(where: { !$0.isEmpty }) {
        let clause = combo.components(separatedBy: "；").first ?? combo
        if clause.count <= 24 { return clause }
    }
    if let control = edition.controls.first(where: { !$0.key.isEmpty && !$0.action.isEmpty }) {
        return "\(control.key)　\(control.action)"
    }
    return edition.combos.first ?? ""
}

@MainActor
private func lobbyArtwork(_ image: NSImage?, in rect: NSRect, edition: GameEdition, accent: NSColor) {
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect: rect).addClip()
    LobbyInk.background.setFill()
    rect.fill()
    if let image, image.size.width > 0, image.size.height > 0 {
        let factor = max(rect.width / image.size.width, rect.height / image.size.height)
        // Fractions measured down from the top of each bundled battle frame.
        // The cast is airborne in Smash, but runs near the floor in Rampage
        // and Gangster Bros. Keep the full width to retain the opposing actors.
        let focusFromTop: CGFloat
        switch edition.id {
        case "mario-combat": focusFromTop = 0.57
        case "mario-combat-deluxe": focusFromTop = 0.61
        case "super-smash-flash": focusFromTop = 0.45
        case "mario-remix-boss": focusFromTop = 0.65
        case "super-mario-rampage": focusFromTop = 0.72
        case "gangster-bros": focusFromTop = 0.80
        default: focusFromTop = 0.68
        }
        let cropWidth = min(image.size.width, rect.width / factor)
        let cropHeight = min(image.size.height, rect.height / factor)
        let focalY = image.size.height * (1 - focusFromTop)  // NSImage uses bottom-up source coordinates.
        let sourceY = min(image.size.height - cropHeight, max(0, focalY - cropHeight / 2))
        let source = NSRect(x: (image.size.width - cropWidth) / 2, y: sourceY,
                            width: cropWidth, height: cropHeight)
        image.draw(in: rect, from: source, operation: .sourceOver, fraction: 1,
                   respectFlipped: true, hints: nil)
    } else {
        // A typographic fallback is deliberately distinct from the original game artwork.
        accent.withAlphaComponent(0.10).setFill()
        rect.fill()
        accent.withAlphaComponent(0.35).setFill()
        NSRect(x: rect.minX + 15, y: rect.minY + 16, width: 3, height: max(12, rect.height - 32)).fill()
        lobbyText("CLASSIC COLLECTION", rect: NSRect(x: rect.minX + 29, y: rect.minY + 20,
                                                    width: rect.width - 45, height: 14),
                  font: .monospacedSystemFont(ofSize: 9, weight: .semibold),
                  color: accent, spacing: 1.1)
        lobbyText(edition.title, rect: NSRect(x: rect.minX + 28, y: rect.minY + 43,
                                     width: rect.width - 44, height: max(24, rect.height - 49)),
                  font: .systemFont(ofSize: 20, weight: .heavy), color: LobbyInk.white, wraps: true)
    }
    NSGraphicsContext.restoreGraphicsState()
}

/// A real NSButton retains tab focus, Space activation and accessibility semantics.
@MainActor
private class LobbyButton: NSButton {
    var navigationHandler: ((NSEvent) -> Bool)?
    private var hoverArea: NSTrackingArea?
    private(set) var hovering = false

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: bounds,
                                 options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect],
                                 owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovering = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        hovering = false
        needsDisplay = true
    }

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        needsDisplay = true
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        needsDisplay = true
        return accepted
    }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.intersection([.command, .option, .control]).isEmpty,
           event.keyCode == 36 || event.keyCode == 76 {
            performClick(nil)
            return
        }
        if navigationHandler?(event) == true { return }
        super.keyDown(with: event)
    }

    var hasKeyboardFocus: Bool { window?.firstResponder === self }
}

@MainActor
private final class LobbyModeButton: LobbyButton {
    init(label: String) {
        super.init(frame: .zero)
        title = label
        setButtonType(.pushOnPushOff)
        isBordered = false
        focusRingType = .none
        allowsMixedState = true
        setAccessibilityRole(.checkBox)
        setAccessibilityLabel(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    override func draw(_ dirtyRect: NSRect) {
        let active = state != .off
        let foreground = active ? LobbyInk.gold : LobbyInk.muted
        if hovering || isHighlighted || hasKeyboardFocus {
            LobbyInk.raised.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 7, yRadius: 7).fill()
        }
        lobbyText(title, rect: NSRect(x: 7, y: (bounds.height - 17) / 2,
                                     width: max(20, bounds.width - 52), height: 18),
                  font: .systemFont(ofSize: 12, weight: .semibold), color: foreground)
        let track = NSRect(x: bounds.width - 40, y: (bounds.height - 19) / 2, width: 33, height: 19)
        (active ? LobbyInk.gold.withAlphaComponent(0.33) : LobbyInk.border).setFill()
        NSBezierPath(roundedRect: track, xRadius: 9.5, yRadius: 9.5).fill()
        let offset: CGFloat = state == .on ? 17 : (state == .mixed ? 10 : 3)
        let knob = NSRect(x: track.minX + offset, y: track.minY + 3, width: 13, height: 13)
        (active ? LobbyInk.gold : LobbyInk.muted).setFill()
        NSBezierPath(ovalIn: knob).fill()
        if state == .mixed {
            LobbyInk.panel.setFill()
            NSRect(x: knob.midX - 3, y: knob.midY - 0.75, width: 6, height: 1.5).fill()
        }
        if hasKeyboardFocus {
            LobbyInk.gold.setStroke()
            let focus = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 7, yRadius: 7)
            focus.lineWidth = 1.5
            focus.stroke()
        }
    }
}

@MainActor
private final class LobbyLaunchButton: LobbyButton {
    let edition: GameEdition
    private let artwork: NSImage?
    private let launches: Int
    var selected = false { didSet { needsDisplay = true } }

    init(edition: GameEdition, artwork: NSImage?, launches: Int) {
        self.edition = edition
        self.artwork = artwork
        self.launches = launches
        super.init(frame: .zero)
        title = edition.title
        isBordered = false
        focusRingType = .none
        setButtonType(.momentaryPushIn)
        setAccessibilityLabel("\(edition.titleZh)，\(edition.title)，\(edition.year) 年，\(edition.players) 人")
        setAccessibilityHelp("开始游戏。\(edition.description)")
        toolTip = "\(edition.title) · \(edition.creator) · \(edition.year)\n\(edition.description)"
            + (launches > 0 ? "\n本机已打开 \(launches) 次" : "")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    override func draw(_ dirtyRect: NSRect) {
        let body = bounds.insetBy(dx: 1.5, dy: 1.5)
        let shape = NSBezierPath(roundedRect: body, xRadius: 12, yRadius: 12)
        let accent = LobbyInk.accent(edition.accent)
        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        (hovering || isHighlighted ? LobbyInk.raised : LobbyInk.panel).setFill()
        body.fill()
        let artHeight = max(67, body.height - 114)
        let art = NSRect(x: body.minX, y: body.minY, width: body.width, height: artHeight)
        lobbyArtwork(artwork, in: art, edition: edition, accent: accent)

        let yearRect = NSRect(x: art.maxX - 58, y: art.minY + 10, width: 47, height: 23)
        LobbyInk.background.withAlphaComponent(0.88).setFill()
        NSBezierPath(roundedRect: yearRect, xRadius: 5, yRadius: 5).fill()
        lobbyText(String(edition.year), rect: yearRect.insetBy(dx: 3, dy: 4),
                  font: .monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
                  color: LobbyInk.white, alignment: .center)

        let textX = body.minX + 14
        let textWidth = body.width - 28
        lobbyText(edition.titleZh, rect: NSRect(x: textX, y: art.maxY + 6,
                                               width: textWidth - 43, height: 25),
                  font: .systemFont(ofSize: 18, weight: .bold), color: LobbyInk.white)
        lobbyText(edition.players > 1 ? "\(edition.players) 人" : "单人",
                  rect: NSRect(x: body.maxX - 51, y: art.maxY + 11, width: 37, height: 17),
                  font: .systemFont(ofSize: 10, weight: .medium),
                  color: LobbyInk.muted, alignment: .right)

        let tag = edition.tags.first ?? ""
        let tagFont = NSFont.systemFont(ofSize: 10, weight: .semibold)
        let chipWidth: CGFloat = tag.isEmpty ? 0
            : min(90, ceil((tag as NSString).size(withAttributes: [.font: tagFont]).width) + 14)
        if !tag.isEmpty {
            let chip = NSRect(x: body.maxX - 14 - chipWidth, y: art.maxY + 30,
                              width: chipWidth, height: 18)
            LobbyInk.gold.withAlphaComponent(0.14).setFill()
            NSBezierPath(roundedRect: chip, xRadius: 4, yRadius: 4).fill()
            lobbyText(tag, rect: chip.insetBy(dx: 4, dy: 2), font: tagFont,
                      color: LobbyInk.gold, alignment: .center)
        }
        lobbyText(edition.title, rect: NSRect(x: textX, y: art.maxY + 31,
                                             width: textWidth - chipWidth - 8, height: 17),
                  font: .systemFont(ofSize: 12, weight: .medium), color: LobbyInk.muted)
        lobbyText(lobbyMove(edition), rect: NSRect(x: textX, y: art.maxY + 55,
                                                  width: textWidth, height: 18),
                  font: .systemFont(ofSize: 12, weight: .medium), color: LobbyInk.white)
        LobbyInk.border.withAlphaComponent(0.7).setFill()
        NSRect(x: textX, y: body.maxY - 38, width: textWidth, height: 0.7).fill()
        lobbyText("开始游戏  ›", rect: NSRect(x: body.maxX - 118, y: body.maxY - 27,
                                            width: 103, height: 18),
                  font: .systemFont(ofSize: 11, weight: .semibold),
                  color: selected || hovering ? LobbyInk.gold : LobbyInk.muted, alignment: .right)
        NSGraphicsContext.restoreGraphicsState()

        (selected || hasKeyboardFocus ? LobbyInk.coral : (hovering ? LobbyInk.quiet : LobbyInk.border)).setStroke()
        shape.lineWidth = selected || hasKeyboardFocus ? 2 : 0.8
        shape.stroke()
        if selected {
            LobbyInk.coral.setFill()
            NSBezierPath(roundedRect: NSRect(x: body.minX + 12, y: body.minY + 10, width: 6, height: 6),
                         xRadius: 3, yRadius: 3).fill()
        }
    }
}

@MainActor
private final class LobbyEditionCard: NSView {
    let launchButton: LobbyLaunchButton
    let modeButton = LobbyModeButton(label: "无限生命")

    override var isFlipped: Bool { true }

    init(edition: GameEdition, artwork: NSImage?, launches: Int) {
        launchButton = LobbyLaunchButton(edition: edition, artwork: artwork, launches: launches)
        super.init(frame: .zero)
        addSubview(launchButton)
        addSubview(modeButton)
        modeButton.setAccessibilityLabel("\(edition.titleZh)：无限生命")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    override func layout() {
        super.layout()
        launchButton.frame = bounds
        modeButton.frame = NSRect(x: 10, y: bounds.height - 34, width: 142, height: 28)
    }
}

@MainActor
private final class LobbyFeatureButton: LobbyButton {
    let edition: GameEdition
    private let artwork: NSImage?

    init(edition: GameEdition, artwork: NSImage?) {
        self.edition = edition
        self.artwork = artwork
        super.init(frame: .zero)
        title = edition.title
        isBordered = false
        focusRingType = .none
        setButtonType(.momentaryPushIn)
        setAccessibilityLabel("精选：\(edition.titleZh)，\(edition.title)")
        setAccessibilityHelp("按当前保存的模式开始这款游戏")
        toolTip = "\(edition.titleZh) · \(edition.year) · \(edition.creator)"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    override func draw(_ dirtyRect: NSRect) {
        let area = bounds.insetBy(dx: 1, dy: 1)
        let shape = NSBezierPath(roundedRect: area, xRadius: 9, yRadius: 9)
        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        let captionHeight: CGFloat = 29
        let art = NSRect(x: area.minX, y: area.minY, width: area.width,
                         height: max(1, area.height - captionHeight))
        lobbyArtwork(artwork, in: art, edition: edition, accent: LobbyInk.coral)
        let caption = NSRect(x: area.minX, y: art.maxY, width: area.width, height: captionHeight)
        LobbyInk.background.setFill()
        caption.fill()
        lobbyText(edition.title, rect: NSRect(x: caption.minX + 11, y: caption.minY + 6,
                                             width: caption.width - 37, height: 18),
                  font: .systemFont(ofSize: 12, weight: .semibold), color: LobbyInk.white)
        lobbyText("›", rect: NSRect(x: caption.maxX - 23, y: caption.minY + 2, width: 16, height: 25),
                  font: .systemFont(ofSize: 20, weight: .medium), color: LobbyInk.gold)
        NSGraphicsContext.restoreGraphicsState()
        (hovering || isHighlighted || hasKeyboardFocus ? LobbyInk.gold : LobbyInk.border).setStroke()
        shape.lineWidth = hasKeyboardFocus ? 2 : 0.8
        shape.stroke()
    }
}

/// The native collection surface. State synchronization methods never emit mode callbacks.
@MainActor
final class CollectionLobby: NSView {
    private let editions: [GameEdition]
    private var modes: [String: Bool]
    private var cards: [LobbyEditionCard] = []
    private var featured: [LobbyFeatureButton] = []
    private let globalMode = LobbyModeButton(label: "全部无限生命")
    private var heroRect = NSRect.zero
    private var gridTop: CGFloat = 0
    private var margin: CGFloat = 30

    private(set) var selectedID: String

    var onLaunch: ((GameEdition, Bool) -> Void)?
    var onModeChanged: ((String, Bool) -> Void)?
    var onGlobalModeChanged: ((Bool) -> Void)?
    var onSelectionChanged: ((String) -> Void)?

    var selectedEdition: GameEdition? { editions.first { $0.id == selectedID } }
    var selectedInvincible: Bool { modes[selectedID] ?? false }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(frame: NSRect, resources: URL, editions: [GameEdition], selectedID: String?,
         invincibleByID: [String: Bool], launchCounts: [String: Int]) {
        self.editions = editions
        self.modes = Dictionary(uniqueKeysWithValues: editions.map { ($0.id, invincibleByID[$0.id] ?? false) })
        self.selectedID = editions.first { $0.id == selectedID }?.id ?? editions.first?.id ?? ""
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
        setAccessibilityLabel("马里奥战斗经典合集")
        setAccessibilityHelp("方向键选择游戏，回车开始，G 切换所选游戏的无限生命，Shift G 切换全部游戏。")

        for (index, edition) in editions.enumerated() {
            let art = NSImage(contentsOf: resources.appendingPathComponent(edition.cover))
            let card = LobbyEditionCard(edition: edition, artwork: art, launches: launchCounts[edition.id] ?? 0)
            card.launchButton.tag = index
            card.launchButton.target = self
            card.launchButton.action = #selector(launchCard(_:))
            card.launchButton.selected = edition.id == self.selectedID
            card.launchButton.navigationHandler = { [weak self] event in
                self?.handleNavigation(event) ?? false
            }
            card.modeButton.tag = index
            card.modeButton.target = self
            card.modeButton.action = #selector(changeCardMode(_:))
            card.modeButton.state = modes[edition.id] == true ? .on : .off
            card.modeButton.navigationHandler = { [weak self] event in
                self?.handleNavigation(event) ?? false
            }
            cards.append(card)
            addSubview(card)
        }

        for id in ["mario-combat", "mario-combat-deluxe"] {
            guard let edition = editions.first(where: { $0.id == id }) else { continue }
            let button = LobbyFeatureButton(edition: edition,
                                            artwork: NSImage(contentsOf: resources.appendingPathComponent(edition.cover)))
            button.target = self
            button.action = #selector(launchFeature(_:))
            button.navigationHandler = { [weak self] event in
                self?.handleNavigation(event) ?? false
            }
            featured.append(button)
            addSubview(button)
        }
        globalMode.target = self
        globalMode.action = #selector(changeGlobalMode(_:))
        globalMode.navigationHandler = { [weak self] event in
            self?.handleNavigation(event) ?? false
        }
        globalMode.identifier = NSUserInterfaceItemIdentifier("collection-all-invincible")
        globalMode.toolTip = "为全部游戏启用或关闭无限生命；每款游戏也可单独设置。"
        addSubview(globalMode)
        refreshGlobalMode()

        var focusOrder: [NSView] = [globalMode]
        focusOrder.append(contentsOf: featured)
        for card in cards {
            focusOrder.append(card.launchButton)
            focusOrder.append(card.modeButton)
        }
        for index in focusOrder.indices {
            focusOrder[index].nextKeyView = focusOrder[(index + 1) % focusOrder.count]
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    override func layout() {
        super.layout()
        margin = bounds.width < 1100 ? 24 : 30
        let gap: CGFloat = 16
        let heroHeight: CGFloat = bounds.height < 800 ? 145 : 168
        heroRect = NSRect(x: margin, y: 96, width: max(0, bounds.width - 2 * margin), height: heroHeight)
        globalMode.frame = NSRect(x: bounds.width - margin - 178, y: 45, width: 178, height: 38)

        let featureCount = featured.count
        if featureCount > 0 {
            let notesWidth = max(245, min(320, heroRect.width * 0.27))
            let width = max(1, (heroRect.width - notesWidth - CGFloat(featureCount + 1) * 12) / CGFloat(featureCount))
            let total = width * CGFloat(featureCount) + CGFloat(featureCount - 1) * 12
            let startX = heroRect.maxX - 13 - total
            for (index, button) in featured.enumerated() {
                button.frame = NSRect(x: startX + CGFloat(index) * (width + 12),
                                      y: heroRect.minY + 12, width: width, height: heroRect.height - 24).integral
            }
        }

        gridTop = heroRect.maxY + 47
        let columns = 3
        let rows = max(2, (cards.count + columns - 1) / columns)
        let cardWidth = max(0, (bounds.width - 2 * margin - gap * CGFloat(columns - 1)) / CGFloat(columns))
        let cardHeight = max(160, (bounds.height - gridTop - 43 - gap * CGFloat(rows - 1)) / CGFloat(rows))
        for (index, card) in cards.enumerated() {
            card.frame = NSRect(x: margin + CGFloat(index % columns) * (cardWidth + gap),
                                y: gridTop + CGFloat(index / columns) * (cardHeight + gap),
                                width: cardWidth, height: cardHeight).integral
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        LobbyInk.background.setFill()
        bounds.fill()
        lobbyText("MARIO  /  COMBAT COLLECTION",
                  rect: NSRect(x: margin + 1, y: 22, width: 420, height: 15),
                  font: .monospacedSystemFont(ofSize: 10, weight: .semibold),
                  color: LobbyInk.coral, spacing: 1.9)
        lobbyText("马里奥战斗", rect: NSRect(x: margin - 1, y: 42, width: 223, height: 46),
                  font: .systemFont(ofSize: 34, weight: .heavy), color: LobbyInk.white)
        lobbyText("经典动作游戏合集", rect: NSRect(x: margin + 219, y: 60, width: 230, height: 24),
                  font: .systemFont(ofSize: 14, weight: .medium), color: LobbyInk.muted)

        LobbyInk.panel.setFill()
        let hero = NSBezierPath(roundedRect: heroRect, xRadius: 14, yRadius: 14)
        hero.fill()
        LobbyInk.border.setStroke()
        hero.lineWidth = 0.8
        hero.stroke()
        LobbyInk.coral.setFill()
        NSBezierPath(roundedRect: NSRect(x: heroRect.minX + 21, y: heroRect.minY + 21,
                                        width: 3, height: heroRect.height - 42),
                     xRadius: 1.5, yRadius: 1.5).fill()
        let notesX = heroRect.minX + 34
        let notesWidth = (featured.first?.frame.minX ?? heroRect.maxX) - notesX - 12
        lobbyText("格斗双作  /  起手招式",
                  rect: NSRect(x: notesX, y: heroRect.minY + 14, width: notesWidth, height: 20),
                  font: .systemFont(ofSize: 14, weight: .bold), color: LobbyInk.gold)
        let rowHeight = (heroRect.height - 42) / 2
        for (index, button) in featured.enumerated() {
            let rowY = heroRect.minY + 42 + CGFloat(index) * rowHeight
            lobbyText(button.edition.title, rect: NSRect(x: notesX, y: rowY, width: notesWidth, height: 19),
                      font: .systemFont(ofSize: 13, weight: .bold), color: LobbyInk.white)
            lobbyText(lobbyMove(button.edition), rect: NSRect(x: notesX, y: rowY + 21,
                                                            width: notesWidth, height: 18),
                      font: .systemFont(ofSize: 12, weight: .medium), color: LobbyInk.muted)
        }

        lobbyText("全部游戏", rect: NSRect(x: margin, y: heroRect.maxY + 18, width: 130, height: 23),
                  font: .systemFont(ofSize: 16, weight: .bold), color: LobbyInk.white)
        lobbyText("\(editions.count) 款经典  ·  原版 / 无限生命",
                  rect: NSRect(x: bounds.width - margin - 300, y: heroRect.maxY + 21, width: 300, height: 18),
                  font: .systemFont(ofSize: 11, weight: .medium), color: LobbyInk.muted, alignment: .right)
        if editions.isEmpty {
            lobbyText("暂时没有可用的游戏", rect: NSRect(x: margin, y: gridTop + 45,
                                                       width: bounds.width - 2 * margin, height: 35),
                      font: .systemFont(ofSize: 20, weight: .semibold),
                      color: LobbyInk.muted, alignment: .center)
        }
        lobbyText("← ↑ ↓ →  选择    ↩  开始    G  所选模式    ⇧ G  全部模式",
                  rect: NSRect(x: margin, y: bounds.height - 28, width: bounds.width - 2 * margin - 100, height: 17),
                  font: .systemFont(ofSize: 11, weight: .medium), color: LobbyInk.quiet)
        let position = editions.firstIndex { $0.id == selectedID }.map { $0 + 1 } ?? 0
        lobbyText(String(format: "%02d  /  %02d", position, editions.count),
                  rect: NSRect(x: bounds.width - margin - 90, y: bounds.height - 28, width: 90, height: 17),
                  font: .monospacedDigitSystemFont(ofSize: 11, weight: .medium),
                  color: LobbyInk.muted, alignment: .right)
    }

    func select(_ id: String) {
        guard editions.contains(where: { $0.id == id }) else { return }
        let changed = selectedID != id
        selectedID = id
        for card in cards { card.launchButton.selected = card.launchButton.edition.id == id }
        needsDisplay = true
        if changed { onSelectionChanged?(id) }
    }

    func setMode(_ enabled: Bool, for id: String) {
        guard let index = editions.firstIndex(where: { $0.id == id }) else { return }
        modes[id] = enabled
        cards[index].modeButton.state = enabled ? .on : .off
        cards[index].modeButton.needsDisplay = true
        refreshGlobalMode()
    }

    func setAllModes(_ enabled: Bool) {
        for (index, edition) in editions.enumerated() {
            modes[edition.id] = enabled
            cards[index].modeButton.state = enabled ? .on : .off
            cards[index].modeButton.needsDisplay = true
        }
        refreshGlobalMode()
    }

    func moveSelection(horizontal: Int, vertical: Int) {
        guard !editions.isEmpty else { return }
        let current = editions.firstIndex { $0.id == selectedID } ?? 0
        var next = current
        if horizontal != 0 {
            next = ((current + horizontal) % editions.count + editions.count) % editions.count
        }
        if vertical != 0 {
            let rows = max(1, (editions.count + 2) / 3)
            let row = max(0, min(rows - 1, next / 3 + vertical))
            next = min(editions.count - 1, row * 3 + next % 3)
        }
        select(editions[next].id)
    }

    func confirmSelection() {
        guard let edition = selectedEdition else { return }
        onLaunch?(edition, selectedInvincible)
    }

    func toggleSelectedMode() {
        guard let edition = selectedEdition else { return }
        let enabled = !(modes[edition.id] ?? false)
        setMode(enabled, for: edition.id)
        onModeChanged?(edition.id, enabled)
    }

    func toggleAllModes() {
        guard !editions.isEmpty else { return }
        let enabled = !editions.allSatisfy { modes[$0.id] == true }
        setAllModes(enabled)
        onGlobalModeChanged?(enabled)
    }

    override func keyDown(with event: NSEvent) {
        if !handleNavigation(event) { super.keyDown(with: event) }
    }

    private func handleNavigation(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return false }
        switch event.keyCode {
        case 123: moveSelection(horizontal: -1, vertical: 0)
        case 124: moveSelection(horizontal: 1, vertical: 0)
        case 125: moveSelection(horizontal: 0, vertical: 1)
        case 126: moveSelection(horizontal: 0, vertical: -1)
        case 36, 76: confirmSelection()
        case 5:
            if event.modifierFlags.contains(.shift) { toggleAllModes() }
            else { toggleSelectedMode() }
        default: return false
        }
        if (123...126).contains(event.keyCode) { window?.makeFirstResponder(self) }
        return true
    }

    private func refreshGlobalMode() {
        let enabled = editions.filter { modes[$0.id] == true }.count
        globalMode.state = enabled == 0 ? .off : (enabled == editions.count ? .on : .mixed)
        globalMode.needsDisplay = true
    }

    @objc private func launchCard(_ sender: NSButton) {
        guard editions.indices.contains(sender.tag) else { return }
        select(editions[sender.tag].id)
        confirmSelection()
    }

    @objc private func changeCardMode(_ sender: NSButton) {
        guard editions.indices.contains(sender.tag) else { return }
        select(editions[sender.tag].id)
        toggleSelectedMode()
    }

    @objc private func launchFeature(_ sender: LobbyFeatureButton) {
        select(sender.edition.id)
        confirmSelection()
    }

    @objc private func changeGlobalMode(_ sender: NSButton) {
        toggleAllModes()
    }
}
