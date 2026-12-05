import AppKit
import HoboRenderer
import WebKit

@MainActor
final class HoboWindowController: NSWindowController, NSWindowDelegate {
    private weak var gameView: OriginalGameView?

    init(resourceDirectory: () throws -> URL = { try OriginalResources.directory() }) {
        let stageSize = NSSize(width: 600, height: 450)
        let frame = NSRect(origin: .zero, size: stageSize)
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        super.init(window: window)

        window.title = "Hobo Brawl"
        window.contentAspectRatio = stageSize
        window.contentMinSize = stageSize
        window.backgroundColor = .black
        window.collectionBehavior = [.fullScreenPrimary, .managed]
        window.isReleasedWhenClosed = false
        window.delegate = self

        do {
            let resources = try resourceDirectory()
            let player = OriginalGameView(frame: frame, resources: resources)
            window.contentView = player
            gameView = player
            window.makeFirstResponder(player)
        } catch {
            let panel = NSView(frame: frame)
            let message = NSTextField(wrappingLabelWithString:
                "Unable to load Hobo\n\n" + error.localizedDescription
            )
            message.alignment = .center
            message.textColor = .white
            message.isSelectable = true
            message.translatesAutoresizingMaskIntoConstraints = false
            panel.addSubview(message)
            NSLayoutConstraint.activate([
                message.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 32),
                message.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -32),
                message.centerYAnchor.constraint(equalTo: panel.centerYAnchor)
            ])
            window.contentView = panel
        }
        window.center()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }

    func shutdownCleanly() {
        guard let player = gameView else { return }
        player.stopLoading()
        window?.contentView = nil
        gameView = nil
    }

    func windowWillClose(_ notification: Notification) {
        shutdownCleanly()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        if let player = gameView {
            window?.makeFirstResponder(player)
        }
    }

    @objc func handleTogglePause(_ sender: Any?) {
        gameView?.evaluateJavaScript("void window.hoboHost?.key('p')", completionHandler: nil)
    }

    @objc func handleToggleQuality(_ sender: Any?) {
        gameView?.evaluateJavaScript("void window.hoboHost?.key('q')", completionHandler: nil)
    }

    @objc func handleToggleMute(_ sender: Any?) {
        gameView?.evaluateJavaScript("void window.hoboHost?.mute()", completionHandler: nil)
    }

    @objc func handleReturnToTitle(_ sender: Any?) {
        gameView?.evaluateJavaScript("void window.hoboHost?.restart()", completionHandler: nil)
    }
}
