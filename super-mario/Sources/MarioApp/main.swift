import AppKit
import Foundation
import MarioCore

@MainActor
private func parseLaunchAndRunHeadlessIfRequested() -> AppLaunchConfiguration {
    let args = Array(ProcessInfo.processInfo.arguments.dropFirst())

    if args.contains("--self-test") {
        let ok = GameApplicationController.runHeadlessSelfTest()
        if ok {
            print("APP_SELF_TEST_OK")
            fflush(stdout)
            exit(0)
        } else {
            fputs("APP_SELF_TEST_FAILED\n", stderr)
            exit(1)
        }
    }

    if args.contains("--self-test-combat-all") {
        do {
            try HeadlessAuditAndSnapshots.verifyCombatSWFHeadless(allRoutes: true)
            print("COMBAT_ALL_12_SWF_OK")
            fflush(stdout)
            exit(0)
        } catch {
            fputs("COMBAT_ALL_12_SWF_FAILED: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    var config = AppLaunchConfiguration()
    var renderAuditDir: String?
    var renderLobbyOut: String?
    var playerSnapshotOut: String?

    var i = 0
    while i < args.count {
        let arg = args[i]
        switch arg {
        case "--classic":
            config.startInClassic = true
        case "--trainer":
            config.startInClassic = true
            config.openClassicTrainerOnStart = true
        case "--mute":
            config.startMuted = true
        case "--stage":
            if i + 1 < args.count {
                i += 1
                config.initialClassicStage = LevelID(code: args[i])
                config.startInClassic = true
            }
        case "--edition":
            if i + 1 < args.count {
                i += 1
                config.initialCombatEditionID = args[i]
            }
        case "--mode":
            if i + 1 < args.count {
                i += 1
                let val = args[i].lowercased()
                config.initialCombatInvincible = (val == "invincible" || val == "god" || val == "cheat")
            }
        case "--render-ui-audit":
            if i + 1 < args.count {
                i += 1
                renderAuditDir = args[i]
            }
        case "--render-lobby":
            if i + 1 < args.count {
                i += 1
                renderLobbyOut = args[i]
            }
        case "--player-snapshot":
            if i + 1 < args.count {
                i += 1
                playerSnapshotOut = args[i]
            }
        default:
            break
        }
        i += 1
    }

    if let auditDir = renderAuditDir {
        do {
            let outURL = URL(fileURLWithPath: (auditDir as NSString).expandingTildeInPath)
            try HeadlessAuditAndSnapshots.renderFullUIAuditSuite(to: outURL)
            print("UI_AUDIT_RENDERED \(outURL.path)")
            fflush(stdout)
            exit(0)
        } catch {
            fputs("UI_AUDIT_FAILED: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    if let lobbyOut = renderLobbyOut {
        do {
            let outURL = URL(fileURLWithPath: (lobbyOut as NSString).expandingTildeInPath)
            try HeadlessAuditAndSnapshots.renderSingleLobbySnapshot(to: outURL, scale: 2)
            print("LOBBY_RENDERED \(outURL.path)")
            fflush(stdout)
            exit(0)
        } catch {
            fputs("LOBBY_RENDER_FAILED: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    if let snapOut = playerSnapshotOut {
        do {
            let outURL = URL(fileURLWithPath: (snapOut as NSString).expandingTildeInPath)
            let editionID = config.initialCombatEditionID ?? "mario-combat-deluxe"
            let inv = config.initialCombatInvincible ?? true
            try HeadlessAuditAndSnapshots.renderSingleCombatSnapshot(editionID: editionID, invincible: inv, to: outURL)
            print("PLAYER_SNAPSHOT_RENDERED \(outURL.path)")
            fflush(stdout)
            exit(0)
        } catch {
            fputs("PLAYER_SNAPSHOT_FAILED: \(error.localizedDescription)\n", stderr)
            exit(1)
        }
    }

    return config
}

let launchConfig = parseLaunchAndRunHeadlessIfRequested()
let app = NSApplication.shared
let controller = GameApplicationController(launchConfig: launchConfig)
app.delegate = controller
withExtendedLifetime(controller) {
    app.run()
}
