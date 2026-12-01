import AppKit
import GameController
import MarioCore

enum AppShortcutCommand: Sendable, Equatable {
    case togglePause
    case quickSave
    case quickLoad
    case toggleMute
    case toggleCRTScanlines
    case toggleGhostShadow
    case restartLevel
    case returnToTitle
    case menuUp
    case menuDown
    case menuLeft
    case menuRight
    case menuConfirm
}

@MainActor
final class InputAndGamepadManager {
    private var heldKeyCodes: Set<UInt16> = []
    private var shiftModifierHeld: Bool = false
    private var pendingCommands: [AppShortcutCommand] = []

    private var previousGamepadButtons: InputButtons = []
    private var previousGamepadMenuPressed: Bool = false
    private var previousGamepadConfirmPressed: Bool = false
    private var previousGamepadCancelPressed: Bool = false

    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?
    private let gamepadMonitoringEnabled: Bool

    init(enableGamepadMonitoring: Bool = true) {
        self.gamepadMonitoringEnabled = enableGamepadMonitoring
        guard enableGamepadMonitoring else { return }

        GCController.shouldMonitorBackgroundEvents = false
        configureConnectedControllers()

        connectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.configureConnectedControllers()
            }
        }

        disconnectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.configureConnectedControllers()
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
        clearHeldInputs()
        pendingCommands.removeAll()
    }

    func clearHeldInputs() {
        heldKeyCodes.removeAll()
        shiftModifierHeld = false
        previousGamepadButtons = []
        previousGamepadMenuPressed = false
        previousGamepadConfirmPressed = false
        previousGamepadCancelPressed = false
    }

    func enqueueCommand(_ command: AppShortcutCommand) {
        pendingCommands.append(command)
    }

    @discardableResult
    func handleKeyDown(_ event: NSEvent, isPaused: Bool) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if modifiers.contains(.command) {
            guard !event.isARepeat else { return false }
            switch event.keyCode {
            case 46: // Command + M
                pendingCommands.append(.toggleMute)
                return true
            case 17: // Command + T
                pendingCommands.append(.toggleCRTScanlines)
                return true
            case 5: // Command + G
                pendingCommands.append(.toggleGhostShadow)
                return true
            case 1: // Command + S
                pendingCommands.append(.quickSave)
                return true
            case 37: // Command + L
                pendingCommands.append(.quickLoad)
                return true
            case 15: // Command + R
                pendingCommands.append(.restartLevel)
                return true
            default:
                return false
            }
        }

        let keyCode = event.keyCode

        // Function & global game hotkeys (strictly non-repeating edge triggers)
        switch keyCode {
        case 53, 35: // Esc or P
            if !event.isARepeat {
                pendingCommands.append(.togglePause)
            }
            return true
        case 96: // F5 Quick Save
            if !event.isARepeat {
                pendingCommands.append(.quickSave)
            }
            return true
        case 100: // F8 Quick Load
            if !event.isARepeat {
                pendingCommands.append(.quickLoad)
            }
            return true
        default:
            break
        }

        if isPaused {
            switch keyCode {
            case 126, 13: // Up / W
                pendingCommands.append(.menuUp)
                return true
            case 125, 1: // Down / S
                pendingCommands.append(.menuDown)
                return true
            case 123, 0: // Left / A
                pendingCommands.append(.menuLeft)
                return true
            case 124, 2: // Right / D
                pendingCommands.append(.menuRight)
                return true
            case 36, 76, 49, 6, 40: // Return / Enter / Space / Z / K
                if !event.isARepeat {
                    pendingCommands.append(.menuConfirm)
                }
                return true
            default:
                return false
            }
        }

        if Self.isGameplayKeyCode(keyCode) {
            heldKeyCodes.insert(keyCode)
            return true
        }
        return false
    }

    @discardableResult
    func handleKeyUp(_ event: NSEvent) -> Bool {
        let keyCode = event.keyCode
        if heldKeyCodes.remove(keyCode) != nil {
            return true
        }
        return Self.isGameplayKeyCode(keyCode)
    }

    func handleFlagsChanged(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if modifiers.contains(.command) || modifiers.contains(.control) || modifiers.contains(.option) {
            shiftModifierHeld = false
        } else {
            shiftModifierHeld = modifiers.contains(.shift)
        }
    }

    func pollFrameInput(isPaused: Bool) -> (buttons: InputButtons, commands: [AppShortcutCommand]) {
        var buttons = keyboardButtons()
        let gamepadButtons = pollGamepads(isPaused: isPaused)
        buttons.formUnion(gamepadButtons)

        // Prevent simultaneous Left + Right SOCD conflict
        if buttons.contains(.left) && buttons.contains(.right) {
            buttons.remove([.left, .right])
        }
        if buttons.contains(.up) && buttons.contains(.down) {
            buttons.remove([.up, .down])
        }

        let commands: [AppShortcutCommand]
        if pendingCommands.isEmpty {
            commands = []
        } else {
            commands = pendingCommands
            pendingCommands.removeAll(keepingCapacity: true)
        }

        return (isPaused ? [] : buttons, commands)
    }

    private func keyboardButtons() -> InputButtons {
        var out: InputButtons = []

        if heldKeyCodes.contains(123) || heldKeyCodes.contains(0) {
            out.insert(.left)
        }
        if heldKeyCodes.contains(124) || heldKeyCodes.contains(2) {
            out.insert(.right)
        }
        if heldKeyCodes.contains(126) || heldKeyCodes.contains(13) {
            out.insert(.up)
        }
        if heldKeyCodes.contains(125) || heldKeyCodes.contains(1) {
            out.insert(.down)
        }
        if heldKeyCodes.contains(49) || heldKeyCodes.contains(6) || heldKeyCodes.contains(40) {
            out.insert(.jump)
        }
        if shiftModifierHeld || heldKeyCodes.contains(56) || heldKeyCodes.contains(60)
            || heldKeyCodes.contains(7) || heldKeyCodes.contains(38) {
            out.insert(.run)
        }
        if heldKeyCodes.contains(36) || heldKeyCodes.contains(76) {
            out.insert(.start)
        }
        if heldKeyCodes.contains(48) {
            out.insert(.select)
        }

        return out
    }

    private func pollGamepads(isPaused: Bool) -> InputButtons {
        guard gamepadMonitoringEnabled else { return [] }
        let controllers = GCController.controllers()
        guard !controllers.isEmpty else {
            previousGamepadButtons = []
            previousGamepadMenuPressed = false
            previousGamepadConfirmPressed = false
            previousGamepadCancelPressed = false
            return []
        }

        var combined: InputButtons = []
        var menuPressed = false
        var confirmPressed = false
        var cancelPressed = false

        for controller in controllers {
            if let pad = controller.extendedGamepad {
                let stickX = pad.leftThumbstick.xAxis.value
                let stickY = pad.leftThumbstick.yAxis.value

                if pad.dpad.left.isPressed || stickX < -0.35 {
                    combined.insert(.left)
                }
                if pad.dpad.right.isPressed || stickX > 0.35 {
                    combined.insert(.right)
                }
                if pad.dpad.up.isPressed || stickY > 0.45 {
                    combined.insert(.up)
                }
                if pad.dpad.down.isPressed || stickY < -0.45 {
                    combined.insert(.down)
                }

                // A or Right Shoulder -> NES A (Jump)
                if pad.buttonA.isPressed || pad.rightShoulder.isPressed {
                    combined.insert(.jump)
                    confirmPressed = true
                }
                // X / B / Y / Triggers -> NES B (Sprint / Fireball)
                if pad.buttonX.isPressed || pad.buttonB.isPressed || pad.buttonY.isPressed
                    || pad.leftTrigger.isPressed || pad.rightTrigger.isPressed {
                    combined.insert(.run)
                }
                if pad.buttonB.isPressed {
                    cancelPressed = true
                }
                if pad.buttonOptions?.isPressed == true {
                    combined.insert(.select)
                    combined.insert(.start)
                    confirmPressed = true
                }
                if pad.buttonMenu.isPressed {
                    menuPressed = true
                }
            } else if let micro = controller.microGamepad {
                if micro.dpad.left.isPressed { combined.insert(.left) }
                if micro.dpad.right.isPressed { combined.insert(.right) }
                if micro.dpad.up.isPressed { combined.insert(.up) }
                if micro.dpad.down.isPressed { combined.insert(.down) }
                if micro.buttonA.isPressed {
                    combined.insert(.jump)
                    confirmPressed = true
                }
                if micro.buttonX.isPressed {
                    combined.insert(.run)
                }
                if micro.buttonMenu.isPressed {
                    menuPressed = true
                }
            }
        }

        if menuPressed && !previousGamepadMenuPressed {
            pendingCommands.append(.togglePause)
        }

        if isPaused {
            if combined.contains(.up) && !previousGamepadButtons.contains(.up) {
                pendingCommands.append(.menuUp)
            }
            if combined.contains(.down) && !previousGamepadButtons.contains(.down) {
                pendingCommands.append(.menuDown)
            }
            if combined.contains(.left) && !previousGamepadButtons.contains(.left) {
                pendingCommands.append(.menuLeft)
            }
            if combined.contains(.right) && !previousGamepadButtons.contains(.right) {
                pendingCommands.append(.menuRight)
            }
            if confirmPressed && !previousGamepadConfirmPressed {
                pendingCommands.append(.menuConfirm)
            } else if cancelPressed && !previousGamepadCancelPressed {
                pendingCommands.append(.togglePause)
            }
        }

        previousGamepadButtons = combined
        previousGamepadMenuPressed = menuPressed
        previousGamepadConfirmPressed = confirmPressed
        previousGamepadCancelPressed = cancelPressed

        return combined
    }

    private func configureConnectedControllers() {
        for (idx, controller) in GCController.controllers().enumerated() {
            if let playerIdx = GCControllerPlayerIndex(rawValue: min(idx, 3)) {
                controller.playerIndex = playerIdx
            }
        }
    }

    private static func isGameplayKeyCode(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case 0, 1, 2, 13,       // A, S, D, W
             123, 124, 125, 126,// Arrow keys
             49, 6, 40,         // Space, Z, K (Jump)
             7, 38, 56, 60,     // X, J, Shift (Run / Fireball)
             36, 76,            // Return / Enter (Start)
             48:                // Tab (Select)
            return true
        default:
            return false
        }
    }
}
