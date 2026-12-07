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
    // Real-time Trainer & 32-Stage Select commands
    case returnToLobby
    case toggleFloatingTrainerWindow
    case toggleTrainerPanel
    case toggleStageSelectPanel
    case toggleInfiniteLives
    case toggleKeepBestPowerUp
    case toggleStarmanInvincible
    case toggleContinuousJump
    case toggleFreezeTimer
    case toggleHighJump
    case toggleSuperSpeed
    case fillMaxCoins
    case spawnStarman
    case spawnFireFlower
    case disableAllCheats
    case previousStage
    case nextStage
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

    /// Optional synchronized overlay state so keyboard/gamepad navigation works seamlessly
    /// even when MetalPixelView only forwards `(sceneMode, pauseMenuOpen)`.
    var activeOverlayMode: GameOverlayMode = .none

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
        pauseMenuOpen: Bool = false,
        overlayMode: GameOverlayMode? = nil
    ) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let keyCode = event.keyCode

        // 1. Command shortcuts (non-repeating edge triggers)
        if modifiers.contains(.command) {
            guard !event.isARepeat else { return true }
            switch keyCode {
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
            case 40: // Command + K (Floating Non-Freezing Trainer & Stage Window) / Shift + Command + K (Classic Camera Lock)
                if modifiers.contains(.shift) {
                    pendingCommands.append(.toggleClassicCamera)
                } else {
                    pendingCommands.append(.toggleFloatingTrainerWindow)
                }
                return true
            case 44: // Command + / (Floating Non-Freezing Trainer & Controls Window)
                pendingCommands.append(.toggleFloatingTrainerWindow)
                return true
            case 5: // Command + G (32-Stage Select Panel) / Shift + Command + G (Ghost Shadow)
                if modifiers.contains(.shift) {
                    pendingCommands.append(.toggleGhostShadow)
                } else {
                    pendingCommands.append(.toggleStageSelectPanel)
                }
                return true
            case 29, 82: // Command + 0 (Disable All Cheats); Shift + Command + 0 left to menu Reset Size
                if modifiers.contains(.shift) {
                    return false
                }
                pendingCommands.append(.disableAllCheats)
                return true
            case 33: // Command + [ (Previous Stage)
                pendingCommands.append(.previousStage)
                return true
            case 30: // Command + ] (Next Stage)
                pendingCommands.append(.nextStage)
                return true
            case 1: // Command + S
                pendingCommands.append(.quickSave)
                return true
            case 37: // Command + L (Return to Lobby) / Shift + Command + L (Quick Load)
                if modifiers.contains(.shift) {
                    pendingCommands.append(.quickLoad)
                } else {
                    pendingCommands.append(.returnToLobby)
                }
                return true
            case 15: // Command + R
                pendingCommands.append(.restartLevel)
                return true
            default:
                return false
            }
        }

        // 2. Option + 1..5 real-time cheat toggles (zero-restart hotkeys)
        if modifiers.contains(.option) && !modifiers.contains(.control) {
            switch keyCode {
            case 18, 83: // Option + 1 -> Infinite Lives
                if !event.isARepeat {
                    pendingCommands.append(.toggleInfiniteLives)
                }
                return true
            case 19, 84: // Option + 2 -> Keep Best Power-Up (Fire)
                if !event.isARepeat {
                    pendingCommands.append(.toggleKeepBestPowerUp)
                }
                return true
            case 20, 85: // Option + 3 -> Starman Invincible
                if !event.isARepeat {
                    pendingCommands.append(.toggleStarmanInvincible)
                }
                return true
            case 21, 86: // Option + 4 -> Continuous Multi-Jump
                if !event.isARepeat {
                    pendingCommands.append(.toggleContinuousJump)
                }
                return true
            case 23, 87: // Option + 5 -> Freeze Timer
                if !event.isARepeat {
                    pendingCommands.append(.toggleFreezeTimer)
                }
                return true
            case 22, 88: // Option + 6 -> High Jump
                if !event.isARepeat {
                    pendingCommands.append(.toggleHighJump)
                }
                return true
            case 26, 89: // Option + 7 -> Super Speed
                if !event.isARepeat {
                    pendingCommands.append(.toggleSuperSpeed)
                }
                return true
            case 28, 91: // Option + 8 -> Max Coins 99
                if !event.isARepeat {
                    pendingCommands.append(.fillMaxCoins)
                }
                return true
            case 25, 92: // Option + 9 -> Spawn Starman
                if !event.isARepeat {
                    pendingCommands.append(.spawnStarman)
                }
                return true
            case 29, 82: // Option + 0 -> Spawn Fire Flower
                if !event.isARepeat {
                    pendingCommands.append(.spawnFireFlower)
                }
                return true
            default:
                break
            }
        }

        // 3. Function hotkeys (F1..F9, non-repeating edge triggers, available in any state)
        if !modifiers.contains(.control) {
            switch keyCode {
            case 122: // F1 -> Infinite Lives
                if !event.isARepeat {
                    pendingCommands.append(.toggleInfiniteLives)
                }
                return true
            case 120: // F2 -> Keep Best Power-Up (Fire)
                if !event.isARepeat {
                    pendingCommands.append(.toggleKeepBestPowerUp)
                }
                return true
            case 99: // F3 -> Starman Invincible
                if !event.isARepeat {
                    pendingCommands.append(.toggleStarmanInvincible)
                }
                return true
            case 118: // F4 -> Continuous Multi-Jump
                if !event.isARepeat {
                    pendingCommands.append(.toggleContinuousJump)
                }
                return true
            case 96: // F5 -> Freeze Timer
                if !event.isARepeat {
                    pendingCommands.append(.toggleFreezeTimer)
                }
                return true
            case 97: // F6 -> Toggle Non-Freezing Floating Trainer & Stage Select Window
                if !event.isARepeat {
                    pendingCommands.append(.toggleFloatingTrainerWindow)
                }
                return true
            case 98: // F7 -> Toggle 32-Stage Select Panel
                if !event.isARepeat {
                    pendingCommands.append(.toggleStageSelectPanel)
                }
                return true
            case 100: // F8 -> Quick Load
                if !event.isARepeat {
                    pendingCommands.append(.quickLoad)
                }
                return true
            case 101: // F9 -> Quick Save
                if !event.isARepeat {
                    pendingCommands.append(.quickSave)
                }
                return true
            default:
                break
            }
        }

        let effectiveOverlay = resolveOverlayMode(pauseMenuOpen: pauseMenuOpen, explicitOverlay: overlayMode)
        let anyOverlayOpen = (effectiveOverlay != .none) || pauseMenuOpen

        // 4. Overlay navigation (Pause Menu / Trainer Panel / 32-Stage Select Panel)
        // Works seamlessly whether invoked from Title Screen, Active Gameplay, or Paused state.
        if anyOverlayOpen {
            switch keyCode {
            case 53: // Esc -> close current overlay / return
                if !event.isARepeat {
                    pendingCommands.append(.menuBack)
                }
                return true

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

            case 36, 76, 49, 6, 40, 8: // Return / Enter / Space / Z / K / C -> toggle / confirm
                if !event.isARepeat {
                    pendingCommands.append(.menuConfirm)
                }
                return true

            case 51, 7, 38: // Backspace / X / J -> back / close overlay
                if !event.isARepeat {
                    pendingCommands.append(.menuBack)
                }
                return true

            case 48: // Tab -> dismiss pause overlay when in pauseMenu; otherwise back
                if !event.isARepeat {
                    if effectiveOverlay == .pauseMenu && sceneMode == .paused {
                        pendingCommands.append(.togglePauseMenu)
                    } else {
                        pendingCommands.append(.menuBack)
                    }
                }
                return true

            case 35: // P -> resume if in pauseMenu during paused gameplay; ignored inside trainer/stage overlays
                if !event.isARepeat && effectiveOverlay == .pauseMenu && sceneMode == .paused {
                    pendingCommands.append(.toggleCleanPause)
                }
                return true

            default:
                return true
            }
        }

        // 5. Clean Paused state (no overlay panel open)
        if sceneMode == .paused {
            switch keyCode {
            case 53, 35: // Esc or P -> resume gameplay directly
                if !event.isARepeat {
                    pendingCommands.append(.toggleCleanPause)
                }
                return true

            case 126, 13, 125, 1: // Up / W / Down / S -> open retro options menu
                if !event.isARepeat {
                    pendingCommands.append(.togglePauseMenu)
                }
                return true

            case 123, 0, 124, 2: // Left / A / Right / D -> swallow while cleanly paused
                return true

            case 36, 76, 49, 6, 40, 8, 51, 7, 38: // Start / A / B -> resume gameplay
                if !event.isARepeat {
                    pendingCommands.append(.toggleCleanPause)
                }
                return true

            case 48: // Tab (NES Select -> toggle retro options overlay while paused)
                if !event.isARepeat {
                    pendingCommands.append(.togglePauseMenu)
                }
                return true

            default:
                return true
            }
        }

        // 6. Active gameplay / non-paused states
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
        pauseMenuOpen: Bool = false,
        overlayMode: GameOverlayMode? = nil
    ) -> (buttons: InputButtons, commands: [AppShortcutCommand]) {
        let effectiveOverlay = resolveOverlayMode(pauseMenuOpen: pauseMenuOpen, explicitOverlay: overlayMode)
        let anyOverlayOpen = (effectiveOverlay != .none) || pauseMenuOpen
        let suppressGameplayButtons = (sceneMode == .paused) || anyOverlayOpen

        var buttons = keyboardButtons()
        let gamepadButtons = pollGamepads(
            sceneMode: sceneMode,
            pauseMenuOpen: anyOverlayOpen,
            overlayMode: effectiveOverlay
        )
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

        return (suppressGameplayButtons ? [] : buttons, commands)
    }

    private func resolveOverlayMode(
        pauseMenuOpen: Bool,
        explicitOverlay: GameOverlayMode?
    ) -> GameOverlayMode {
        if let explicitOverlay {
            return explicitOverlay
        }
        if activeOverlayMode != .none {
            return activeOverlayMode
        }
        return pauseMenuOpen ? .pauseMenu : .none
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

    private func pollGamepads(
        sceneMode: GameSceneMode,
        pauseMenuOpen: Bool,
        overlayMode: GameOverlayMode
    ) -> InputButtons {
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

        let anyOverlayOpen = pauseMenuOpen || (overlayMode != .none)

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
                    if !anyOverlayOpen {
                        if sceneMode == .titleScreen {
                            combined.insert(.select)
                        } else if sceneMode != .playing && sceneMode != .vineClimbing && sceneMode != .paused {
                            combined.insert(.start)
                        }
                    }
                }
                if pad.buttonMenu.isPressed {
                    menuPressed = true
                    if !anyOverlayOpen && (sceneMode == .titleScreen || sceneMode == .gameOver || sceneMode == .princessEnding) {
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
                    if !anyOverlayOpen && sceneMode == .titleScreen {
                        combined.insert(.start)
                    }
                }
            }
        }

        let isPaused = (sceneMode == .paused)
        if anyOverlayOpen {
            if menuPressed && !previousGamepadMenuPressed {
                pendingCommands.append(.menuBack)
            } else if startPressed && !previousGamepadStartPressed {
                pendingCommands.append(.menuConfirm)
            } else {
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
            }
        } else if !isPaused && (sceneMode == .playing || sceneMode == .vineClimbing) {
            if menuPressed && !previousGamepadMenuPressed {
                pendingCommands.append(.togglePauseMenu)
            } else if startPressed && !previousGamepadStartPressed {
                pendingCommands.append(.toggleCleanPause)
            }
        } else if isPaused {
            if menuPressed && !previousGamepadMenuPressed {
                pendingCommands.append(.toggleCleanPause)
            } else if startPressed && !previousGamepadStartPressed {
                pendingCommands.append(.toggleCleanPause)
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
