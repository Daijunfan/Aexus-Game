import AppKit
import GameController
import MarioCore

enum AppShortcutCommand: Sendable, Equatable {
    case toggleCleanPause
    case togglePauseMenu
    case quickSave
    case quickLoad
    case toggleMute
    case toggleCRTScanlines
    case toggleClassicCamera
    case toggleGhostShadow
    case restartLevel
    case returnToTitle
    case menuUp
    case menuDown
    case menuLeft
    case menuRight
    case menuConfirm
    case menuBack
}

@MainActor
final class InputAndGamepadManager {
    private var heldKeyCodes: Set<UInt16> = []
    private var latchedKeyCodesThisTick: Set<UInt16> = []
    private var horizontalKeyStack: [UInt16] = []
    private var verticalKeyStack: [UInt16] = []
    private var latchedHorizontalDir: FacingDirection?
    private var latchedVerticalUp: Bool?
    private var shiftModifierHeld: Bool = false
    private var pendingCommands: [AppShortcutCommand] = []

    private var previousGamepadButtons: InputButtons = []
    private var previousGamepadMenuPressed: Bool = false
    private var previousGamepadStartPressed: Bool = false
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
        latchedKeyCodesThisTick.removeAll()
        horizontalKeyStack.removeAll()
        verticalKeyStack.removeAll()
        latchedHorizontalDir = nil
        latchedVerticalUp = nil
        shiftModifierHeld = false
        previousGamepadButtons = []
        previousGamepadMenuPressed = false
        previousGamepadStartPressed = false
        previousGamepadConfirmPressed = false
        previousGamepadCancelPressed = false
    }

    func enqueueCommand(_ command: AppShortcutCommand) {
        pendingCommands.append(command)
    }

    @discardableResult
    func handleKeyDown(
        _ event: NSEvent,
        sceneMode: GameSceneMode,
        pauseMenuOpen: Bool = false
    ) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        if modifiers.contains(.command) {
            guard !event.isARepeat else { return true }
            switch event.keyCode {
            case 46: // Command + M
                pendingCommands.append(.toggleMute)
                return true
            case 17: // Command + T or Shift + Command + T
                if modifiers.contains(.shift) {
                    pendingCommands.append(.returnToTitle)
                } else {
                    pendingCommands.append(.toggleCRTScanlines)
                }
                return true
            case 40: // Command + K
                pendingCommands.append(.toggleClassicCamera)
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

        // Function hotkeys (non-repeating edge triggers)
        switch keyCode {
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

        if sceneMode == .paused {
            switch keyCode {
            case 53, 35: // Esc or P -> resume gameplay directly
                if !event.isARepeat {
                    pendingCommands.append(.toggleCleanPause)
                }
                return true

            case 126, 13: // Up / W
                if pauseMenuOpen {
                    pendingCommands.append(.menuUp)
                } else if !event.isARepeat {
                    pendingCommands.append(.togglePauseMenu)
                }
                return true

            case 125, 1: // Down / S
                if pauseMenuOpen {
                    pendingCommands.append(.menuDown)
                } else if !event.isARepeat {
                    pendingCommands.append(.togglePauseMenu)
                }
                return true

            case 123, 0: // Left / A
                if pauseMenuOpen {
                    pendingCommands.append(.menuLeft)
                }
                return true

            case 124, 2: // Right / D
                if pauseMenuOpen {
                    pendingCommands.append(.menuRight)
                }
                return true

            case 36, 76: // Return / Enter (NES Start)
                if !event.isARepeat {
                    pendingCommands.append(pauseMenuOpen ? .menuConfirm : .toggleCleanPause)
                }
                return true

            case 49, 6, 40, 8: // Space / Z / K / C
                if !event.isARepeat {
                    pendingCommands.append(pauseMenuOpen ? .menuConfirm : .toggleCleanPause)
                }
                return true

            case 48: // Tab (NES Select -> toggle retro options overlay while paused)
                if !event.isARepeat {
                    pendingCommands.append(.togglePauseMenu)
                }
                return true

            case 51, 7, 38: // Backspace / X / J -> dismiss options overlay or resume
                if !event.isARepeat {
                    pendingCommands.append(pauseMenuOpen ? .menuBack : .toggleCleanPause)
                }
                return true

            default:
                return true
            }
        }

        // Active gameplay / non-paused states
        switch keyCode {
        case 53: // Esc -> open retro options pause menu during active play
            if !event.isARepeat && (sceneMode == .playing || sceneMode == .vineClimbing) {
                pendingCommands.append(.togglePauseMenu)
            }
            return true

        case 35: // P -> classic 1985 unobstructed freeze pause
            if !event.isARepeat && (sceneMode == .playing || sceneMode == .vineClimbing) {
                pendingCommands.append(.toggleCleanPause)
            }
            return true

        case 36, 76: // Return / Enter -> NES Start (pauses active play; starts/skips on Title/GameOver/Ending)
            if sceneMode == .playing || sceneMode == .vineClimbing {
                if !event.isARepeat {
                    pendingCommands.append(.toggleCleanPause)
                }
                return true
            }

        default:
            break
        }

        if Self.isGameplayKeyCode(keyCode) {
            recordKeyPress(keyCode, isRepeat: event.isARepeat)
            return true
        }
        return false
    }

    @discardableResult
    func handleKeyUp(_ event: NSEvent) -> Bool {
        let keyCode = event.keyCode
        let removed = (heldKeyCodes.remove(keyCode) != nil)
        horizontalKeyStack.removeAll { $0 == keyCode }
        verticalKeyStack.removeAll { $0 == keyCode }
        return removed || Self.isGameplayKeyCode(keyCode)
    }

    func handleFlagsChanged(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if modifiers.contains(.command) || modifiers.contains(.control) || modifiers.contains(.option) {
            shiftModifierHeld = false
        } else {
            shiftModifierHeld = modifiers.contains(.shift)
        }
    }

    func pollFrameInput(
        sceneMode: GameSceneMode,
        pauseMenuOpen: Bool = false
    ) -> (buttons: InputButtons, commands: [AppShortcutCommand]) {
        let isPaused = (sceneMode == .paused)
        var buttons = keyboardButtons()
        let gamepadButtons = pollGamepads(sceneMode: sceneMode, pauseMenuOpen: pauseMenuOpen)
        buttons.formUnion(gamepadButtons)

        // Final safety SOCD guard if keyboard + gamepad oppose simultaneously
        if buttons.contains(.left) && buttons.contains(.right) {
            if let lastDir = currentKeyboardHorizontalDirection() {
                buttons.remove(lastDir == .left ? .right : .left)
            } else {
                buttons.remove([.left, .right])
            }
        }
        if buttons.contains(.up) && buttons.contains(.down) {
            buttons.remove([.up, .down])
        }

        // Clear sub-frame edge latches now that at least 1 deterministic 60Hz tick observed them
        latchedKeyCodesThisTick.removeAll(keepingCapacity: true)
        latchedHorizontalDir = nil
        latchedVerticalUp = nil

        let commands: [AppShortcutCommand]
        if pendingCommands.isEmpty {
            commands = []
        } else {
            commands = pendingCommands
            pendingCommands.removeAll(keepingCapacity: true)
        }

        return (isPaused ? [] : buttons, commands)
    }

    private func recordKeyPress(_ keyCode: UInt16, isRepeat: Bool) {
        heldKeyCodes.insert(keyCode)
        if !isRepeat {
            latchedKeyCodesThisTick.insert(keyCode)
        }

        if Self.isLeftKey(keyCode) || Self.isRightKey(keyCode) {
            if !isRepeat || !horizontalKeyStack.contains(keyCode) {
                horizontalKeyStack.removeAll { $0 == keyCode }
                horizontalKeyStack.append(keyCode)
                if !isRepeat {
                    latchedHorizontalDir = Self.isLeftKey(keyCode) ? .left : .right
                }
            }
        } else if Self.isUpKey(keyCode) || Self.isDownKey(keyCode) {
            if !isRepeat || !verticalKeyStack.contains(keyCode) {
                verticalKeyStack.removeAll { $0 == keyCode }
                verticalKeyStack.append(keyCode)
                if !isRepeat {
                    latchedVerticalUp = Self.isUpKey(keyCode)
                }
            }
        }
    }

    private func currentKeyboardHorizontalDirection() -> FacingDirection? {
        if let lastKey = horizontalKeyStack.last {
            return Self.isLeftKey(lastKey) ? .left : .right
        }
        return latchedHorizontalDir
    }

    private func keyboardButtons() -> InputButtons {
        var out: InputButtons = []
        let activeKeys = heldKeyCodes.union(latchedKeyCodesThisTick)

        // Last-Input-Wins horizontal SOCD (instant turnaround/skid without dead neutral frames)
        if let horiz = currentKeyboardHorizontalDirection() {
            out.insert(horiz == .left ? .left : .right)
        }

        // Last-Input-Wins vertical SOCD
        if let lastVertKey = verticalKeyStack.last {
            out.insert(Self.isUpKey(lastVertKey) ? .up : .down)
        } else if let latchedUp = latchedVerticalUp {
            out.insert(latchedUp ? .up : .down)
        }

        // NES A (Jump / Swim): Space (49), Z (6), K (40), C (8)
        if activeKeys.contains(49) || activeKeys.contains(6) || activeKeys.contains(40) || activeKeys.contains(8) {
            out.insert(.jump)
        }

        // NES B (Sprint / Fireball): Shift, X (7), J (38)
        if shiftModifierHeld || activeKeys.contains(56) || activeKeys.contains(60)
            || activeKeys.contains(7) || activeKeys.contains(38) {
            out.insert(.run)
        }

        // NES Start: Return (36), Keypad Enter (76)
        if activeKeys.contains(36) || activeKeys.contains(76) {
            out.insert(.start)
        }

        // NES Select: Tab (48)
        if activeKeys.contains(48) {
            out.insert(.select)
        }

        return out
    }

    private func pollGamepads(sceneMode: GameSceneMode, pauseMenuOpen: Bool) -> InputButtons {
        guard gamepadMonitoringEnabled else { return [] }
        let controllers = GCController.controllers()
        guard !controllers.isEmpty else {
            previousGamepadButtons = []
            previousGamepadMenuPressed = false
            previousGamepadStartPressed = false
            previousGamepadConfirmPressed = false
            previousGamepadCancelPressed = false
            return []
        }

        var combined: InputButtons = []
        var menuPressed = false
        var startPressed = false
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
                    startPressed = true
                    if sceneMode == .titleScreen {
                        combined.insert(.select)
                    } else if sceneMode != .playing && sceneMode != .vineClimbing && sceneMode != .paused {
                        combined.insert(.start)
                    }
                }
                if pad.buttonMenu.isPressed {
                    menuPressed = true
                    if sceneMode == .titleScreen || sceneMode == .gameOver || sceneMode == .princessEnding {
                        combined.insert(.start)
                    }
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
                    if sceneMode == .titleScreen {
                        combined.insert(.start)
                    }
                }
            }
        }

        let isPaused = (sceneMode == .paused)
        if !isPaused && (sceneMode == .playing || sceneMode == .vineClimbing) {
            if menuPressed && !previousGamepadMenuPressed {
                pendingCommands.append(.togglePauseMenu)
            } else if startPressed && !previousGamepadStartPressed {
                pendingCommands.append(.toggleCleanPause)
            }
        } else if isPaused {
            if menuPressed && !previousGamepadMenuPressed {
                pendingCommands.append(.toggleCleanPause)
            } else if startPressed && !previousGamepadStartPressed {
                pendingCommands.append(pauseMenuOpen ? .menuConfirm : .toggleCleanPause)
            } else if pauseMenuOpen {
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
                    pendingCommands.append(.menuBack)
                }
            } else if (confirmPressed && !previousGamepadConfirmPressed)
                        || (cancelPressed && !previousGamepadCancelPressed) {
                pendingCommands.append(.toggleCleanPause)
            }
        }

        previousGamepadButtons = combined
        previousGamepadMenuPressed = menuPressed
        previousGamepadStartPressed = startPressed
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

    @inline(__always)
    private static func isLeftKey(_ keyCode: UInt16) -> Bool {
        keyCode == 123 || keyCode == 0
    }

    @inline(__always)
    private static func isRightKey(_ keyCode: UInt16) -> Bool {
        keyCode == 124 || keyCode == 2
    }

    @inline(__always)
    private static func isUpKey(_ keyCode: UInt16) -> Bool {
        keyCode == 126 || keyCode == 13
    }

    @inline(__always)
    private static func isDownKey(_ keyCode: UInt16) -> Bool {
        keyCode == 125 || keyCode == 1
    }

    private static func isGameplayKeyCode(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case 0, 1, 2, 13,        // A, S, D, W
             123, 124, 125, 126, // Arrow keys
             49, 6, 40, 8,       // Space, Z, K, C (Jump)
             7, 38, 56, 60,      // X, J, Shift (Run / Fireball)
             36, 76,             // Return / Enter (Start)
             48:                 // Tab (Select)
            return true
        default:
            return false
        }
    }
}
