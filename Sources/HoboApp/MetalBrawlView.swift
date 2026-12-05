import AppKit
import CoreGraphics
import Foundation
import GameController
import HoboAudio
import HoboCore
import HoboRenderer
import HoboStorage
import HoboWorld
import Metal
import MetalKit
import QuartzCore

private final class AlignedPixelBuffer {
    let pointer: UnsafeMutableRawPointer

    init(byteCount: Int) {
        let ptr = UnsafeMutableRawPointer.allocate(byteCount: byteCount, alignment: 64)
        ptr.initializeMemory(as: UInt8.self, repeating: 0, count: byteCount)
        self.pointer = ptr
    }

    deinit {
        pointer.deallocate()
    }
}

@MainActor
public final class MetalBrawlView: MTKView, MTKViewDelegate {
    private static let backingWidth = 1200
    private static let backingHeight = 940
    private static let bytesPerRow = backingWidth * 4

    private static let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct VertexOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex VertexOut hoboQuadVertex(
        uint vid [[vertex_id]],
        constant float2 &viewportScale [[buffer(0)]]
    ) {
        const float2 pos[4] = {
            float2(-1.0,  1.0),
            float2( 1.0,  1.0),
            float2(-1.0, -1.0),
            float2( 1.0, -1.0)
        };
        const float2 uvs[4] = {
            float2(0.0, 0.0),
            float2(1.0, 0.0),
            float2(0.0, 1.0),
            float2(1.0, 1.0)
        };
        VertexOut out;
        out.position = float4(pos[vid] * viewportScale, 0.0, 1.0);
        out.uv = uvs[vid];
        return out;
    }

    fragment float4 hoboQuadFragment(
        VertexOut in [[stage_in]],
        texture2d<float> canvasTex [[texture(0)]]
    ) {
        constexpr sampler linearSampler(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        return canvasTex.sample(linearSampler, in.uv);
    }
    """

    public let worldCatalog: HoboCampaignCatalog
    public private(set) var gameState: HoboGameState
    private let audioEngine: HoboAudioEngine
    private let database: HoboDatabase?
    private var savedProgress: HoboSavedProgress
    private var cachedHighScores: [HoboHighScoreEntry] = []

    // Metal resources
    private var commandQueue: MTLCommandQueue?
    private var pipelineState: MTLRenderPipelineState?
    private var canvasTexture: MTLTexture?

    // Persistent @2x Retina (1200x940) BGRA backing store
    private let bitmapBuffer: AlignedPixelBuffer
    private let backingContext: CGContext

    // Fixed-timestep 120Hz clock
    private var lastFrameTimestamp: CFTimeInterval = 0
    private var timeAccumulator: Double = 0

    // Keyboard & mouse state
    private var heldKeyCodes: Set<UInt16> = []
    private var shiftModifierHeld: Bool = false
    private var pendingTapLeft: Bool = false
    private var pendingTapRight: Bool = false
    private var pendingPunch: Bool = false
    private var pendingKick: Bool = false
    private var pendingPause: Bool = false
    private var pendingQuality: Bool = false
    private var pendingMute: Bool = false
    private var pendingConfirm: Bool = false
    private var pendingSkip: Bool = false
    private var pendingTypedChars: String = ""
    private var pendingBackspace: Bool = false
    private var pendingMouseClick: CGPoint?
    private var currentMouseHover: CGPoint?
    private var trackingAreaRef: NSTrackingArea?

    // GameController edge tracking
    private var prevPadLeft: Bool = false
    private var prevPadRight: Bool = false
    private var prevPadPunch: Bool = false
    private var prevPadKick: Bool = false
    private var prevPadConfirm: Bool = false
    private var prevPadPause: Bool = false
    private var prevPadOptions: Bool = false
    private var prevPadR1Mute: Bool = false

    // Persistence edge tracking
    private var previousScreenMode: HoboScreenMode = .title
    private var lastRecordedScoreScreen: HoboScreenMode?
    private var lastPersistedKills: Int = 0
    private var lastSyncedMusicTrack: HoboMusicTrack? = nil
    private var musicInitialized: Bool = false

    public init(
        frame frameRect: NSRect,
        world: HoboCampaignCatalog,
        audioEngine: HoboAudioEngine,
        database: HoboDatabase?
    ) {
        self.worldCatalog = world
        self.audioEngine = audioEngine
        self.database = database

        let loadedProgress = (try? database?.loadProgress()) ?? HoboSavedProgress()
        self.savedProgress = loadedProgress
        self.cachedHighScores = (try? database?.topHighScores(limit: 10)) ?? []

        var initial = HoboGameState(
            screenMode: .title,
            difficulty: loadedProgress.preferredDifficulty,
            sectionIndex: 0
        )
        initial.unlockedCombos = loadedProgress.unlockedCombos
        self.gameState = initial

        let totalBytes = Self.bytesPerRow * Self.backingHeight
        let alignedBuffer = AlignedPixelBuffer(byteCount: totalBytes)
        self.bitmapBuffer = alignedBuffer

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageByteOrderInfo.order32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let ctx = CGContext(
            data: alignedBuffer.pointer,
            width: Self.backingWidth,
            height: Self.backingHeight,
            bitsPerComponent: 8,
            bytesPerRow: Self.bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            fatalError("Unable to initialize 1200x940 BGRA CGContext for Hobo Brawl")
        }
        self.backingContext = ctx

        let mtlDevice = MTLCreateSystemDefaultDevice()
        super.init(frame: frameRect, device: mtlDevice)

        self.wantsLayer = true
        if let metalLayer = self.layer as? CAMetalLayer {
            metalLayer.colorspace = colorSpace
            metalLayer.magnificationFilter = .linear
            metalLayer.minificationFilter = .linear
        }

        self.colorPixelFormat = .bgra8Unorm
        self.clearColor = MTLClearColor(red: 0.08, green: 0.015, blue: 0.01, alpha: 1.0)
        self.framebufferOnly = true
        self.preferredFramesPerSecond = 120
        self.isPaused = false
        self.enableSetNeedsDisplay = false
        self.delegate = self

        configureMetalPipeline(device: mtlDevice)
        syncMusicAndMute()
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    public override var acceptsFirstResponder: Bool {
        true
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
        lastFrameTimestamp = CACurrentMediaTime()
    }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingAreaRef {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    // MARK: - Menu & Toolbar Actions

    public func toggleMuteAction() {
        pendingMute = true
    }

    public func togglePauseAction() {
        pendingPause = true
    }

    public func toggleQualityAction() {
        pendingQuality = true
    }

    public func returnToTitleAction() {
        flushProgressToDisk()
        var reset = HoboGameState(
            screenMode: .title,
            difficulty: gameState.difficulty,
            sectionIndex: 0
        )
        reset.isMuted = gameState.isMuted
        reset.highQualityVector = gameState.highQualityVector
        reset.unlockedCombos = savedProgress.unlockedCombos
        gameState = reset
        previousScreenMode = .title
        lastRecordedScoreScreen = nil
        syncMusicAndMute()
    }

    public func flushProgressToDisk() {
        guard let database else { return }
        if !gameState.allCombosCheatActive {
            savedProgress.unlockedCombos.formUnion(gameState.unlockedCombos)
        }
        if let pw = gameState.unlockedCheckpointPassword, !pw.isEmpty {
            savedProgress.unlockedPasswords.insert(pw.uppercased())
        }
        if gameState.sectionIndex > savedProgress.highestSectionReached {
            savedProgress.highestSectionReached = gameState.sectionIndex
        }
        savedProgress.preferredDifficulty = gameState.difficulty

        let deltaKills = max(0, gameState.totalKills - lastPersistedKills)
        if deltaKills > 0 {
            savedProgress.totalKills += deltaKills
            lastPersistedKills = gameState.totalKills
        }

        if gameState.screenMode == .congratsSuperhobo || gameState.screenMode == .endingCutscene {
            if !savedProgress.superhoboUnlocked {
                savedProgress.superhoboUnlocked = true
                savedProgress.unlockedCombos = Set(HoboComboID.allCases)
                savedProgress.unlockedPasswords.formUnion(["HOTDOGS", "PARKLIFE", "PUSSYCAT", "SUPERHOBO", "SUPERDOGS", "SUPERPARK"])
            }
        }

        try? database.saveProgress(savedProgress)
    }

    // MARK: - Metal Setup & 120Hz Render Loop

    private func configureMetalPipeline(device: MTLDevice?) {
        guard let device else { return }
        self.commandQueue = device.makeCommandQueue()

        let texDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: Self.backingWidth,
            height: Self.backingHeight,
            mipmapped: false
        )
        texDesc.usage = [.shaderRead]
        texDesc.storageMode = .shared
        self.canvasTexture = device.makeTexture(descriptor: texDesc)

        do {
            let library = try device.makeLibrary(source: Self.shaderSource, options: nil)
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = library.makeFunction(name: "hoboQuadVertex")
            desc.fragmentFunction = library.makeFunction(name: "hoboQuadFragment")
            desc.colorAttachments[0].pixelFormat = self.colorPixelFormat
            self.pipelineState = try device.makeRenderPipelineState(descriptor: desc)
        } catch {
            self.pipelineState = nil
        }
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        // Aspect-fit scaling is computed dynamically per frame in draw(in:).
    }

    public func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let rawDelta: Double
        if lastFrameTimestamp <= 0 {
            rawDelta = HoboConstants.fixedDeltaTime
        } else {
            rawDelta = min(0.05, max(0.0, now - lastFrameTimestamp))
        }
        lastFrameTimestamp = now
        timeAccumulator += rawDelta

        var subSteps = 0
        let maxSubSteps = 6
        while timeAccumulator >= HoboConstants.fixedDeltaTime && subSteps < maxSubSteps {
            let inputFrame = buildNextInputFrame(consumeEdges: subSteps == 0)
            if gameState.totalKills < lastPersistedKills {
                lastPersistedKills = gameState.totalKills
            }

            let prevUnlockedCount = gameState.unlockedCombos.count
            let prevCheckpointPW = gameState.unlockedCheckpointPassword

            let events = HoboCombatEngine.step(
                state: &gameState,
                input: inputFrame,
                world: worldCatalog,
                dt: HoboConstants.fixedDeltaTime
            )

            for ev in events {
                audioEngine.trigger(ev)
            }

            handlePostStepPersistence(
                prevUnlockedCount: prevUnlockedCount,
                prevCheckpointPW: prevCheckpointPW
            )

            timeAccumulator -= HoboConstants.fixedDeltaTime
            subSteps += 1
        }

        if subSteps == 0 {
            // Even on ultra-fast refresh intervals (<8.33ms), keep hover responsive
            gameState.hoveredRect = resolveHoveredButtonRect(at: currentMouseHover, mode: gameState.screenMode)
        } else if gameState.hoveredRect == nil, let hover = currentMouseHover {
            gameState.hoveredRect = resolveHoveredButtonRect(at: hover, mode: gameState.screenMode)
        }

        syncMusicAndMute()
        rasterizeFrameToBackingStore()
        presentBackingStoreWithMetal()
    }

    private func handlePostStepPersistence(prevUnlockedCount: Int, prevCheckpointPW: String?) {
        let modeChanged = (gameState.screenMode != previousScreenMode)
        let comboChanged = (gameState.unlockedCombos.count != prevUnlockedCount)
        let pwChanged = (gameState.unlockedCheckpointPassword != prevCheckpointPW)

        if modeChanged {
            if (gameState.screenMode == .endingCutscene || gameState.screenMode == .congratsSuperhobo)
                && lastRecordedScoreScreen != .endingCutscene
                && lastRecordedScoreScreen != .congratsSuperhobo {
                savedProgress.totalCampaignClears += 1
                if gameState.score > 0 {
                    try? database?.recordHighScore(
                        score: gameState.score,
                        difficulty: gameState.difficulty,
                        sectionsCleared: 4,
                        kills: gameState.totalKills
                    )
                    cachedHighScores = (try? database?.topHighScores(limit: 10)) ?? cachedHighScores
                }
                lastRecordedScoreScreen = gameState.screenMode
            } else if gameState.screenMode == .gameOver && lastRecordedScoreScreen != .gameOver {
                if gameState.score > 0 {
                    try? database?.recordHighScore(
                        score: gameState.score,
                        difficulty: gameState.difficulty,
                        sectionsCleared: gameState.sectionIndex,
                        kills: gameState.totalKills
                    )
                    cachedHighScores = (try? database?.topHighScores(limit: 10)) ?? cachedHighScores
                }
                lastRecordedScoreScreen = .gameOver
            } else if gameState.screenMode == .playing {
                lastRecordedScoreScreen = nil
            }
            previousScreenMode = gameState.screenMode
        }

        if modeChanged || comboChanged || pwChanged {
            flushProgressToDisk()
        }
    }

    private func syncMusicAndMute() {
        audioEngine.isMuted = gameState.isMuted

        let desiredTrack: HoboMusicTrack?
        switch gameState.screenMode {
        case .title, .credits, .difficultySelect, .introCutscene, .pausedCombos, .checkpointCard:
            desiredTrack = .menuFunk
        case .playing:
            let bossAlive = gameState.enemies.contains { enemy in
                enemy.archetype.isBoss && enemy.hp > 0 && enemy.aiState != .defeated
            }
            desiredTrack = bossAlive ? .bossRampage : .streetPunkBrawl
        case .endingCutscene, .congratsSuperhobo:
            desiredTrack = .prisonChillCredits
        case .gameOver:
            desiredTrack = nil
        }

        if !musicInitialized || desiredTrack != lastSyncedMusicTrack {
            audioEngine.setMusicTrack(desiredTrack)
            lastSyncedMusicTrack = desiredTrack
            musicInitialized = true
        }
    }

    private func rasterizeFrameToBackingStore() {
        backingContext.clear(CGRect(x: 0, y: 0, width: Self.backingWidth, height: Self.backingHeight))
        HoboMasterCompositor.renderFrame(
            in: backingContext,
            pixelSize: CGSize(width: Self.backingWidth, height: Self.backingHeight),
            state: gameState,
            world: worldCatalog,
            highScores: cachedHighScores
        )
    }

    private func presentBackingStoreWithMetal() {
        guard let queue = commandQueue,
              let pipeline = pipelineState,
              let texture = canvasTexture,
              let drawable = currentDrawable,
              let passDescriptor = currentRenderPassDescriptor else {
            // Fallback CALayer contents update if running on a headless/non-Metal display adapter
            if let cgImage = backingContext.makeImage() {
                self.layer?.contents = cgImage
            }
            return
        }

        texture.replace(
            region: MTLRegionMake2D(0, 0, Self.backingWidth, Self.backingHeight),
            mipmapLevel: 0,
            withBytes: bitmapBuffer.pointer,
            bytesPerRow: Self.bytesPerRow
        )

        let dSize = drawableSize
        let targetAspect = Float(HoboConstants.logicalWidth / HoboConstants.logicalHeight)
        let drawAspect = (dSize.height > 1) ? Float(dSize.width / dSize.height) : targetAspect
        var viewportScale: SIMD2<Float>
        if drawAspect > targetAspect {
            viewportScale = SIMD2<Float>(targetAspect / drawAspect, 1.0)
        } else {
            viewportScale = SIMD2<Float>(1.0, drawAspect / targetAspect)
        }

        guard let cmdBuf = queue.makeCommandBuffer(),
              let encoder = cmdBuf.makeRenderCommandEncoder(descriptor: passDescriptor) else {
            return
        }

        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBytes(&viewportScale, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)
        encoder.setFragmentTexture(texture, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding()

        cmdBuf.present(drawable)
        cmdBuf.commit()
    }

    // MARK: - Keyboard, Mouse & GameController Input Aggregation

    private func buildNextInputFrame(consumeEdges: Bool) -> HoboInputFrame {
        var moveX = 0.0
        var moveY = 0.0

        // Arrow keys: Left=123, Right=124, Down=125, Up=126
        if heldKeyCodes.contains(123) { moveX -= 1.0 }
        if heldKeyCodes.contains(124) { moveX += 1.0 }
        if heldKeyCodes.contains(126) { moveY -= 1.0 }
        if heldKeyCodes.contains(125) { moveY += 1.0 }

        var sprintHeld = shiftModifierHeld

        // Poll connected GCController gamepads cleanly
        var padTapLeft = false
        var padTapRight = false
        var padPunch = false
        var padKick = false
        var padConfirm = false
        var padPause = false
        var padSkip = false
        var padMute = false

        for controller in GCController.controllers() {
            guard let gp = controller.extendedGamepad else { continue }
            let sx = Double(gp.leftThumbstick.xAxis.value)
            let sy = Double(gp.leftThumbstick.yAxis.value)
            let dx = Double(gp.dpad.xAxis.value)
            let dy = Double(gp.dpad.yAxis.value)

            let combinedX = abs(dx) > 0.1 ? dx : (abs(sx) > 0.18 ? sx : 0.0)
            let combinedY = abs(dy) > 0.1 ? -dy : (abs(sy) > 0.18 ? -sy : 0.0)
            if abs(combinedX) > abs(moveX) { moveX = combinedX }
            if abs(combinedY) > abs(moveY) { moveY = combinedY }

            if gp.leftTrigger.value > 0.35 || gp.leftShoulder.isPressed || (gp.leftThumbstickButton?.isPressed ?? false) {
                sprintHeld = true
            }

            let nowLeft = combinedX < -0.65
            let nowRight = combinedX > 0.65
            if nowLeft && !prevPadLeft { padTapLeft = true }
            if nowRight && !prevPadRight { padTapRight = true }
            prevPadLeft = nowLeft
            prevPadRight = nowRight

            let xDown = gp.buttonX.isPressed
            let yDown = gp.buttonY.isPressed || gp.buttonB.isPressed
            let aDown = gp.buttonA.isPressed
            let menuDown = gp.buttonMenu.isPressed
            let optDown = gp.buttonOptions?.isPressed ?? false
            let r1Down = gp.rightShoulder.isPressed

            if xDown && !prevPadPunch { padPunch = true }
            if yDown && !prevPadKick { padKick = true }
            if aDown && !prevPadConfirm {
                if gameState.screenMode == .playing {
                    padPunch = true
                } else {
                    padConfirm = true
                }
            }
            if menuDown && !prevPadPause { padPause = true }
            if optDown && !prevPadOptions { padSkip = true }
            if r1Down && !prevPadR1Mute { padMute = true }

            prevPadPunch = xDown
            prevPadKick = yDown
            prevPadConfirm = aDown
            prevPadPause = menuDown
            prevPadOptions = optDown
            prevPadR1Mute = r1Down
        }

        moveX = max(-1.0, min(1.0, moveX))
        moveY = max(-1.0, min(1.0, moveY))

        if !consumeEdges {
            return HoboInputFrame(
                moveX: moveX,
                moveY: moveY,
                sprintHeld: sprintHeld,
                mouseHoverPoint: currentMouseHover
            )
        }

        let frame = HoboInputFrame(
            moveX: moveX,
            moveY: moveY,
            tapLeftEdge: pendingTapLeft || padTapLeft,
            tapRightEdge: pendingTapRight || padTapRight,
            sprintHeld: sprintHeld,
            punchPressed: pendingPunch || padPunch,
            kickPressed: pendingKick || padKick,
            pausePressed: pendingPause || padPause,
            qualityPressed: pendingQuality,
            mutePressed: pendingMute || padMute,
            confirmPressed: pendingConfirm || padConfirm,
            skipPressed: pendingSkip || padSkip,
            typedCharacters: pendingTypedChars,
            backspacePressed: pendingBackspace,
            mouseClickPoint: pendingMouseClick,
            mouseHoverPoint: currentMouseHover
        )

        pendingTapLeft = false
        pendingTapRight = false
        pendingPunch = false
        pendingKick = false
        pendingPause = false
        pendingQuality = false
        pendingMute = false
        pendingConfirm = false
        pendingSkip = false
        pendingTypedChars = ""
        pendingBackspace = false
        pendingMouseClick = nil

        return frame
    }

    public override func flagsChanged(with event: NSEvent) {
        shiftModifierHeld = event.modifierFlags.contains(.shift)
    }

    public override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            super.keyDown(with: event)
            return
        }

        let code = event.keyCode
        let isRepeat = event.isARepeat
        heldKeyCodes.insert(code)

        if !isRepeat {
            if code == 123 { pendingTapLeft = true }
            if code == 124 { pendingTapRight = true }
        }

        // Return (36), Keypad Enter (76)
        if code == 36 || code == 76 {
            if !isRepeat {
                pendingConfirm = true
                if gameState.screenMode == .introCutscene || gameState.screenMode == .endingCutscene {
                    pendingSkip = true
                }
            }
            return
        }

        // Space (49)
        if code == 49 {
            if !isRepeat {
                if gameState.screenMode == .introCutscene || gameState.screenMode == .endingCutscene {
                    pendingSkip = true
                } else if gameState.screenMode != .playing && gameState.screenMode != .difficultySelect {
                    pendingConfirm = true
                }
            }
            return
        }

        // Delete / Backspace (51) or Forward Delete (117)
        if code == 51 || code == 117 {
            pendingBackspace = true
            return
        }

        // Escape (53)
        if code == 53 {
            if !isRepeat {
                pendingPause = true
            }
            return
        }

        // On Difficulty & Password screen, route A..Z directly into password text field without triggering hotkeys
        if gameState.screenMode == .difficultySelect {
            if let chars = event.charactersIgnoringModifiers {
                for scalar in chars.unicodeScalars {
                    if CharacterSet.letters.contains(scalar) && scalar.isASCII {
                        pendingTypedChars.append(Character(scalar).uppercased())
                    }
                }
            }
            return
        }

        guard !isRepeat else { return }

        switch code {
        case 0, 38: // A or J -> Punch / Pick Up / Throw
            pendingPunch = true
        case 1, 40: // S or K -> Kick / Headbutt
            pendingKick = true
        case 35:    // P -> Pause & View 6 Combos
            pendingPause = true
        case 12:    // Q -> Toggle Vector Quality
            pendingQuality = true
        case 46:    // M -> Toggle Mute
            pendingMute = true
        default:
            break
        }
    }

    public override func keyUp(with event: NSEvent) {
        heldKeyCodes.remove(event.keyCode)
    }

    public override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        if let pt = logicalPoint(from: event) {
            pendingMouseClick = pt
            currentMouseHover = pt
        }
    }

    public override func mouseMoved(with event: NSEvent) {
        currentMouseHover = logicalPoint(from: event)
    }

    public override func mouseDragged(with event: NSEvent) {
        currentMouseHover = logicalPoint(from: event)
    }

    public override func mouseExited(with event: NSEvent) {
        currentMouseHover = nil
    }

    private func logicalPoint(from event: NSEvent) -> CGPoint? {
        let viewW = bounds.width
        let viewH = bounds.height
        guard viewW > 1, viewH > 1 else { return nil }

        let targetAspect = CGFloat(HoboConstants.logicalWidth / HoboConstants.logicalHeight)
        let viewAspect = viewW / viewH
        let viewport: CGRect
        if viewAspect > targetAspect {
            let fittedW = viewH * targetAspect
            viewport = CGRect(x: (viewW - fittedW) * 0.5, y: 0, width: fittedW, height: viewH)
        } else {
            let fittedH = viewW / targetAspect
            viewport = CGRect(x: 0, y: (viewH - fittedH) * 0.5, width: viewW, height: fittedH)
        }

        let local = convert(event.locationInWindow, from: nil)
        guard viewport.contains(local) else { return nil }

        let normX = (local.x - viewport.minX) / viewport.width
        let normYFromBottom = (local.y - viewport.minY) / viewport.height
        let lx = normX * CGFloat(HoboConstants.logicalWidth)
        let ly = (1.0 - normYFromBottom) * CGFloat(HoboConstants.logicalHeight)
        return CGPoint(x: lx, y: ly)
    }

    private func resolveHoveredButtonRect(at point: CGPoint?, mode: HoboScreenMode) -> CGRect? {
        guard let pt = point else { return nil }
        let candidates: [CGRect]
        switch mode {
        case .title:
            candidates = [HoboUIRectLayout.titlePlayButton, HoboUIRectLayout.titleCreditsButton, HoboUIRectLayout.hudMuteButton]
        case .credits:
            candidates = [HoboUIRectLayout.creditsBackButton, HoboUIRectLayout.hudMuteButton]
        case .difficultySelect:
            candidates = [
                HoboUIRectLayout.diffEasyButton,
                HoboUIRectLayout.diffNormalButton,
                HoboUIRectLayout.diffHardButton,
                HoboUIRectLayout.passwordInputBox,
                HoboUIRectLayout.passwordGoButton,
                HoboUIRectLayout.diffBackButton,
                HoboUIRectLayout.hudMuteButton
            ]
        case .introCutscene, .endingCutscene:
            candidates = [HoboUIRectLayout.cutsceneSkipButton, HoboUIRectLayout.hudMuteButton]
        case .playing:
            candidates = [HoboUIRectLayout.hudMuteButton]
        case .pausedCombos:
            candidates = [HoboUIRectLayout.pauseResumeButton, HoboUIRectLayout.pauseMenuButton, HoboUIRectLayout.hudMuteButton]
        case .checkpointCard:
            candidates = [HoboUIRectLayout.checkpointContinueButton, HoboUIRectLayout.hudMuteButton]
        case .congratsSuperhobo:
            candidates = [HoboUIRectLayout.checkpointContinueButton, HoboUIRectLayout.creditsBackButton, HoboUIRectLayout.hudMuteButton]
        case .gameOver:
            candidates = [HoboUIRectLayout.gameOverRetryButton, HoboUIRectLayout.gameOverMenuButton, HoboUIRectLayout.hudMuteButton]
        }
        return candidates.first(where: { $0.contains(pt) })
    }
}
