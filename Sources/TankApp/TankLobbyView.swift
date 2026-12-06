import AppKit
import TankCore

@MainActor
private func drawTextLine(
    _ value: String,
    in rect: NSRect,
    font: NSFont,
    color: NSColor,
    alignment: NSTextAlignment = .left,
    spacing: CGFloat = 0
) {
    let style = NSMutableParagraphStyle()
    style.alignment = alignment
    style.lineBreakMode = .byTruncatingTail
    (value as NSString).draw(
        in: rect,
        withAttributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style,
            .kern: spacing
        ]
    )
}

@MainActor
private func drawBadgePill(_ text: String, at origin: NSPoint, background: NSColor, foreground: NSColor = .white) -> CGFloat {
    let font = NSFont.monospacedSystemFont(ofSize: 9.5, weight: .bold)
    let measured = (text as NSString).size(withAttributes: [.font: font])
    let width = ceil(measured.width) + 12
    let rect = NSRect(x: origin.x, y: origin.y, width: width, height: 18)
    let path = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)
    background.setFill()
    path.fill()
    drawTextLine(text, in: NSRect(x: rect.minX + 6, y: rect.minY + 2.5, width: width - 12, height: 14), font: font, color: foreground, alignment: .center)
    return width
}

@MainActor
private final class TankGameCard: NSButton {
    let game: TankGame
    let cover: NSImage?
    let starts: Int
    var isCurrent = false { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }

    init(game: TankGame, resourcesRoot: URL, starts: Int) {
        self.game = game
        let coverURL = game.imageURL("cover", in: resourcesRoot)
        let gameplayURL = game.imageURL("gameplay", in: resourcesRoot)
        self.cover = NSImage(contentsOf: coverURL) ?? NSImage(contentsOf: gameplayURL)
        self.starts = starts
        super.init(frame: .zero)
        title = game.title
        isBordered = false
        focusRingType = .none
        setAccessibilityLabel("\(game.title)，\(game.englishTitle)，\(game.year) 年，\(game.playersBadge)")
        toolTip = "\(game.fullName) (\(game.year)) · \(game.summary)"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let body = bounds.insetBy(dx: 2, dy: 2)
        let shape = NSBezierPath(roundedRect: body, xRadius: 11, yRadius: 11)
        let catAccent = TankPalette.accent(for: game.category)

        NSGraphicsContext.saveGraphicsState()
        shape.addClip()

        TankPalette.card.setFill()
        body.fill()

        let artHeight = max(96, floor(body.height - 96))
        let art = NSRect(x: body.minX, y: body.minY, width: body.width, height: artHeight)
        NSColor(srgbRed: 0.08, green: 0.10, blue: 0.12, alpha: 1).setFill()
        art.fill()

        if let cover, cover.size.width > 0, cover.size.height > 0 {
            let scale = max(art.width / cover.size.width, art.height / cover.size.height)
            let sourceSize = NSSize(width: art.width / scale, height: art.height / scale)
            let source = NSRect(
                x: (cover.size.width - sourceSize.width) / 2,
                y: (cover.size.height - sourceSize.height) / 2,
                width: sourceSize.width,
                height: sourceSize.height
            )
            cover.draw(in: art, from: source, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        } else {
            // Subtle tactical grid placeholder before first headless screenshot capture
            catAccent.withAlphaComponent(0.18).setFill()
            art.fill()
            drawTextLine(
                game.englishTitle.uppercased(),
                in: NSRect(x: art.minX + 12, y: art.midY - 10, width: art.width - 24, height: 22),
                font: .monospacedSystemFont(ofSize: 13, weight: .bold),
                color: NSColor.white.withAlphaComponent(0.75),
                alignment: .center
            )
        }

        // Top badges over artwork
        let runtimeColor = game.runtime == .nes
            ? NSColor(srgbRed: 0.78, green: 0.19, blue: 0.14, alpha: 0.90)
            : NSColor(srgbRed: 0.12, green: 0.15, blue: 0.19, alpha: 0.85)
        let leftW = drawBadgePill(game.runtime.badgeText, at: NSPoint(x: art.minX + 8, y: art.minY + 8), background: runtimeColor)
        _ = drawBadgePill(
            game.playersBadge,
            at: NSPoint(x: art.minX + 14 + leftW, y: art.minY + 8),
            background: NSColor(white: 0.08, alpha: 0.76)
        )

        let textX = body.minX + 12
        let textW = body.width - 24

        drawTextLine(
            game.category.shortName.uppercased() + " · " + game.englishTitle.uppercased(),
            in: NSRect(x: textX, y: art.maxY + 8, width: textW, height: 13),
            font: .monospacedSystemFont(ofSize: 9.5, weight: .semibold),
            color: catAccent,
            spacing: 0.4
        )
        drawTextLine(
            game.title,
            in: NSRect(x: textX, y: art.maxY + 23, width: textW - 42, height: 22),
            font: .systemFont(ofSize: 15.5, weight: .bold),
            color: TankPalette.ink
        )
        drawTextLine(
            String(game.year),
            in: NSRect(x: textX + textW - 40, y: art.maxY + 26, width: 40, height: 15),
            font: .monospacedDigitSystemFont(ofSize: 11, weight: .medium),
            color: TankPalette.muted,
            alignment: .right
        )
        drawTextLine(
            game.summary,
            in: NSRect(x: textX, y: art.maxY + 48, width: textW, height: 18),
            font: .systemFont(ofSize: 11.5),
            color: TankPalette.muted
        )

        let statusText = starts == 0 ? "未游玩 · 支持原版 / 无敌版" : "已启动 \(starts) 次 · 支持原版 / 无敌版"
        drawTextLine(
            statusText,
            in: NSRect(x: textX, y: art.maxY + 71, width: textW, height: 15),
            font: .systemFont(ofSize: 10.5, weight: .medium),
            color: starts == 0 ? TankPalette.muted : TankPalette.accent
        )

        NSGraphicsContext.restoreGraphicsState()

        (isCurrent || isHighlighted ? TankPalette.accent : TankPalette.border).setStroke()
        shape.lineWidth = isCurrent || isHighlighted ? 2.5 : 0.8
        shape.stroke()
    }
}

@MainActor
private final class FlippedGridContainer: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
final class TankLobbyView: NSView {
    private let catalog: TankCatalog
    private let resourcesRoot: URL
    private let history: [String: Int]
    private var visibleGames: [TankGame] = []
    private var cards: [TankGameCard] = []
    private var filterCategory: TankCategory? = nil
    private var categoryButtons: [CategoryPillButton] = []
    private let scrollView = NSScrollView()
    private let gridContainer = FlippedGridContainer()
    private let modeSwitch = TankModeSwitch()
    private let modeText = NSTextField(labelWithString: "无敌模式")
    private var selectedIndex: Int = 0
    private var godMode: Bool
    private var currentColumns: Int = 4

    var onChoose: ((TankGame) -> Void)?
    var onMode: (() -> Void)?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(
        frame: NSRect,
        catalog: TankCatalog,
        resourcesRoot: URL,
        selectedGameID: String?,
        godMode: Bool,
        history: [String: Int]
    ) {
        self.catalog = catalog
        self.resourcesRoot = resourcesRoot
        self.history = history
        self.godMode = godMode
        super.init(frame: frame)
        autoresizingMask = [.width, .height]

        modeSwitch.setButtonType(.pushOnPushOff)
        modeSwitch.isBordered = false
        modeSwitch.title = ""
        modeSwitch.focusRingType = .none
        modeSwitch.setAccessibilityRole(.checkBox)
        modeSwitch.target = self
        modeSwitch.action = #selector(changeMode(_:))
        modeSwitch.state = godMode ? .on : .off
        modeSwitch.setAccessibilityLabel("无敌模式")
        modeSwitch.identifier = NSUserInterfaceItemIdentifier("god-mode-switch")
        addSubview(modeSwitch)

        modeText.font = .systemFont(ofSize: 13, weight: .semibold)
        modeText.textColor = TankPalette.ink
        addSubview(modeText)

        buildCategoryPills()

        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.documentView = gridContainer
        addSubview(scrollView)

        reloadCards(preferredGameID: selectedGameID)
        setAccessibilityLabel("经典坦克大战终极典藏合集大厅")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    private func buildCategoryPills() {
        for btn in categoryButtons { btn.removeFromSuperview() }
        categoryButtons.removeAll()

        let allBtn = CategoryPillButton()
        allBtn.title = "全部 (\(catalog.games.count))"
        allBtn.isBordered = false
        allBtn.focusRingType = .none
        allBtn.tag = -1
        allBtn.target = self
        allBtn.action = #selector(selectCategory(_:))
        allBtn.pillAccent = TankPalette.accent
        allBtn.isSelectedPill = (filterCategory == nil)
        addSubview(allBtn)
        categoryButtons.append(allBtn)

        for (idx, cat) in TankCategory.allCases.enumerated() {
            let count = catalog.games(in: cat).count
            guard count > 0 else { continue }
            let btn = CategoryPillButton()
            btn.title = "\(cat.shortName) (\(count))"
            btn.isBordered = false
            btn.focusRingType = .none
            btn.tag = idx
            btn.target = self
            btn.action = #selector(selectCategory(_:))
            btn.pillAccent = TankPalette.accent(for: cat)
            btn.isSelectedPill = (filterCategory == cat)
            addSubview(btn)
            categoryButtons.append(btn)
        }
    }

    private func reloadCards(preferredGameID: String?) {
        for card in cards { card.removeFromSuperview() }
        cards.removeAll()

        if let filterCategory {
            visibleGames = catalog.games(in: filterCategory)
        } else {
            visibleGames = catalog.games
        }

        if let preferredGameID, let idx = visibleGames.firstIndex(where: { $0.id == preferredGameID }) {
            selectedIndex = idx
        } else {
            selectedIndex = 0
        }

        for (index, game) in visibleGames.enumerated() {
            let card = TankGameCard(game: game, resourcesRoot: resourcesRoot, starts: history[game.id] ?? 0)
            card.tag = index
            card.target = self
            card.action = #selector(chooseCard(_:))
            card.isCurrent = (index == selectedIndex)
            cards.append(card)
            gridContainer.addSubview(card)
        }

        for btn in categoryButtons {
            if btn.tag == -1 {
                btn.isSelectedPill = (filterCategory == nil)
            } else if TankCategory.allCases.indices.contains(btn.tag) {
                btn.isSelectedPill = (filterCategory == TankCategory.allCases[btn.tag])
            }
        }

        needsLayout = true
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        let margin: CGFloat = bounds.width < 940 ? 20 : 28

        modeSwitch.frame = NSRect(x: bounds.width - margin - 42, y: 38, width: 42, height: 24)
        modeText.frame = NSRect(x: bounds.width - margin - 108, y: 40, width: 64, height: 20)

        var pillX = margin
        let pillY: CGFloat = 86
        for btn in categoryButtons {
            let textW = (btn.title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12, weight: .semibold)]).width
            let w = ceil(textW) + 24
            btn.frame = NSRect(x: pillX, y: pillY, width: w, height: 28)
            pillX += w + 8
        }

        let gridTop: CGFloat = 126
        let footerHeight: CGFloat = 34
        let scrollRect = NSRect(
            x: 0,
            y: gridTop,
            width: bounds.width,
            height: max(120, bounds.height - gridTop - footerHeight)
        )
        scrollView.frame = scrollRect

        let availableWidth = max(300, scrollView.contentSize.width - 2 * margin)
        let columns = availableWidth >= 980 ? 4 : (availableWidth >= 680 ? 3 : 2)
        currentColumns = columns
        let gap: CGFloat = 14
        let cardW = floor((availableWidth - CGFloat(columns - 1) * gap) / CGFloat(columns))
        let cardH: CGFloat = max(210, min(244, floor(cardW * 0.78)))

        for (index, card) in cards.enumerated() {
            let row = index / columns
            let col = index % columns
            card.frame = NSRect(
                x: margin + CGFloat(col) * (cardW + gap),
                y: 6 + CGFloat(row) * (cardH + gap),
                width: cardW,
                height: cardH
            ).integral
        }

        let rowCount = cards.isEmpty ? 1 : (cards.count + columns - 1) / columns
        let contentHeight = max(scrollRect.height, 16 + CGFloat(rowCount) * cardH + CGFloat(max(0, rowCount - 1)) * gap)
        gridContainer.frame = NSRect(x: 0, y: 0, width: scrollView.contentSize.width, height: contentHeight)
    }

    override func draw(_ dirtyRect: NSRect) {
        TankPalette.paper.setFill()
        bounds.fill()

        let margin: CGFloat = bounds.width < 940 ? 20 : 28
        drawTextLine(
            "TANK CLASSICS  /  100% ORIGINAL SWF & FC NES ANTHOLOGY",
            in: NSRect(x: margin, y: 16, width: 520, height: 14),
            font: .monospacedSystemFont(ofSize: 10, weight: .semibold),
            color: TankPalette.accent,
            spacing: 1.4
        )
        drawTextLine(
            "经典坦克大战",
            in: NSRect(x: margin - 1, y: 32, width: 230, height: 42),
            font: .systemFont(ofSize: 30, weight: .heavy),
            color: TankPalette.ink
        )
        drawTextLine(
            "终极典藏合集 · \(catalog.games.count) 款真原版",
            in: NSRect(x: margin + 200, y: 47, width: 280, height: 22),
            font: .systemFont(ofSize: 15, weight: .medium),
            color: TankPalette.muted
        )

        TankPalette.border.setFill()
        NSRect(x: margin, y: 76, width: bounds.width - 2 * margin, height: 1).fill()
        NSRect(x: margin, y: bounds.height - 34, width: bounds.width - 2 * margin, height: 1).fill()

        let modeHint = godMode ? "当前：无敌模式 (无限生命 / 钢板护盾)" : "当前：原版模式 (100% 原汁原味)"
        drawTextLine(
            "← ↑ ↓ → 选卡    ↩ 开始    G 切换原版/无敌    Tab 切换分类    ·    \(modeHint)",
            in: NSRect(x: margin, y: bounds.height - 24, width: bounds.width - 2 * margin - 100, height: 16),
            font: .systemFont(ofSize: 11, weight: .medium),
            color: TankPalette.muted
        )
        let counter = visibleGames.isEmpty ? "0 / 0" : "\(selectedIndex + 1) / \(visibleGames.count)"
        drawTextLine(
            counter,
            in: NSRect(x: bounds.width - margin - 90, y: bounds.height - 24, width: 90, height: 16),
            font: .monospacedSystemFont(ofSize: 11, weight: .semibold),
            color: TankPalette.muted,
            alignment: .right
        )
    }

    @objc private func chooseCard(_ sender: NSButton) {
        setSelection(sender.tag)
        confirm()
    }

    @objc private func changeMode(_ sender: Any?) {
        onMode?()
    }

    @objc private func selectCategory(_ sender: NSButton) {
        let currentID = selectedGame?.id
        if sender.tag == -1 {
            filterCategory = nil
        } else if TankCategory.allCases.indices.contains(sender.tag) {
            filterCategory = TankCategory.allCases[sender.tag]
        }
        reloadCards(preferredGameID: currentID)
    }

    func cycleCategory() {
        let options: [TankCategory?] = [nil] + catalog.categoriesPresent
        guard options.count > 1 else { return }
        let idx = options.firstIndex(where: { $0 == filterCategory }) ?? 0
        filterCategory = options[(idx + 1) % options.count]
        reloadCards(preferredGameID: selectedGame?.id)
    }

    func setMode(_ enabled: Bool) {
        godMode = enabled
        modeSwitch.state = enabled ? .on : .off
        needsDisplay = true
    }

    var selectedGame: TankGame? {
        guard visibleGames.indices.contains(selectedIndex) else { return nil }
        return visibleGames[selectedIndex]
    }

    private func setSelection(_ index: Int) {
        guard !cards.isEmpty else { return }
        selectedIndex = max(0, min(cards.count - 1, index))
        for card in cards {
            card.isCurrent = (card.tag == selectedIndex)
        }
        gridContainer.scrollToVisible(cards[selectedIndex].frame.insetBy(dx: -8, dy: -8))
        needsDisplay = true
    }

    func move(_ keyCode: UInt16) {
        guard !cards.isEmpty else { return }
        let count = cards.count
        let cols = max(1, currentColumns)
        switch keyCode {
        case 123: // Left
            setSelection((selectedIndex + count - 1) % count)
        case 124: // Right
            setSelection((selectedIndex + 1) % count)
        case 125: // Down
            if selectedIndex + cols < count {
                setSelection(selectedIndex + cols)
            } else {
                setSelection(count - 1)
            }
        case 126: // Up
            if selectedIndex - cols >= 0 {
                setSelection(selectedIndex - cols)
            }
        default:
            break
        }
    }

    func confirm() {
        guard let game = selectedGame else { return }
        onChoose?(game)
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123...126:
            move(event.keyCode)
        case 36, 76, 49: // Return, Enter, Space
            confirm()
        case 5: // G
            onMode?()
        case 48: // Tab
            cycleCategory()
        default:
            super.keyDown(with: event)
        }
    }
}
