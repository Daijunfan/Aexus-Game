import AppKit
import OldGamesCore
import SwiftUI

@MainActor
public final class HubWindow: NSWindow {
    private let offscreen: Bool
    public override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        offscreen ? frameRect : super.constrainFrameRect(frameRect, to: screen)
    }
    public let store: HubStoreViewModel
    public let host: NSHostingView<OldGamesRootView>
    private var swipeDistance = NSPoint.zero
    private var trackingSwipe = false

    public init(store: HubStoreViewModel, rect: NSRect, offscreen: Bool = false) {
        self.offscreen = offscreen
        self.store = store
        host = NSHostingView(rootView: OldGamesRootView(store: store))
        super.init(contentRect: rect,
                   styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        if offscreen { alphaValue = 0 }
        title = "Old Games"
        titleVisibility = .hidden
        isReleasedWhenClosed = false
        isMovableByWindowBackground = false
        host.sizingOptions = []
        host.translatesAutoresizingMaskIntoConstraints = false
        let canvas = NSView()
        contentView = canvas
        canvas.addSubview(host)
        if let guide = contentLayoutGuide as? NSLayoutGuide {
            NSLayoutConstraint.activate([
                host.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
                host.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
                host.topAnchor.constraint(equalTo: guide.topAnchor),
                host.bottomAnchor.constraint(equalTo: guide.bottomAnchor)
            ])
        }
    }

    public override func sendEvent(_ event: NSEvent) {
        guard attachedSheet == nil else {
            super.sendEvent(event)
            return
        }
        if event.type == .swipe, abs(event.deltaX) > abs(event.deltaY) {
            navigate(delta: event.deltaX)
            return
        }
        if event.type == .scrollWheel, event.hasPreciseScrollingDeltas {
            if event.phase.contains(.began) {
                swipeDistance = .zero
                let target = contentView?.hitTest(event.locationInWindow)
                var ancestor = target
                trackingSwipe = true
                while let view = ancestor {
                    if let scroll = view as? NSScrollView, let doc = scroll.documentView,
                       doc.bounds.width > scroll.contentView.bounds.width + 1 {
                        trackingSwipe = false
                        break
                    }
                    ancestor = view.superview
                }
            }
            if event.phase.contains(.cancelled) {
                trackingSwipe = false
            } else if trackingSwipe, event.momentumPhase.isEmpty {
                swipeDistance.x += event.scrollingDeltaX
                swipeDistance.y += event.scrollingDeltaY
                if abs(swipeDistance.y) > 18, abs(swipeDistance.y) > abs(swipeDistance.x) {
                    trackingSwipe = false
                } else if event.phase.contains(.ended) {
                    trackingSwipe = false
                    if abs(swipeDistance.x) >= 64, abs(swipeDistance.x) > 2 * abs(swipeDistance.y) {
                        navigate(delta: swipeDistance.x)
                        return
                    }
                }
            }
        }
        super.sendEvent(event)
    }

    private func navigate(delta: CGFloat) {
        if delta > 0 { store.goBack() }
        if delta < 0 { store.goForward() }
    }
}

struct HubButtonStyle: ButtonStyle {
    var id: String? = nil
    func makeBody(configuration: Configuration) -> some View {
        Feedback(configuration: configuration, id: id)
    }

    private struct Feedback: View {
        let configuration: ButtonStyle.Configuration
        let id: String?
        @Environment(\.isEnabled) var enabled
        @State private var hovered = false
        var body: some View {
            configuration.label
                .contentShape(Rectangle())
                .background {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.primary.opacity(enabled && hovered ? 0.08 : 0))
                        .allowsHitTesting(false)
                }
                .background(CursorArea(id: id, enabled: enabled).allowsHitTesting(false))
                .brightness(enabled && hovered ? 0.035 : 0)
                .opacity(enabled ? (configuration.isPressed ? 0.68 : 1) : 0.55)
                .onHover { hovered = $0 }
        }
    }
}

/// AppKit owns cursor lifetime, including removal of a hovered SwiftUI button.
struct CursorArea: NSViewRepresentable {
    var id: String? = nil
    var enabled = true
    final class Area: NSView {
        var hand = true
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func resetCursorRects() {
            super.resetCursorRects()
            if hand { addCursorRect(visibleRect, cursor: .pointingHand) }
        }
    }
    func makeNSView(context: Context) -> Area { Area() }
    func updateNSView(_ view: Area, context: Context) {
        view.identifier = id.map(NSUserInterfaceItemIdentifier.init(rawValue:))
        if view.hand != enabled {
            view.hand = enabled
            view.window?.invalidateCursorRects(for: view)
        }
    }
}

/// The bookmark belongs to a history entry and survives replacement of its page.
@MainActor
final class PageBookmark {
    var offset: CGFloat = 0
}

struct HubPageScroll<Content: View>: View {
    let bookmark: PageBookmark
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollView {
            content().background(ScrollBookmarkView(bookmark: bookmark))
        }
        .id(ObjectIdentifier(bookmark))
    }
}

private struct ScrollBookmarkView: NSViewRepresentable {
    let bookmark: PageBookmark

    final class Marker: NSView {
        var bookmark: PageBookmark?
        private weak var clip: NSClipView?
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            clip = nil
            guard window != nil else { return }
            connect()
        }
        override func layout() {
            super.layout()
            connect()
        }
        private func connect() {
            guard clip == nil, window != nil, let clip = enclosingScrollView?.contentView,
                  let document = clip.documentView, document.bounds.height > 0, let bookmark else { return }
            self.clip = clip
            if bookmark.offset > 0 {
                let proposed = NSRect(origin: NSPoint(x: 0, y: bookmark.offset), size: clip.bounds.size)
                clip.scroll(to: clip.constrainBoundsRect(proposed).origin)
                enclosingScrollView?.reflectScrolledClipView(clip)
            }
            clip.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(self, selector: #selector(moved), name: NSView.boundsDidChangeNotification, object: clip)
        }
        @objc private func moved() {
            if let clip { bookmark?.offset = clip.bounds.minY }
        }
    }

    func makeNSView(context: Context) -> Marker {
        let marker = Marker()
        marker.bookmark = bookmark
        return marker
    }
    func updateNSView(_ view: Marker, context: Context) { view.bookmark = bookmark }
}

/// The primary action is a sibling of the detail button. Its anchor follows the
/// label's layout, including changes in language, font size and build progress.
struct CardActionAnchor: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

struct GameCardButtons<Content: View, ActionLabel: View>: View {
    let store: HubStoreViewModel
    let game: DiscoveredGame
    @ViewBuilder let content: () -> Content
    @ViewBuilder let actionLabel: () -> ActionLabel
    var body: some View {
        Button { store.openGameDetail(game.id) } label: {
            content().contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(HubButtonStyle(id: "card.detail.\(game.id)"))
        .accessibilityLabel("查看 \(game.title) 详情")
        .overlayPreferenceValue(CardActionAnchor.self) { anchor in
            if let anchor {
                GeometryReader { geometry in
                    let bounds = geometry[anchor]
                    Button { store.performPrimaryAction(for: game) } label: { actionLabel() }
                        .buttonStyle(HubButtonStyle(id: "card.action.\(game.id)"))
                        .accessibilityLabel(game.installState.primaryActionTitle)
                        .disabled(game.installState.isBuilding)
                        .position(x: bounds.midX, y: bounds.midY)
                }
            }
        }
    }
}
