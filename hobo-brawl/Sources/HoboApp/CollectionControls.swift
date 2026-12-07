import AppKit

@MainActor
final class GallerySwitch: NSButton {
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        let enabled = state == .on
        let track = NSRect(x: 1, y: (bounds.height - 22) / 2, width: 39, height: 22)
        let shape = NSBezierPath(roundedRect: track, xRadius: 11, yRadius: 11)
        (enabled ? Palette.accent : Palette.muted).setFill()
        shape.fill()
        let knob = NSRect(x: enabled ? track.maxX - 19 : track.minX + 3,
                          y: track.minY + 3, width: 16, height: 16)
        (enabled ? Palette.paper : NSColor.white).setFill()
        NSBezierPath(ovalIn: knob).fill()
    }
}

@MainActor
final class StageButton: NSButton {
    var selectedForPad = false { didSet { needsDisplay = true } }
    var accent = false { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 7, yRadius: 7)
        (accent ? Palette.accent : Palette.card).setFill()
        shape.fill()
        (selectedForPad || isHighlighted ? Palette.accent : Palette.border).setStroke()
        shape.lineWidth = selectedForPad || isHighlighted ? 2.5 : 1
        shape.stroke()
        let color = accent ? Palette.paper : Palette.ink
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let text = NSAttributedString(string: title, attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .semibold),
                                                                  .foregroundColor: color, .paragraphStyle: style])
        let h = ceil(text.size().height)
        text.draw(in: NSRect(x: 0, y: floor((bounds.height - h) / 2), width: bounds.width, height: h + 2))
    }
}

@MainActor
final class StageBar: NSView {
    override func draw(_ dirtyRect: NSRect) {
        Palette.paper.setFill()
        bounds.fill()
        Palette.border.setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
    }
}
