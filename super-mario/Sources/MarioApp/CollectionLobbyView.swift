import AppKit
import MarioCore
import MarioLevels
import MarioSprites
import MarioCombatCatalog

// MARK: - Artwork Helpers

@MainActor
private func buildClassic1985PreviewImage() -> NSImage? {
    let map = MarioLevelRegistry.levelMap()
    let sim = GameSimulation(levels: map, startingLevel: .w1_1, topScore: 124_800)
    sim.warpToLevel(.w1_1, preserveForm: false)
    var steps = 0
    while steps < 250 && sim.currentSnapshot.mario.x < 20.5 * 16.0 {
        let snap = sim.currentSnapshot
        let x = snap.mario.x
        var inp: InputButtons = [.right, .run]
        let goombaNear = snap.enemies.contains { $0.alive && $0.x > x && ($0.x - x) < 26.0 }
        if (x > 15.0 * 16.0 && x < 16.3 * 16.0) || goombaNear {
            if snap.mario.onGround || snap.mario.vy < 0 { inp.insert(.jump) }
        }
        _ = sim.step(input: inp)
        steps += 1
    }
    for i in 0..<16 {
        let onGnd = sim.currentSnapshot.mario.onGround
        _ = sim.step(input: (i == 0 && !onGnd) ? [.right] : [.right, .jump])
    }
    let renderer = NESFrameRenderer()
    let raw = renderer.render(snapshot: sim.currentSnapshot)
    let upscaled = renderer.upscale(raw, scale: 3, crtScanlines: false)
    return frameBufferToNSImage(upscaled)
}

@MainActor
func frameBufferToNSImage(_ fb: FrameBuffer) -> NSImage? {
    var pixels = fb.pixels
    let byteCount = pixels.count * 4
    let data = Data(bytes: &pixels, count: byteCount) as CFData
    guard let provider = CGDataProvider(data: data),
          let cs = CGColorSpace(name: CGColorSpace.sRGB),
          let cgImg = CGImage(
              width: fb.width,
              height: fb.height,
              bitsPerComponent: 8,
              bitsPerPixel: 32,
              bytesPerRow: fb.width * 4,
              space: cs,
              bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
              provider: provider,
              decode: nil,
              shouldInterpolate: false,
              intent: .defaultIntent
          ) else {
        return nil
    }
    return NSImage(cgImage: cgImg, size: NSSize(width: fb.width, height: fb.height))
}

@MainActor
private func drawCombatArtwork(_ image: NSImage?, in rect: NSRect, editionID: String, fallbackTitle: String, accent: NSColor) {
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect: rect).addClip()
    ArcadeUIInk.keycapBg.setFill()
    rect.fill()

    if let image, image.size.width > 0, image.size.height > 0 {
        let factor = max(rect.width / image.size.width, rect.height / image.size.height)
        let focusFromTop: CGFloat
        switch editionID {
        case "mario-combat": focusFromTop = 0.57
        case "mario-combat-deluxe": focusFromTop = 0.61
        case "super-smash-flash": focusFromTop = 0.45
        case "mario-remix-boss": focusFromTop = 0.65
        case "super-mario-rampage": focusFromTop = 0.72
        case "gangster-bros": focusFromTop = 0.80
        default: focusFromTop = 0.55
        }
        let cropW = min(image.size.width, rect.width / factor)
        let cropH = min(image.size.height, rect.height / factor)
        let focalY = image.size.height * (1.0 - focusFromTop)
        let srcY = min(image.size.height - cropH, max(0, focalY - cropH * 0.5))
        let src = NSRect(x: (image.size.width - cropW) * 0.5, y: srcY, width: cropW, height: cropH)
        image.draw(in: rect, from: src, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
    } else {
        accent.withAlphaComponent(0.14).setFill()
        rect.fill()
        ArcadeUIInk.drawText(
            fallbackTitle,
            in: NSRect(x: rect.minX + 16, y: rect.midY - 14, width: rect.width - 32, height: 28),
            font: .systemFont(ofSize: 18, weight: .bold),
            color: ArcadeUIInk.textPrimary
        )
    }
    NSGraphicsContext.restoreGraphicsState()
}

// MARK: - Combat Edition Card

@MainActor
private final class CombatEditionCardView: NSView {
    let edition: GameEdition
    private let artwork: NSImage?
    var selected: Bool = false { didSet { needsDisplay = true } }
    var invincible: Bool = false {
        didSet {
            modeToggle.isActiveHighlight = invincible
            modeToggle.titleText = invincible ? "无敌模式 ✓" : "原版模式"
            needsDisplay = true
        }
    }
    var onLaunch: (() -> Void)?
    var onToggleMode: (() -> Void)?

    private let modeToggle = NonStealingPillButton(title: "原版模式", accent: ArcadeUIInk.gold, fontSize: 11)
    private var hovering = false
    private var trackArea: NSTrackingArea?

    override var isFlipped: Bool { true }

    init(edition: GameEdition, artwork: NSImage?, invincible: Bool) {
        self.edition = edition
        self.artwork = artwork
        self.invincible = invincible
        super.init(frame: .zero)
        modeToggle.isActiveHighlight = invincible
        modeToggle.titleText = invincible ? "无敌模式 ✓" : "原版模式"
        modeToggle.onClick = { [weak self] in self?.onToggleMode?() }
        addSubview(modeToggle)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackArea { removeTrackingArea(trackArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackArea = area
    }

    override func mouseEntered(with event: NSEvent) { hovering = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovering = false; needsDisplay = true }

    override func mouseDown(with event: NSEvent) {
        let local = convert(event.locationInWindow, from: nil)
        if modeToggle.frame.contains(local) { return }
        onLaunch?()
    }

    override func layout() {
        super.layout()
        modeToggle.frame = NSRect(x: 12, y: bounds.height - 34, width: 102, height: 24)
    }

    override func draw(_ dirtyRect: NSRect) {
        let body = bounds.insetBy(dx: 1.5, dy: 1.5)
        let shape = NSBezierPath(roundedRect: body, xRadius: 11, yRadius: 11)
        let accent = ArcadeUIInk.accent(edition.accent)

        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        (hovering ? ArcadeUIInk.cardHover : ArcadeUIInk.cardBg).setFill()
        body.fill()

        let artH = max(68, body.height - 108)
        let artRect = NSRect(x: body.minX, y: body.minY, width: body.width, height: artH)
        drawCombatArtwork(artwork, in: artRect, editionID: edition.id, fallbackTitle: edition.title, accent: accent)

        // Year pill
        let yearRect = NSRect(x: artRect.maxX - 54, y: artRect.minY + 9, width: 44, height: 21)
        ArcadeUIInk.windowBg.withAlphaComponent(0.88).setFill()
        NSBezierPath(roundedRect: yearRect, xRadius: 5, yRadius: 5).fill()
        ArcadeUIInk.drawText(
            String(edition.year),
            in: yearRect.insetBy(dx: 2, dy: 3),
            font: .monospacedDigitSystemFont(ofSize: 10.5, weight: .bold),
            color: ArcadeUIInk.textPrimary,
            alignment: .center
        )

        let tx = body.minX + 13
        let tw = body.width - 26
        ArcadeUIInk.drawText(
            edition.titleZh,
            in: NSRect(x: tx, y: artRect.maxY + 7, width: tw - 54, height: 22),
            font: .systemFont(ofSize: 16.5, weight: .bold),
            color: ArcadeUIInk.textPrimary
        )
        ArcadeUIInk.drawText(
            edition.players > 1 ? "\(edition.players) 人同屏" : "单人",
            in: NSRect(x: body.maxX - 66, y: artRect.maxY + 10, width: 53, height: 16),
            font: .systemFont(ofSize: 10.5, weight: .semibold),
            color: edition.players > 1 ? ArcadeUIInk.emerald : ArcadeUIInk.textMuted,
            alignment: .right
        )

        let tag = edition.tags.first ?? ""
        let movePreview: String = {
            if let firstCombo = edition.combos.first {
                return firstCombo.components(separatedBy: "；").first ?? firstCombo
            }
            return edition.title
        }()

        ArcadeUIInk.drawText(
            "\(edition.title)  ·  \(tag)",
            in: NSRect(x: tx, y: artRect.maxY + 30, width: tw, height: 16),
            font: .systemFont(ofSize: 11.5, weight: .medium),
            color: ArcadeUIInk.textSecondary
        )
        ArcadeUIInk.drawText(
            movePreview,
            in: NSRect(x: tx, y: artRect.maxY + 48, width: tw, height: 16),
            font: .systemFont(ofSize: 11, weight: .regular),
            color: ArcadeUIInk.gold
        )

        ArcadeUIInk.border.withAlphaComponent(0.65).setFill()
        NSRect(x: tx, y: body.maxY - 39, width: tw, height: 0.75).fill()

        ArcadeUIInk.drawText(
            "开始游戏  ›",
            in: NSRect(x: body.maxX - 108, y: body.maxY - 29, width: 95, height: 18),
            font: .systemFont(ofSize: 11.5, weight: .bold),
            color: selected || hovering ? ArcadeUIInk.gold : ArcadeUIInk.textSecondary,
            alignment: .right
        )
        NSGraphicsContext.restoreGraphicsState()

        (selected ? ArcadeUIInk.coral : (hovering ? ArcadeUIInk.gold.withAlphaComponent(0.7) : ArcadeUIInk.border)).setStroke()
        shape.lineWidth = selected ? 2.0 : 0.9
        shape.stroke()
    }
}

// MARK: - Flagship Unified Collection Lobby (1985 Classic SMB + 6 Mario Combat SWFs)

@MainActor
final class MarioCollectionLobbyView: NSView {
    static let classicHeroID = "classic-1985"

    private let editions: [GameEdition]
    private var modes: [String: Bool]
    private var cards: [CombatEditionCardView] = []
    private let classicPreview: NSImage?
    private let playClassicBtn = NonStealingPillButton(title: "开始 1985 经典原版  ›", accent: ArcadeUIInk.coral, filled: true, fontSize: 13)
    private let playClassicTrainerBtn = NonStealingPillButton(title: "开启作弊与选关器进入  ›", accent: ArcadeUIInk.gold, filled: false, fontSize: 12.5)
    private let globalCombatModeBtn = NonStealingPillButton(title: "战斗系列全部无敌", accent: ArcadeUIInk.gold, filled: false, fontSize: 11.5)

    private var heroRect = NSRect.zero
    private var gridTop: CGFloat = 0
    private var margin: CGFloat = 28

    /// `"classic-1985"` or one of the 6 `GameEdition.id` strings.
    private(set) var selectedItemID: String

    var onLaunchClassic: ((_ openTrainerPanel: Bool) -> Void)?
    var onLaunchCombat: ((GameEdition, Bool) -> Void)?
    var onCombatModeChanged: ((String, Bool) -> Void)?
    var onAllCombatModesChanged: ((Bool) -> Void)?
    var onSelectionChanged: ((String) -> Void)?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    init(
        frame: NSRect,
        resources: URL?,
        editions: [GameEdition],
        selectedID: String?,
        invincibleByID: [String: Bool]
    ) {
        self.editions = editions
        self.modes = Dictionary(uniqueKeysWithValues: editions.map { ($0.id, invincibleByID[$0.id] ?? false) })
        if let sel = selectedID, (sel == Self.classicHeroID || editions.contains(where: { $0.id == sel })) {
            self.selectedItemID = sel
        } else {
            self.selectedItemID = Self.classicHeroID
        }
        self.classicPreview = buildClassic1985PreviewImage()
        super.init(frame: frame)
        autoresizingMask = [.width, .height]

        playClassicBtn.onClick = { [weak self] in
            self?.select(Self.classicHeroID)
            self?.onLaunchClassic?(false)
        }
        playClassicTrainerBtn.isActiveHighlight = true
        playClassicTrainerBtn.onClick = { [weak self] in
            self?.select(Self.classicHeroID)
            self?.onLaunchClassic?(true)
        }
        globalCombatModeBtn.onClick = { [weak self] in
            self?.toggleAllCombatModes()
        }
        addSubview(playClassicBtn)
        addSubview(playClassicTrainerBtn)
        addSubview(globalCombatModeBtn)

        for edition in editions {
            let art = resources.flatMap { NSImage(contentsOf: $0.appendingPathComponent(edition.cover)) }
            let isInv = modes[edition.id] ?? false
            let card = CombatEditionCardView(edition: edition, artwork: art, invincible: isInv)
            card.selected = (edition.id == self.selectedItemID)
            card.onLaunch = { [weak self, edition] in
                guard let self else { return }
                self.select(edition.id)
                self.onLaunchCombat?(edition, self.modes[edition.id] ?? false)
            }
            card.onToggleMode = { [weak self, edition] in
                guard let self else { return }
                self.select(edition.id)
                self.toggleCombatMode(for: edition.id)
            }
            cards.append(card)
            addSubview(card)
        }

        refreshGlobalButton()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    private var allSelectableIDs: [String] {
        [Self.classicHeroID] + editions.map(\.id)
    }

    func select(_ id: String) {
        guard id == Self.classicHeroID || editions.contains(where: { $0.id == id }) else { return }
        let changed = (selectedItemID != id)
        selectedItemID = id
        for card in cards {
            card.selected = (card.edition.id == id)
        }
        needsDisplay = true
        if changed { onSelectionChanged?(id) }
    }

    func setCombatMode(_ enabled: Bool, for id: String) {
        modes[id] = enabled
        if let card = cards.first(where: { $0.edition.id == id }) {
            card.invincible = enabled
        }
        refreshGlobalButton()
    }

    func toggleCombatMode(for id: String) {
        let next = !(modes[id] ?? false)
        setCombatMode(next, for: id)
        onCombatModeChanged?(id, next)
    }

    func toggleSelectedMode() {
        if selectedItemID == Self.classicHeroID {
            onLaunchClassic?(true)
        } else {
            toggleCombatMode(for: selectedItemID)
        }
    }

    func toggleAllCombatModes() {
        guard !editions.isEmpty else { return }
        let next = !editions.allSatisfy { modes[$0.id] == true }
        for ed in editions {
            modes[ed.id] = next
        }
        for card in cards {
            card.invincible = next
        }
        refreshGlobalButton()
        onAllCombatModesChanged?(next)
    }

    func confirmSelection() {
        if selectedItemID == Self.classicHeroID {
            onLaunchClassic?(false)
        } else if let edition = editions.first(where: { $0.id == selectedItemID }) {
            onLaunchCombat?(edition, modes[edition.id] ?? false)
        }
    }

    func moveSelection(horizontal: Int, vertical: Int) {
        if selectedItemID == Self.classicHeroID {
            if vertical > 0 || horizontal > 0 {
                if let first = editions.first { select(first.id) }
            } else if horizontal < 0, let last = editions.last {
                select(last.id)
            }
            return
        }

        guard let curIdx = editions.firstIndex(where: { $0.id == selectedItemID }) else {
            select(Self.classicHeroID)
            return
        }

        if vertical < 0 && curIdx < 3 {
            select(Self.classicHeroID)
            return
        }

        var next = curIdx
        if horizontal != 0 {
            next = (curIdx + horizontal + editions.count) % editions.count
        }
        if vertical != 0 {
            let candidate = curIdx + vertical * 3
            if candidate >= 0 && candidate < editions.count {
                next = candidate
            }
        }
        select(editions[next].id)
    }

    private func refreshGlobalButton() {
        let activeCount = editions.filter { modes[$0.id] == true }.count
        if activeCount == 0 {
            globalCombatModeBtn.titleText = "战斗系列全部无敌：关"
            globalCombatModeBtn.isActiveHighlight = false
        } else if activeCount == editions.count {
            globalCombatModeBtn.titleText = "战斗系列全部无敌：开 ✓"
            globalCombatModeBtn.isActiveHighlight = true
        } else {
            globalCombatModeBtn.titleText = "战斗系列无敌：\(activeCount)/\(editions.count)"
            globalCombatModeBtn.isActiveHighlight = true
        }
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if heroRect.contains(pt) {
            select(Self.classicHeroID)
            if event.clickCount >= 2 {
                onLaunchClassic?(false)
            }
        }
    }

    override func keyDown(with event: NSEvent) {
        let mods = event.modifierFlags.intersection([.command, .option, .control])
        guard mods.isEmpty else {
            super.keyDown(with: event)
            return
        }
        switch event.keyCode {
        case 123, 0: moveSelection(horizontal: -1, vertical: 0)
        case 124, 2: moveSelection(horizontal: 1, vertical: 0)
        case 126, 13: moveSelection(horizontal: 0, vertical: -1)
        case 125, 1: moveSelection(horizontal: 0, vertical: 1)
        case 36, 76, 49: confirmSelection()
        case 40: // K -> launch 1985 classic with trainer floating window
            select(Self.classicHeroID)
            onLaunchClassic?(true)
        case 5: // G / Shift+G
            if event.modifierFlags.contains(.shift) {
                toggleAllCombatModes()
            } else {
                toggleSelectedMode()
            }
        default:
            super.keyDown(with: event)
        }
    }

    override func layout() {
        super.layout()
        margin = bounds.width < 1140 ? 22 : 28
        let w = max(320, bounds.width - margin * 2)

        globalCombatModeBtn.frame = NSRect(x: bounds.width - margin - 186, y: 34, width: 186, height: 32)

        let heroH: CGFloat = bounds.height < 820 ? 182 : 196
        heroRect = NSRect(x: margin, y: 82, width: w, height: heroH)

        let previewW = round((heroH - 24) * (256.0 / 240.0))
        let textLeft = heroRect.minX + 16 + previewW + 22
        let btnY = heroRect.maxY - 46
        playClassicBtn.frame = NSRect(x: textLeft, y: btnY, width: 196, height: 33)
        playClassicTrainerBtn.frame = NSRect(x: textLeft + 208, y: btnY, width: 210, height: 33)

        gridTop = heroRect.maxY + 42
        let gap: CGFloat = 15
        let cols = 3
        let rows = max(2, (cards.count + cols - 1) / cols)
        let cardW = floor((w - gap * CGFloat(cols - 1)) / CGFloat(cols))
        let availH = max(330, bounds.height - gridTop - 40)
        let cardH = floor((availH - gap * CGFloat(rows - 1)) / CGFloat(rows))

        for (idx, card) in cards.enumerated() {
            let c = idx % cols
            let r = idx / cols
            card.frame = NSRect(
                x: margin + CGFloat(c) * (cardW + gap),
                y: gridTop + CGFloat(r) * (cardH + gap),
                width: cardW,
                height: cardH
            )
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        ArcadeUIInk.windowBg.setFill()
        bounds.fill()

        // 1. Top Title Bar
        ArcadeUIInk.drawText(
            "SUPER MARIO BROS.  ·  FLAGSHIP COLLECTION",
            in: NSRect(x: margin, y: 18, width: 520, height: 14),
            font: .monospacedSystemFont(ofSize: 10.5, weight: .bold),
            color: ArcadeUIInk.coral,
            kern: 1.6
        )
        ArcadeUIInk.drawText(
            "超级马里奥典藏合集",
            in: NSRect(x: margin, y: 34, width: 320, height: 38),
            font: .systemFont(ofSize: 30, weight: .heavy),
            color: ArcadeUIInk.textPrimary
        )
        ArcadeUIInk.drawText(
            "1985 经典原生 60Hz/120Hz 像素引擎  +  马里奥战斗真原版 Flash 六部曲",
            in: NSRect(x: margin + 286, y: 46, width: max(180, bounds.width - margin * 2 - 490), height: 20),
            font: .systemFont(ofSize: 13, weight: .medium),
            color: ArcadeUIInk.textSecondary
        )

        // 2. Hero Spotlight Card (1985 Super Mario Bros.)
        let heroSelected = (selectedItemID == Self.classicHeroID)
        let heroShape = NSBezierPath(roundedRect: heroRect, xRadius: 14, yRadius: 14)
        ArcadeUIInk.cardBg.setFill()
        heroShape.fill()
        (heroSelected ? ArcadeUIInk.coral : ArcadeUIInk.border).setStroke()
        heroShape.lineWidth = heroSelected ? 2.2 : 1.0
        heroShape.stroke()

        let previewH = heroRect.height - 24
        let previewW = round(previewH * (256.0 / 240.0))
        let previewRect = NSRect(x: heroRect.minX + 14, y: heroRect.minY + 12, width: previewW, height: previewH)
        NSGraphicsContext.saveGraphicsState()
        let clipPreview = NSBezierPath(roundedRect: previewRect, xRadius: 9, yRadius: 9)
        clipPreview.addClip()
        NSColor.black.setFill()
        previewRect.fill()
        if let classicPreview {
            NSGraphicsContext.current?.imageInterpolation = .none
            classicPreview.draw(in: previewRect, from: .zero, operation: .sourceOver, fraction: 1.0, respectFlipped: true, hints: nil)
        }
        NSGraphicsContext.restoreGraphicsState()
        ArcadeUIInk.border.setStroke()
        clipPreview.lineWidth = 1.0
        clipPreview.stroke()

        let textX = previewRect.maxX + 22
        let textW = max(200, heroRect.maxX - textX - 20)

        // Hero Pills
        let pills = ["1985 FC 原作复刻", "60.0988Hz Metal", "Ricoh 2A03 芯片音频", "全 32 关直达", "7 项实时金手指"]
        var px = textX
        let pillY = heroRect.minY + 15
        for pill in pills {
            let pw = ceil((pill as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 10.5, weight: .semibold)]).width) + 14
            if px + pw > heroRect.maxX - 16 { break }
            let pr = NSRect(x: px, y: pillY, width: pw, height: 20)
            ArcadeUIInk.gold.withAlphaComponent(0.14).setFill()
            NSBezierPath(roundedRect: pr, xRadius: 5, yRadius: 5).fill()
            ArcadeUIInk.drawText(
                pill,
                in: pr.insetBy(dx: 5, dy: 3),
                font: .systemFont(ofSize: 10.5, weight: .semibold),
                color: ArcadeUIInk.gold,
                alignment: .center
            )
            px += pw + 7
        }

        ArcadeUIInk.drawText(
            "超级马里奥兄弟  ·  Super Mario Bros. (1985)",
            in: NSRect(x: textX, y: heroRect.minY + 43, width: textW, height: 28),
            font: .systemFont(ofSize: 22, weight: .heavy),
            color: ArcadeUIInk.textPrimary
        )

        ArcadeUIInk.drawText(
            "100% 还原 1985 任天堂原版物理、2C02 调色板与全 32 关（含隐藏砖、跳关区、水下与迷宫城堡），支持双向丝滑镜头回卷。内置实时零重启金手指：无限生命、火力常驻、2C02 多色闪光无敌撞飞一切敌人、无限空中连跳、高跳/极速倍率、满金币与道具召唤，配备独立不冻结游戏的选关与键位悬浮窗。",
            in: NSRect(x: textX, y: heroRect.minY + 75, width: textW, height: 58),
            font: .systemFont(ofSize: 12.5, weight: .regular),
            color: ArcadeUIInk.textSecondary,
            wraps: true
        )

        // 3. Combat Section Header
        ArcadeUIInk.drawText(
            "马里奥战斗系列 6 部曲",
            in: NSRect(x: margin, y: heroRect.maxY + 13, width: 260, height: 22),
            font: .systemFont(ofSize: 16.5, weight: .bold),
            color: ArcadeUIInk.textPrimary
        )
        ArcadeUIInk.drawText(
            "2003–2009 真原版离线 SWF  ·  内置 Ruffle WASM 与独立不冻结出招窗  ·  支持原版 / 无敌版热切换",
            in: NSRect(x: margin + 200, y: heroRect.maxY + 16, width: max(200, bounds.width - margin * 2 - 200), height: 18),
            font: .systemFont(ofSize: 11.5, weight: .medium),
            color: ArcadeUIInk.textMuted,
            alignment: .right
        )

        // 4. Footer
        ArcadeUIInk.drawText(
            "← ↑ ↓ → 选择游戏    ↩ 立即开始    K 开启 1985 作弊器进入    G 切换所选无敌/作弊    ⇧G 战斗系列全部无敌",
            in: NSRect(x: margin, y: bounds.height - 26, width: bounds.width - margin * 2 - 90, height: 16),
            font: .systemFont(ofSize: 11, weight: .medium),
            color: ArcadeUIInk.textMuted
        )

        let idx = (allSelectableIDs.firstIndex(of: selectedItemID) ?? 0) + 1
        ArcadeUIInk.drawText(
            String(format: "%02d / %02d", idx, allSelectableIDs.count),
            in: NSRect(x: bounds.width - margin - 80, y: bounds.height - 26, width: 80, height: 16),
            font: .monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
            color: ArcadeUIInk.textSecondary,
            alignment: .right
        )
    }
}

// MARK: - Stage Top Bars & Containers (Classic 1985 & Mario Combat SWF)

enum ClassicStageBarAction {
    case backToLobby
    case toggleTrainerWindow
    case previousStage
    case nextStage
    case restartStage
    case toggleMute
}

@MainActor
final class ClassicStageContainerView: NSView {
    static let barHeight: CGFloat = 46

    let pixelView: MetalPixelView
    private let backBtn = NonStealingPillButton(title: "‹ 返回大厅 ⌘L", accent: ArcadeUIInk.gold, fontSize: 11.5)
    private let trainerBtn = NonStealingPillButton(title: "作弊与选关窗 ⌘K", accent: ArcadeUIInk.gold, fontSize: 11.5)
    private let prevBtn = NonStealingPillButton(title: "◀ 上一关", accent: ArcadeUIInk.gold, fontSize: 11.5)
    private let nextBtn = NonStealingPillButton(title: "下一关 ▶", accent: ArcadeUIInk.gold, fontSize: 11.5)
    private let restartBtn = NonStealingPillButton(title: "重开 ⌘R", accent: ArcadeUIInk.coral, fontSize: 11.5)
    private let muteBtn = NonStealingPillButton(title: "声音", accent: ArcadeUIInk.emerald, fontSize: 11.5)

    private var stageText: String = "World 1-1"
    private var activeCheatCount: Int = 0
    var onAction: ((ClassicStageBarAction) -> Void)?

    override var isFlipped: Bool { true }

    init(frame: NSRect, pixelView: MetalPixelView) {
        self.pixelView = pixelView
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        backBtn.onClick = { [weak self] in self?.onAction?(.backToLobby) }
        trainerBtn.onClick = { [weak self] in self?.onAction?(.toggleTrainerWindow) }
        prevBtn.onClick = { [weak self] in self?.onAction?(.previousStage) }
        nextBtn.onClick = { [weak self] in self?.onAction?(.nextStage) }
        restartBtn.onClick = { [weak self] in self?.onAction?(.restartStage) }
        muteBtn.onClick = { [weak self] in self?.onAction?(.toggleMute) }

        addSubview(pixelView)
        for btn in [backBtn, trainerBtn, prevBtn, nextBtn, restartBtn, muteBtn] {
            addSubview(btn)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func updateStatus(levelCode: String, trainerOpen: Bool, cheatCount: Int, muted: Bool) {
        self.stageText = "World \(levelCode)"
        self.activeCheatCount = cheatCount
        trainerBtn.isActiveHighlight = trainerOpen || cheatCount > 0
        trainerBtn.titleText = cheatCount > 0 ? "作弊与选关 (\(cheatCount)) ✓" : "作弊与选关窗 ⌘K"
        muteBtn.titleText = muted ? "已静音" : "声音"
        muteBtn.isActiveHighlight = muted
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        let w = bounds.width
        let h = bounds.height
        let stageAreaH = max(1, h - Self.barHeight)

        // Exact 256:240 aspect-locked centering inside the black stage viewport
        let aspect = CGFloat(NESConstants.screenWidth) / CGFloat(NESConstants.screenHeight)
        var vw = w
        var vh = round(vw / aspect)
        if vh > stageAreaH {
            vh = stageAreaH
            vw = round(vh * aspect)
        }
        let vx = floor((w - vw) * 0.5)
        let vy = Self.barHeight + floor((stageAreaH - vh) * 0.5)
        pixelView.frame = NSRect(x: vx, y: vy, width: vw, height: vh)

        backBtn.frame = NSRect(x: 14, y: 9, width: 108, height: 28)

        let widths: [CGFloat] = [138, 76, 76, 76, 68]
        let btns = [trainerBtn, prevBtn, nextBtn, restartBtn, muteBtn]
        let gap: CGFloat = 7
        let totalRight = widths.reduce(0, +) + gap * CGFloat(widths.count - 1)
        var rx = max(280, w - totalRight - 14)
        for (i, b) in btns.enumerated() {
            b.frame = NSRect(x: rx, y: 9, width: widths[i], height: 28)
            rx += widths[i] + gap
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()

        let barRect = NSRect(x: 0, y: 0, width: bounds.width, height: Self.barHeight)
        ArcadeUIInk.windowBg.setFill()
        barRect.fill()
        ArcadeUIInk.border.setFill()
        NSRect(x: 0, y: Self.barHeight - 1, width: bounds.width, height: 1).fill()

        let titleX: CGFloat = 134
        let titleMaxW = max(100, trainerBtn.frame.minX - titleX - 12)
        ArcadeUIInk.drawText(
            "1985 超级马里奥兄弟  ·  \(stageText)",
            in: NSRect(x: titleX, y: 13, width: titleMaxW, height: 20),
            font: .systemFont(ofSize: 14, weight: .bold),
            color: ArcadeUIInk.textPrimary
        )
    }
}

enum CombatStageBarAction {
    case backToLobby
    case toggleMode
    case restart
    case toggleMute
    case toggleMovesWindow
}

@MainActor
final class CombatStageContainerView: NSView {
    static let barHeight: CGFloat = 48

    let edition: GameEdition
    let surface: NSView
    private let backBtn = NonStealingPillButton(title: "‹ 返回大厅 ⌘L", accent: ArcadeUIInk.gold, fontSize: 11.5)
    private let modeBtn = NonStealingPillButton(title: "原版模式", accent: ArcadeUIInk.gold, fontSize: 11.5)
    private let restartBtn = NonStealingPillButton(title: "重新开始 ⌘R", accent: ArcadeUIInk.coral, fontSize: 11.5)
    private let muteBtn = NonStealingPillButton(title: "声音", accent: ArcadeUIInk.emerald, fontSize: 11.5)
    private let movesBtn = NonStealingPillButton(title: "键位出招窗 ⌘/", accent: ArcadeUIInk.gold, fontSize: 11.5)

    var onAction: ((CombatStageBarAction) -> Void)?

    override var isFlipped: Bool { true }

    init(frame: NSRect, edition: GameEdition, invincible: Bool, muted: Bool, movesOpen: Bool, surface: NSView) {
        self.edition = edition
        self.surface = surface
        super.init(frame: frame)
        autoresizingMask = [.width, .height]
        wantsLayer = true
        layer?.backgroundColor = NSColor(srgbRed: 0.03, green: 0.035, blue: 0.045, alpha: 1).cgColor

        backBtn.onClick = { [weak self] in self?.onAction?(.backToLobby) }
        modeBtn.onClick = { [weak self] in self?.onAction?(.toggleMode) }
        restartBtn.onClick = { [weak self] in self?.onAction?(.restart) }
        muteBtn.onClick = { [weak self] in self?.onAction?(.toggleMute) }
        movesBtn.onClick = { [weak self] in self?.onAction?(.toggleMovesWindow) }

        addSubview(surface)
        for btn in [backBtn, modeBtn, restartBtn, muteBtn, movesBtn] {
            addSubview(btn)
        }
        update(invincible: invincible, muted: muted, movesOpen: movesOpen)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func update(invincible: Bool, muted: Bool, movesOpen: Bool) {
        modeBtn.titleText = invincible ? "无敌模式 ✓ ⌘G" : "原版模式 ⌘G"
        modeBtn.isActiveHighlight = invincible
        muteBtn.titleText = muted ? "已静音" : "声音"
        muteBtn.isActiveHighlight = muted
        movesBtn.titleText = movesOpen ? "出招窗已开 ✓" : "键位出招窗 ⌘/"
        movesBtn.isActiveHighlight = movesOpen
        needsDisplay = true
    }

    override func layout() {
        super.layout()
        let w = bounds.width
        let h = bounds.height
        surface.frame = NSRect(x: 0, y: Self.barHeight, width: w, height: max(1, h - Self.barHeight))

        backBtn.frame = NSRect(x: 14, y: 10, width: 108, height: 28)

        let widths: [CGFloat] = [116, 98, 68, 114]
        let btns = [modeBtn, restartBtn, muteBtn, movesBtn]
        let gap: CGFloat = 8
        let total = widths.reduce(0, +) + gap * CGFloat(widths.count - 1)
        var rx = max(280, w - total - 14)
        for (i, b) in btns.enumerated() {
            b.frame = NSRect(x: rx, y: 10, width: widths[i], height: 28)
            rx += widths[i] + gap
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor(srgbRed: 0.03, green: 0.035, blue: 0.045, alpha: 1).setFill()
        bounds.fill()

        let barRect = NSRect(x: 0, y: 0, width: bounds.width, height: Self.barHeight)
        ArcadeUIInk.windowBg.setFill()
        barRect.fill()
        ArcadeUIInk.border.setFill()
        NSRect(x: 0, y: Self.barHeight - 1, width: bounds.width, height: 1).fill()

        let titleX: CGFloat = 134
        let maxW = max(100, modeBtn.frame.minX - titleX - 12)
        ArcadeUIInk.drawText(
            "\(edition.titleZh)  ·  \(edition.title) (\(edition.year))",
            in: NSRect(x: titleX, y: 14, width: maxW, height: 20),
            font: .systemFont(ofSize: 14, weight: .bold),
            color: ArcadeUIInk.textPrimary
        )
    }
}
