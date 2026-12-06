import AppKit
import Darwin
import Foundation
import MarioCombatCore

enum AppCommand: Sendable {
    case play
    case selfTest
    case selfTestAll
    case renderLobby(URL, Int)
    case playerSnapshot(URL)
    case help
}

struct AppFailure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

struct AppLaunchOptions: Sendable {
    let editionID: String?
    let invincible: Bool
    let modeWasSpecified: Bool
    let muted: Bool
    let command: AppCommand

    init(arguments: [String]) throws {
        var edition: String?
        var useInvincible = false
        var hasMode = false
        var silence = false
        var scale = 2
        var selectedCommand: String?
        var destination: URL?
        var index = 1

        func selectCommand(_ value: String) throws {
            guard selectedCommand == nil || selectedCommand == value else {
                throw AppFailure("Choose one diagnostic command at a time.")
            }
            selectedCommand = value
        }

        func nextValue(for option: String) throws -> String {
            guard arguments.indices.contains(index + 1),
                  !arguments[index + 1].isEmpty,
                  !arguments[index + 1].hasPrefix("--") else {
                throw AppFailure("\(option) requires a value.")
            }
            index += 1
            return arguments[index]
        }

        while index < arguments.count {
            let argument = arguments[index]
            switch argument {
            case "--edition":
                edition = try nextValue(for: argument)
            case "--mode":
                let value = try nextValue(for: argument)
                guard ["original", "invincible", "god"].contains(value) else {
                    throw AppFailure("--mode requires original or invincible (god is an alias).")
                }
                useInvincible = value != "original"
                hasMode = true
            case "--invincible", "--god-mode":
                useInvincible = true
                hasMode = true
            case "--original":
                useInvincible = false
                hasMode = true
            case "--mute", "--silent":
                silence = true
            case "--lobby":
                edition = nil
            case "--self-test", "--self-test-all":
                try selectCommand(argument)
            case "--render-lobby", "--player-snapshot":
                try selectCommand(argument)
                destination = URL(fileURLWithPath: try nextValue(for: argument)).standardizedFileURL
            case "--scale":
                let value = try nextValue(for: argument)
                guard let parsed = Int(value), (1...4).contains(parsed) else {
                    throw AppFailure("--scale requires an integer from 1 through 4.")
                }
                scale = parsed
            case "--help", "-h":
                try selectCommand("--help")
            default:
                throw AppFailure("Unknown option: \(argument). Use --help for supported options.")
            }
            index += 1
        }

        editionID = edition
        invincible = useInvincible
        modeWasSpecified = hasMode
        muted = silence
        switch selectedCommand {
        case "--self-test": command = .selfTest
        case "--self-test-all": command = .selfTestAll
        case "--render-lobby":
            guard let destination else { throw AppFailure("--render-lobby requires an output path.") }
            command = .renderLobby(destination, scale)
        case "--player-snapshot":
            guard let destination else { throw AppFailure("--player-snapshot requires an output path.") }
            command = .playerSnapshot(destination)
        case "--help": command = .help
        default: command = .play
        }
    }

    static let usage = """
    Mario Combat — 马里奥战斗经典合集

    Open the native collection:
      MarioCombatApp
      MarioCombatApp --edition mario-combat --mode original
      MarioCombatApp --edition mario-combat-deluxe --mode invincible --mute

    Silent, offscreen diagnostics:
      MarioCombatApp --self-test [--edition <id>] [--mode original|invincible]
      MarioCombatApp --self-test-all
      MarioCombatApp --render-lobby <path.png> [--scale 2]
      MarioCombatApp --player-snapshot <path.png> [--edition <id>] [--mode <mode>]

    Options:
      --lobby                  Open the collection lobby.
      --mode original          Use the unmodified original game.
      --mode invincible        Use the documented invincibility variant.
      --mute                   Start muted.
      --help                   Show this help.

    Diagnostics never order an application window or play audible audio.
    A route self-test checks loading, metadata and rendered pixels; battle and
    invincibility behavior require the separate Manager verification.
    """
}

@main
@MainActor
struct MarioCombatApplicationMain {
    static func main() {
        do {
            let options = try AppLaunchOptions(arguments: CommandLine.arguments)
            switch options.command {
            case .help:
                print(AppLaunchOptions.usage)
            case .selfTest, .selfTestAll, .renderLobby, .playerSnapshot:
                setenv("MARIO_COMBAT_DIAGNOSTIC", "1", 1)
                setenv("MARIO_COMBAT_SILENT", "1", 1)
                setenv("MARIO_SILENT", "1", 1)
                let application = NSApplication.shared
                _ = application.setActivationPolicy(.prohibited)
                try AppDiagnostics.run(options: options)
            case .play:
                let application = NSApplication.shared
                _ = application.setActivationPolicy(.regular)
                let delegate = MarioAppDelegate(options: options)
                application.delegate = delegate
                withExtendedLifetime(delegate) { application.run() }
            }
        } catch {
            FileHandle.standardError.write(Data("Mario Combat: \(error.localizedDescription)\n".utf8))
            exit(EXIT_FAILURE)
        }
    }
}

@MainActor
final class MarioAppDelegate: NSObject, NSApplicationDelegate {
    private let options: AppLaunchOptions
    private var controller: MarioWindowController?
    private var pendingLaunch: (String, Bool?, Bool)?

    init(options: AppLaunchOptions) {
        self.options = options
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let controller = try MarioWindowController(options: options)
            self.controller = controller
            installMenu(controller: controller)
            if let pendingLaunch {
                try controller.play(id: pendingLaunch.0, invincible: pendingLaunch.1,
                                    forceMute: pendingLaunch.2)
                self.pendingLaunch = nil
            }
            controller.showWindow(nil)
            controller.window?.makeKeyAndOrderFront(nil)
            NSApp.activate()
        } catch {
            FileHandle.standardError.write(Data("Mario Combat: \(error.localizedDescription)\n".utf8))
            let alert = NSAlert()
            alert.messageText = "无法打开马里奥战斗"
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .critical
            alert.runModal()
            NSApp.terminate(nil)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard url.scheme == "mario-combat", url.host == "play",
                  url.user == nil, url.password == nil, url.port == nil,
                  let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { continue }
            let id = url.lastPathComponent
            guard !id.isEmpty, id != "play" else { continue }
            let mode = components.queryItems?.first { $0.name == "mode" }?.value
            guard mode == nil || ["original", "invincible", "god"].contains(mode!) else { continue }
            let invincible = mode.map { $0 != "original" }
            let muted = components.queryItems?.first { $0.name == "mute" }?.value == "1"
            if let controller {
                do {
                    try controller.play(id: id, invincible: invincible, forceMute: muted)
                    controller.showWindow(nil)
                    controller.window?.makeKeyAndOrderFront(nil)
                    NSApp.activate()
                } catch {
                    FileHandle.standardError.write(Data("Mario Combat URL: \(error.localizedDescription)\n".utf8))
                }
            } else {
                pendingLaunch = (id, invincible, muted)
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.shutdown()
    }

    private func installMenu(controller: MarioWindowController) {
        let main = NSMenu()
        let appItem = NSMenuItem()
        main.addItem(appItem)
        let appMenu = NSMenu(title: "马里奥战斗")
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "关于马里奥战斗",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                        keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏马里奥战斗", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "隐藏其他应用",
                                         action: #selector(NSApplication.hideOtherApplications(_:)),
                                         keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "显示全部", action: #selector(NSApplication.unhideAllApplications(_:)),
                        keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出马里奥战斗", action: #selector(NSApplication.terminate(_:)),
                        keyEquivalent: "q")

        let gameItem = NSMenuItem()
        main.addItem(gameItem)
        let gameMenu = NSMenu(title: "游戏")
        gameItem.submenu = gameMenu
        for (title, key, selector) in [
            ("版本大厅", "l", #selector(MarioWindowController.handleLobby(_:))),
            ("切换原版 / 无限生命", "g", #selector(MarioWindowController.handleMode(_:))),
            ("重新开始本作", "r", #selector(MarioWindowController.handleRestart(_:))),
            ("操作指南", "/", #selector(MarioWindowController.handleControls(_:)))
        ] {
            let item = gameMenu.addItem(withTitle: title, action: selector, keyEquivalent: key)
            item.target = controller
        }
        gameMenu.addItem(.separator())
        let muteItem = gameMenu.addItem(withTitle: "静音 / 恢复声音",
                                        action: #selector(MarioWindowController.handleMute(_:)),
                                        keyEquivalent: "m")
        muteItem.keyEquivalentModifierMask = [.command, .option]
        muteItem.target = controller

        let windowItem = NSMenuItem()
        main.addItem(windowItem)
        let windowMenu = NSMenu(title: "窗口")
        windowItem.submenu = windowMenu
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)),
                           keyEquivalent: "m")
        windowMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)),
                           keyEquivalent: "w")
        let fullscreen = windowMenu.addItem(withTitle: "进入 / 退出全屏",
                                            action: #selector(NSWindow.toggleFullScreen(_:)),
                                            keyEquivalent: "f")
        fullscreen.keyEquivalentModifierMask = [.command, .control]
        NSApp.mainMenu = main
        NSApp.windowsMenu = windowMenu
    }
}
