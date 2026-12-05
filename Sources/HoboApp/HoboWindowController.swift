import AppKit
import Foundation
import HoboAudio
import HoboCore
import HoboStorage
import HoboWorld

@MainActor
public final class HoboWindowController: NSWindowController, NSWindowDelegate {
    public let brawlView: MetalBrawlView
    private let audioEngine: HoboAudioEngine
    private let database: HoboDatabase?
    private var didShutdown: Bool = false

    public init(
        world: HoboCampaignCatalog,
        audioEngine: HoboAudioEngine,
        database: HoboDatabase?
    ) {
        self.audioEngine = audioEngine
        self.database = database

        let initialContentRect = NSRect(x: 0, y: 0, width: 960, height: 752)
        let view = MetalBrawlView(
            frame: initialContentRect,
            world: world,
            audioEngine: audioEngine,
            database: database
        )
        view.autoresizingMask = [.width, .height]
        self.brawlView = view

        let styleMask: NSWindow.StyleMask = [.titled, .closable, .miniaturizable, .resizable]
        let window = NSWindow(
            contentRect: initialContentRect,
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )
        window.title = "Hobo Brawl"
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = NSColor(calibratedRed: 0.08, green: 0.015, blue: 0.01, alpha: 1.0)
        window.contentAspectRatio = NSSize(
            width: HoboConstants.logicalWidth,
            height: HoboConstants.logicalHeight
        )
        window.contentMinSize = NSSize(
            width: HoboConstants.logicalWidth,
            height: HoboConstants.logicalHeight
        )
        window.collectionBehavior = [.fullScreenPrimary, .managed]
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.center()

        super.init(window: window)
        window.delegate = self
        window.makeFirstResponder(view)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    public func shutdownCleanly() {
        guard !didShutdown else { return }
        didShutdown = true
        brawlView.isPaused = true
        brawlView.flushProgressToDisk()
        audioEngine.stopAll()
    }

    public func windowWillClose(_ notification: Notification) {
        shutdownCleanly()
    }

    public func windowDidBecomeKey(_ notification: Notification) {
        window?.makeFirstResponder(brawlView)
    }

    // MARK: - Menu Actions

    @objc public func handleTogglePause(_ sender: Any?) {
        brawlView.togglePauseAction()
    }

    @objc public func handleToggleMute(_ sender: Any?) {
        brawlView.toggleMuteAction()
    }

    @objc public func handleToggleQuality(_ sender: Any?) {
        brawlView.toggleQualityAction()
    }

    @objc public func handleReturnToTitle(_ sender: Any?) {
        brawlView.returnToTitleAction()
    }
}
