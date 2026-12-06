import AppKit
import GameController
import TempleCore

// M10 EXCLUSIVE FILE: InputController.swift
// Zero-ghosting concurrent dual-player keyboard (WASD + Arrow Keys) and dual GCController gamepad manager.
// Features:
// - Full 6+ key simultaneous dual-character concurrency with zero cross-character interference
// - Per-character Last-Input-Wins (2IP) SOCD resolution for instant crisp turnarounds without dead-stop stalls
// - Zero-allocation 2-tick (16.7ms @ 120Hz) micro-tap pulse latch so ultra-fast tap-jumps/nudges never drop between VSync frames
// - Clean separation between focus-loss full key clear vs. level-restart transient reset (holding movement keys across `R` instant retry works seamlessly)
// - Full 2D directional & Tab keyboard navigation across Title, Temple Map, Pause, Victory, and Game Over stone tablets

enum TempleAppCommand: Sendable, Equatable {
    case confirmOrPrimary
    case escapeOrBack
    case instantRestart
    case togglePause
    case toggleMusic
    case toggleSFX
    case toggleGhost
    case togglePracticeUnlock
    case navigateDirection(dx: Int, dy: Int)
    case cycleFocus(reverse: Bool)
}

@MainActor
final class TempleInputController {
    private var heldKeyCodes: Set<UInt16> = []
    private var pendingCommands: [TempleAppCommand] = []

    // Independent Last-Input-Wins (2IP) horizontal priority per character
    private var lastFireHorizKey: UInt16?
    private var lastWaterHorizKey: UInt16?

    // Zero-allocation 120Hz substep pulse latches (prevents same-frame keyDown+keyUp micro-tap drops)
    private var fireLeftPulseTicks: Int = 0
    private var fireRightPulseTicks: Int = 0
    private var fireJumpPulseTicks: Int = 0
    private var waterLeftPulseTicks: Int = 0
    private var waterRightPulseTicks: Int = 0
    private var waterJumpPulseTicks: Int = 0

    // Cached gamepad state sampled once per visual frame
    private var latestGamepadBits: PlayerInputBits = []

    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?
    private let gamepadMonitoringEnabled: Bool

    private var prevPadPausePressed: Bool = false
    private var prevPadRestartPressed: Bool = false
    private var prevPadConfirmPressed: Bool = false
    private var prevPadDpadNavX: Int = 0
    private var prevPadDpadNavY: Int = 0

    // macOS Hardware Virtual KeyCodes (ANSI/ISO layout-independent physical positions for WASD & Arrows)
    private static let keyA: UInt16 = 0
    private static let keyS: UInt16 = 1
    private static let keyD: UInt16 = 2
    private static let keyG: UInt16 = 5
    private static let keyW: UInt16 = 13
    private static let keyR: UInt16 = 15
    private static let keyP: UInt16 = 35
    private static let keyReturn: UInt16 = 36
    private static let keyK: UInt16 = 40
    private static let keyM: UInt16 = 46
    private static let keyTab: UInt16 = 48
    private static let keySpace: UInt16 = 49
    private static let keyEscape: UInt16 = 53
    private static let keyKeypadEnter: UInt16 = 76
    private static let keyLeftArrow: UInt16 = 123
    private static let keyRightArrow: UInt16 = 124
    private static let keyDownArrow: UInt16 = 125
    private static let keyUpArrow: UInt16 = 126

    init(enableGamepadMonitoring: Bool) {
        self.gamepadMonitoringEnabled = enableGamepadMonitoring
        heldKeyCodes.reserveCapacity(16)
        pendingCommands.reserveCapacity(8)

        guard enableGamepadMonitoring else { return }

        GCController.shouldMonitorBackgroundEvents = false
        assignPlayerIndices()

        connectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.assignPlayerIndices()
            }
        }

        disconnectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.assignPlayerIndices()
            }
        }
    }

    func shutdown() {
        if let connectObserver {
            NotificationCenter.default.removeObserver(connectObserver)
            self.connectObserver = nil
        }
        if let disconnectObserver {
            NotificationCenter.default.removeObserver(disconnectObserver)
            self.disconnectObserver = nil
        }
        clearHeldKeys()
        pendingCommands.removeAll()
    }

    /// Full reset on window focus loss, app deactivation, miniaturization, Command-chord, or returning to menus.
    func clearHeldKeys() {
        heldKeyCodes.removeAll(keepingCapacity: true)
        lastFireHorizKey = nil
        lastWaterHorizKey = nil
        clearPulses()
        latestGamepadBits = []
        prevPadPausePressed = false
        prevPadRestartPressed = false
        prevPadConfirmPressed = false
        prevPadDpadNavX = 0
        prevPadDpadNavY = 0
    }

    /// Lightweight reset across instant level retry (`R`) or unpausing:
    /// Preserves physically held directional keys so players holding Run across an instant retry move on frame 1!
    func resetTransientForLevelTransition() {
        clearPulses()
        pendingCommands.removeAll(keepingCapacity: true)

        // If Command modifier is currently down (e.g., Cmd+R menu shortcut), macOS may swallow keyUp for letter keys,
        // so clear held keys only when Command is active.
        let activeMods = NSEvent.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if activeMods.contains(.command) {
            heldKeyCodes.removeAll(keepingCapacity: true)
            lastFireHorizKey = nil
            lastWaterHorizKey = nil
        }
    }

    private func clearPulses() {
        fireLeftPulseTicks = 0
        fireRightPulseTicks = 0
        fireJumpPulseTicks = 0
        waterLeftPulseTicks = 0
        waterRightPulseTicks = 0
        waterJumpPulseTicks = 0
    }

    func enqueue(_ command: TempleAppCommand) {
        pendingCommands.append(command)
    }

    @discardableResult
    func handleKeyDown(_ event: NSEvent, screenMode: AppScreenMode) -> Bool {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        // Route Command-modified shortcuts cleanly without polluting gameplay movement keys
        if mods.contains(.command) {
            heldKeyCodes.removeAll(keepingCapacity: true)
            lastFireHorizKey = nil
            lastWaterHorizKey = nil
            clearPulses()
            guard !event.isARepeat else { return true }
            switch event.keyCode {
            case Self.keyR:
                pendingCommands.append(.instantRestart)
                return true
            case Self.keyM:
                pendingCommands.append(.toggleMusic)
                return true
            case Self.keyK:
                pendingCommands.append(.toggleSFX)
                return true
            case Self.keyG:
                pendingCommands.append(.toggleGhost)
                return true
            case Self.keyP:
                pendingCommands.append(.togglePause)
                return true
            default:
                return false
            }
        }

        let code = event.keyCode
        let isFreshPress = !event.isARepeat

        // Always track physical held state for all dual-player movement keys across every screen mode
        // so holding a direction right before retry/unpause carries seamlessly into gameplay.
        if Self.isContinuousGameplayKey(code) {
            heldKeyCodes.insert(code)
            if isFreshPress {
                switch code {
                case Self.keyLeftArrow:
                    lastFireHorizKey = Self.keyLeftArrow
                    if case .playing = screenMode {
                        fireLeftPulseTicks = 2
                        fireRightPulseTicks = 0
                    }
                case Self.keyRightArrow:
                    lastFireHorizKey = Self.keyRightArrow
                    if case .playing = screenMode {
                        fireRightPulseTicks = 2
                        fireLeftPulseTicks = 0
                    }
                case Self.keyUpArrow:
                    if case .playing = screenMode {
                        fireJumpPulseTicks = 2
                    }
                case Self.keyA:
                    lastWaterHorizKey = Self.keyA
                    if case .playing = screenMode {
                        waterLeftPulseTicks = 2
                        waterRightPulseTicks = 0
                    }
                case Self.keyD:
                    lastWaterHorizKey = Self.keyD
                    if case .playing = screenMode {
                        waterRightPulseTicks = 2
                        waterLeftPulseTicks = 0
                    }
                case Self.keyW:
                    if case .playing = screenMode {
                        waterJumpPulseTicks = 2
                    }
                default:
                    break
                }
            }
        }

        // Edge-triggered global/contextual commands
        if isFreshPress {
            switch code {
            case Self.keyEscape:
                pendingCommands.append(.escapeOrBack)
                return true
            case Self.keyR:
                pendingCommands.append(.instantRestart)
                return true
            case Self.keyReturn, Self.keyKeypadEnter, Self.keySpace:
                pendingCommands.append(.confirmOrPrimary)
                return true
            case Self.keyTab:
                pendingCommands.append(.cycleFocus(reverse: mods.contains(.shift)))
                return true
            case Self.keyM:
                pendingCommands.append(.toggleMusic)
                return true
            case Self.keyK:
                pendingCommands.append(.toggleSFX)
                return true
            case Self.keyP:
                switch screenMode {
                case .templeMap:
                    pendingCommands.append(.togglePracticeUnlock)
                case .playing, .paused:
                    pendingCommands.append(.togglePause)
                default:
                    break
                }
                return true
            case Self.keyG:
                switch screenMode {
                case .playing, .paused:
                    pendingCommands.append(.toggleGhost)
                default:
                    break
                }
                return true
            default:
                break
            }
        }

        // Directional keyboard navigation on non-playing screens (Title, Temple Map, Pause, Victory, Game Over)
        let allowRepeatNavigation: Bool
        if case .templeMap = screenMode {
            allowRepeatNavigation = true
        } else {
            allowRepeatNavigation = false
        }

        if case .playing = screenMode {
            return true
        }

        if isFreshPress || allowRepeatNavigation {
            switch code {
            case Self.keyLeftArrow, Self.keyA:
                pendingCommands.append(.navigateDirection(dx: -1, dy: 0))
                return true
            case Self.keyRightArrow, Self.keyD:
                pendingCommands.append(.navigateDirection(dx: 1, dy: 0))
                return true
            case Self.keyUpArrow, Self.keyW:
                pendingCommands.append(.navigateDirection(dx: 0, dy: 1))
                return true
            case Self.keyDownArrow, Self.keyS:
                pendingCommands.append(.navigateDirection(dx: 0, dy: -1))
                return true
            default:
                break
            }
        }

        return true
    }

    @discardableResult
    func handleKeyUp(_ event: NSEvent) -> Bool {
        let code = event.keyCode
        heldKeyCodes.remove(code)

        // Update Last-Input-Wins horizontal fallback cleanly when one of two held opposite keys is released
        if code == Self.keyLeftArrow && lastFireHorizKey == Self.keyLeftArrow {
            lastFireHorizKey = heldKeyCodes.contains(Self.keyRightArrow) ? Self.keyRightArrow : nil
        } else if code == Self.keyRightArrow && lastFireHorizKey == Self.keyRightArrow {
            lastFireHorizKey = heldKeyCodes.contains(Self.keyLeftArrow) ? Self.keyLeftArrow : nil
        } else if code == Self.keyA && lastWaterHorizKey == Self.keyA {
            lastWaterHorizKey = heldKeyCodes.contains(Self.keyD) ? Self.keyD : nil
        } else if code == Self.keyD && lastWaterHorizKey == Self.keyD {
            lastWaterHorizKey = heldKeyCodes.contains(Self.keyA) ? Self.keyA : nil
        }

        return true
    }

    func handleFlagsChanged(_ event: NSEvent) {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if mods.contains(.command) {
            // Release held movement keys if Command shortcut begins so characters never stick running
            heldKeyCodes.removeAll(keepingCapacity: true)
            lastFireHorizKey = nil
            lastWaterHorizKey = nil
            clearPulses()
        }
    }

    /// Called once per display frame before stepping physics to poll gamepads and drain discrete UI commands.
    func pollFrameCommands(screenMode: AppScreenMode) -> [TempleAppCommand] {
        latestGamepadBits = pollGamepads(screenMode: screenMode)

        if pendingCommands.isEmpty {
            return []
        }
        let drained = pendingCommands
        pendingCommands.removeAll(keepingCapacity: true)
        return drained
    }

    /// Sampled on each individual 120Hz physics substep so 2-tick micro-tap pulses are never lost or merged.
    func sampleGameplaySubstepBits(screenMode: AppScreenMode) -> PlayerInputBits {
        guard case .playing = screenMode else {
            clearPulses()
            return []
        }

        var bits = buildKeyboardSubstepBits()
        if !latestGamepadBits.isEmpty {
            bits = mergeGamepadBits(keyboardBits: bits, gamepadBits: latestGamepadBits)
        }
        return bits
    }

    /// Legacy single-call convenience wrapper (retains compatibility for any direct callers).
    func poll(screenMode: AppScreenMode) -> (inputBits: PlayerInputBits, commands: [TempleAppCommand]) {
        let cmds = pollFrameCommands(screenMode: screenMode)
        let bits = sampleGameplaySubstepBits(screenMode: screenMode)
        return (bits, cmds)
    }

    private func buildKeyboardSubstepBits() -> PlayerInputBits {
        var bits: PlayerInputBits = []

        // 1. Fireboy Horizontal (Arrow Left / Right with Last-Input-Wins 2IP SOCD + micro-tap pulse)
        let fLeftHeld = heldKeyCodes.contains(Self.keyLeftArrow) || (fireLeftPulseTicks > 0)
        let fRightHeld = heldKeyCodes.contains(Self.keyRightArrow) || (fireRightPulseTicks > 0)
        if fireLeftPulseTicks > 0 { fireLeftPulseTicks -= 1 }
        if fireRightPulseTicks > 0 { fireRightPulseTicks -= 1 }

        if fLeftHeld && fRightHeld {
            if lastFireHorizKey == Self.keyLeftArrow {
                bits.insert(.fireLeft)
            } else {
                bits.insert(.fireRight)
            }
        } else if fLeftHeld {
            bits.insert(.fireLeft)
        } else if fRightHeld {
            bits.insert(.fireRight)
        }

        if heldKeyCodes.contains(Self.keyUpArrow) || (fireJumpPulseTicks > 0) {
            bits.insert(.fireJump)
        }
        if fireJumpPulseTicks > 0 { fireJumpPulseTicks -= 1 }

        // 2. Watergirl Horizontal (A / D with Last-Input-Wins 2IP SOCD + micro-tap pulse)
        let wLeftHeld = heldKeyCodes.contains(Self.keyA) || (waterLeftPulseTicks > 0)
        let wRightHeld = heldKeyCodes.contains(Self.keyD) || (waterRightPulseTicks > 0)
        if waterLeftPulseTicks > 0 { waterLeftPulseTicks -= 1 }
        if waterRightPulseTicks > 0 { waterRightPulseTicks -= 1 }

        if wLeftHeld && wRightHeld {
            if lastWaterHorizKey == Self.keyA {
                bits.insert(.waterLeft)
            } else {
                bits.insert(.waterRight)
            }
        } else if wLeftHeld {
            bits.insert(.waterLeft)
        } else if wRightHeld {
            bits.insert(.waterRight)
        }

        if heldKeyCodes.contains(Self.keyW) || (waterJumpPulseTicks > 0) {
            bits.insert(.waterJump)
        }
        if waterJumpPulseTicks > 0 { waterJumpPulseTicks -= 1 }

        return bits
    }

    private func mergeGamepadBits(keyboardBits: PlayerInputBits, gamepadBits: PlayerInputBits) -> PlayerInputBits {
        var merged = keyboardBits

        // Gamepad overrides horizontal direction for a character only if keyboard isn't actively steering that character
        let kbFireSteer = keyboardBits.contains(.fireLeft) || keyboardBits.contains(.fireRight)
        if !kbFireSteer {
            if gamepadBits.contains(.fireLeft) && !gamepadBits.contains(.fireRight) {
                merged.insert(.fireLeft)
            } else if gamepadBits.contains(.fireRight) && !gamepadBits.contains(.fireLeft) {
                merged.insert(.fireRight)
            }
        }
        if gamepadBits.contains(.fireJump) {
            merged.insert(.fireJump)
        }

        let kbWaterSteer = keyboardBits.contains(.waterLeft) || keyboardBits.contains(.waterRight)
        if !kbWaterSteer {
            if gamepadBits.contains(.waterLeft) && !gamepadBits.contains(.waterRight) {
                merged.insert(.waterLeft)
            } else if gamepadBits.contains(.waterRight) && !gamepadBits.contains(.waterLeft) {
                merged.insert(.waterRight)
            }
        }
        if gamepadBits.contains(.waterJump) {
            merged.insert(.waterJump)
        }

        return merged
    }

    private func pollGamepads(screenMode: AppScreenMode) -> PlayerInputBits {
        guard gamepadMonitoringEnabled else { return [] }
        let controllers = GCController.controllers()
        guard !controllers.isEmpty else { return [] }

        var bits: PlayerInputBits = []
        var anyPause = false
        var anyRestart = false
        var anyConfirm = false
        var navX = 0
        var navY = 0

        if controllers.count >= 2 {
            // Dual-controller native co-op: Controller 0 = Fireboy, Controller 1 = Watergirl
            if let gp0 = controllers[0].extendedGamepad {
                let x = Double(gp0.leftThumbstick.xAxis.value)
                let dpadX = Double(gp0.dpad.xAxis.value)
                let horiz = abs(dpadX) > 0.25 ? dpadX : x
                if horiz < -0.28 { bits.insert(.fireLeft); navX = -1 }
                else if horiz > 0.28 { bits.insert(.fireRight); navX = 1 }

                let y = Double(gp0.leftThumbstick.yAxis.value)
                let dpadY = Double(gp0.dpad.yAxis.value)
                let vert = abs(dpadY) > 0.35 ? dpadY : y
                if vert > 0.48 { navY = 1 }
                else if vert < -0.48 { navY = -1 }

                if gp0.buttonA.isPressed || gp0.buttonB.isPressed || gp0.dpad.up.isPressed || gp0.leftThumbstick.yAxis.value > 0.58 {
                    bits.insert(.fireJump)
                }
                if gp0.buttonA.isPressed { anyConfirm = true }
                if gp0.buttonMenu.isPressed { anyPause = true }
                if gp0.buttonY.isPressed { anyRestart = true }
            }
            if let gp1 = controllers[1].extendedGamepad {
                let x = Double(gp1.leftThumbstick.xAxis.value)
                let dpadX = Double(gp1.dpad.xAxis.value)
                let horiz = abs(dpadX) > 0.25 ? dpadX : x
                if horiz < -0.28 { bits.insert(.waterLeft); if navX == 0 { navX = -1 } }
                else if horiz > 0.28 { bits.insert(.waterRight); if navX == 0 { navX = 1 } }

                let dpadY = Double(gp1.dpad.yAxis.value)
                if navY == 0 {
                    if dpadY > 0.45 { navY = 1 }
                    else if dpadY < -0.45 { navY = -1 }
                }

                if gp1.buttonA.isPressed || gp1.buttonB.isPressed || gp1.dpad.up.isPressed || gp1.leftThumbstick.yAxis.value > 0.58 {
                    bits.insert(.waterJump)
                }
                if gp1.buttonA.isPressed { anyConfirm = true }
                if gp1.buttonMenu.isPressed { anyPause = true }
                if gp1.buttonY.isPressed { anyRestart = true }
            }
        } else if let gp = controllers[0].extendedGamepad {
            // Single-controller split co-op fallback:
            // Left Stick + L1/L2 -> Watergirl; Right Stick / D-Pad + A/R1/R2 -> Fireboy
            let waterX = Double(gp.leftThumbstick.xAxis.value)
            if waterX < -0.28 { bits.insert(.waterLeft); navX = -1 }
            else if waterX > 0.28 { bits.insert(.waterRight); navX = 1 }
            if gp.leftShoulder.isPressed || gp.leftTrigger.isPressed || gp.leftThumbstick.yAxis.value > 0.62 {
                bits.insert(.waterJump)
            }

            let dpadX = Double(gp.dpad.xAxis.value)
            let rightX = Double(gp.rightThumbstick.xAxis.value)
            let fireX = abs(dpadX) > 0.25 ? dpadX : rightX
            if fireX < -0.28 { bits.insert(.fireLeft); navX = -1 }
            else if fireX > 0.28 { bits.insert(.fireRight); navX = 1 }

            let dpadY = Double(gp.dpad.yAxis.value)
            let leftY = Double(gp.leftThumbstick.yAxis.value)
            let vert = abs(dpadY) > 0.35 ? dpadY : leftY
            if vert > 0.48 { navY = 1 }
            else if vert < -0.48 { navY = -1 }

            if gp.buttonA.isPressed || gp.rightShoulder.isPressed || gp.rightTrigger.isPressed
                || gp.dpad.up.isPressed || gp.rightThumbstick.yAxis.value > 0.62 {
                bits.insert(.fireJump)
            }

            if gp.buttonA.isPressed { anyConfirm = true }
            if gp.buttonMenu.isPressed { anyPause = true }
            if gp.buttonY.isPressed { anyRestart = true }
        }

        if anyPause && !prevPadPausePressed {
            pendingCommands.append(.escapeOrBack)
        }
        prevPadPausePressed = anyPause

        if anyRestart && !prevPadRestartPressed {
            pendingCommands.append(.instantRestart)
        }
        prevPadRestartPressed = anyRestart

        if anyConfirm && !prevPadConfirmPressed {
            if case .playing = screenMode {
                // During active gameplay Button A is jump; only confirm on menus/tablets
            } else {
                pendingCommands.append(.confirmOrPrimary)
            }
        }
        prevPadConfirmPressed = anyConfirm

        if case .playing = screenMode {
            prevPadDpadNavX = 0
            prevPadDpadNavY = 0
        } else {
            if navX != 0 && prevPadDpadNavX == 0 {
                pendingCommands.append(.navigateDirection(dx: navX, dy: 0))
            }
            if navY != 0 && prevPadDpadNavY == 0 {
                pendingCommands.append(.navigateDirection(dx: 0, dy: navY))
            }
            prevPadDpadNavX = navX
            prevPadDpadNavY = navY
        }

        return bits
    }

    private func assignPlayerIndices() {
        let controllers = GCController.controllers()
        for (idx, controller) in controllers.enumerated() {
            if idx == 0 {
                controller.playerIndex = .index1
            } else if idx == 1 {
                controller.playerIndex = .index2
            }
        }
    }

    private static func isContinuousGameplayKey(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case keyLeftArrow, keyRightArrow, keyUpArrow, keyDownArrow,
             keyA, keyD, keyW, keyS:
            return true
        default:
            return false
        }
    }
}
