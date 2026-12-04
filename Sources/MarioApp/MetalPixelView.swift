import AppKit
import CoreGraphics
import Metal
import QuartzCore
import MarioCore
import MarioSprites

@MainActor
final class MetalPixelView: NSView {
    private struct ScanlineUniforms {
        var scanlinesEnabled: UInt32
        var isIntegerScale: UInt32
        var texWidth: Float
        var texHeight: Float
        var fitScale: Float
        var reserved: Float
    }

    weak var inputManager: InputAndGamepadManager?
    var sceneStateProvider: (@MainActor () -> (mode: GameSceneMode, pauseMenuOpen: Bool))?

    private let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let pipelineState: MTLRenderPipelineState?
    private let nearestSamplerState: MTLSamplerState?
    private let linearSamplerState: MTLSamplerState?
    private var frameTexture: MTLTexture?
    private var textureWidth: Int = 0
    private var textureHeight: Int = 0

    private var metalSublayer: CAMetalLayer?
    private var fallbackLayer: CALayer?
    private let srgbColorSpace = CGColorSpace(name: CGColorSpace.sRGB)

    private static let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct VertexOut {
        float4 position [[position]];
        float2 uv;
    };

    struct ScanlineUniforms {
        uint scanlinesEnabled;
        uint isIntegerScale;
        float texWidth;
        float texHeight;
        float fitScale;
        float reserved;
    };

    vertex VertexOut nesVertexShader(uint vid [[vertex_id]]) {
        const float2 positions[4] = {
            float2(-1.0,  1.0),
            float2(-1.0, -1.0),
            float2( 1.0,  1.0),
            float2( 1.0, -1.0)
        };
        const float2 uvs[4] = {
            float2(0.0, 0.0),
            float2(0.0, 1.0),
            float2(1.0, 0.0),
            float2(1.0, 1.0)
        };
        VertexOut out;
        out.position = float4(positions[vid], 0.0, 1.0);
        out.uv = uvs[vid];
        return out;
    }

    fragment float4 nesFragmentShader(
        VertexOut in [[stage_in]],
        texture2d<float, access::sample> frameTex [[texture(0)]],
        sampler nearestSampler [[sampler(0)]],
        sampler linearSampler [[sampler(1)]],
        constant ScanlineUniforms &uniforms [[buffer(0)]]
    ) {
        float2 texSize = float2(max(uniforms.texWidth, 1.0), max(uniforms.texHeight, 1.0));
        float4 color;
        if (uniforms.isIntegerScale != 0u) {
            // Exact integer scale: strict texel-center nearest lookup with zero sub-texel shift
            float2 texelIdx = clamp(floor(in.uv * texSize), float2(0.0), texSize - 1.0);
            color = frameTex.sample(nearestSampler, (texelIdx + 0.5) / texSize);
        } else {
            // Fractional resize: centered sharp bilinear AA (1 device-pixel seam only, zero half-pixel crop)
            float2 texel = in.uv * texSize - 0.5;
            float2 fw = max(fwidth(in.uv * texSize), float2(1e-4));
            float2 seam = clamp((fract(texel) - 0.5) / fw + 0.5, 0.0, 1.0);
            float2 sharpUV = clamp((floor(texel) + 0.5 + seam) / texSize, float2(0.5) / texSize, (texSize - 0.5) / texSize);
            color = frameTex.sample(linearSampler, sharpUV);
        }

        if (uniforms.scanlinesEnabled != 0u) {
            float scanPhase = fract(in.uv.y * texSize.y);
            float beam = sin(scanPhase * 3.14159265);
            float strength = clamp((uniforms.fitScale - 1.5) * 0.11, 0.0, 0.22);
            float scanMask = (1.0 - strength) + strength * (beam * beam);
            color.rgb *= scanMask;
        }
        return float4(color.rgb, 1.0);
    }
    """

    override init(frame frameRect: NSRect) {
        let mtlDevice = MTLCreateSystemDefaultDevice()
        self.device = mtlDevice
        self.commandQueue = mtlDevice?.makeCommandQueue()

        var builtPipeline: MTLRenderPipelineState?
        var builtNearest: MTLSamplerState?
        var builtLinear: MTLSamplerState?

        if let mtlDevice {
            if let library = try? mtlDevice.makeLibrary(source: Self.shaderSource, options: nil),
               let vfn = library.makeFunction(name: "nesVertexShader"),
               let ffn = library.makeFunction(name: "nesFragmentShader") {
                let desc = MTLRenderPipelineDescriptor()
                desc.vertexFunction = vfn
                desc.fragmentFunction = ffn
                desc.colorAttachments[0].pixelFormat = .bgra8Unorm
                builtPipeline = try? mtlDevice.makeRenderPipelineState(descriptor: desc)
            }

            let nearDesc = MTLSamplerDescriptor()
            nearDesc.minFilter = .nearest
            nearDesc.magFilter = .nearest
            nearDesc.mipFilter = .notMipmapped
            nearDesc.sAddressMode = .clampToEdge
            nearDesc.tAddressMode = .clampToEdge
            builtNearest = mtlDevice.makeSamplerState(descriptor: nearDesc)

            let linDesc = MTLSamplerDescriptor()
            linDesc.minFilter = .linear
            linDesc.magFilter = .linear
            linDesc.mipFilter = .notMipmapped
            linDesc.sAddressMode = .clampToEdge
            linDesc.tAddressMode = .clampToEdge
            builtLinear = mtlDevice.makeSamplerState(descriptor: linDesc)
        }

        self.pipelineState = builtPipeline
        self.nearestSamplerState = builtNearest
        self.linearSamplerState = builtLinear

        super.init(frame: frameRect)
        configureLayers()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isOpaque: Bool { true }

    var isMetalReady: Bool {
        device != nil
            && commandQueue != nil
            && pipelineState != nil
            && nearestSamplerState != nil
            && linearSamplerState != nil
    }

    private func configureLayers() {
        wantsLayer = true
        layerContentsRedrawPolicy = .duringViewResize
        layer?.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)

        if let device, pipelineState != nil {
            let mLayer = CAMetalLayer()
            mLayer.device = device
            mLayer.pixelFormat = .bgra8Unorm
            mLayer.framebufferOnly = true
            mLayer.displaySyncEnabled = true
            mLayer.maximumDrawableCount = 3
            mLayer.isOpaque = true
            mLayer.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
            mLayer.magnificationFilter = .nearest
            mLayer.minificationFilter = .nearest
            if let srgbColorSpace {
                mLayer.colorspace = srgbColorSpace
            }
            layer?.addSublayer(mLayer)
            self.metalSublayer = mLayer
        } else {
            let fbLayer = CALayer()
            fbLayer.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
            fbLayer.contentsGravity = .resizeAspect
            fbLayer.magnificationFilter = .nearest
            fbLayer.minificationFilter = .nearest
            fbLayer.isOpaque = true
            layer?.addSublayer(fbLayer)
            self.fallbackLayer = fbLayer
        }

        syncSublayerGeometry()
    }

    override func layout() {
        super.layout()
        syncSublayerGeometry()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        syncSublayerGeometry()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        syncSublayerGeometry()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        syncSublayerGeometry()
    }

    private func syncSublayerGeometry() {
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2.0
        CATransaction.begin()
        CATransaction.setDisableActions(true)

        if let metalSublayer {
            metalSublayer.frame = bounds
            metalSublayer.contentsScale = scale
            let pixelW = max(1.0, (bounds.width * scale).rounded())
            let pixelH = max(1.0, (bounds.height * scale).rounded())
            if metalSublayer.drawableSize.width != pixelW || metalSublayer.drawableSize.height != pixelH {
                metalSublayer.drawableSize = CGSize(width: pixelW, height: pixelH)
            }
        }

        if let fallbackLayer {
            fallbackLayer.frame = bounds
            fallbackLayer.contentsScale = scale
        }

        CATransaction.commit()
    }

    func present(frameBuffer: FrameBuffer, crtScanlines: Bool, fallbackRenderer: NESFrameRenderer? = nil) {
        guard frameBuffer.width > 0,
              frameBuffer.height > 0,
              frameBuffer.pixels.count == frameBuffer.width * frameBuffer.height else {
            return
        }

        if let device,
           let commandQueue,
           let pipelineState,
           let nearestSamplerState,
           let linearSamplerState,
           let texture = ensureAndUploadTexture(device: device, frameBuffer: frameBuffer) {
            // Only acquire a window drawable when attached to a live window with non-zero bounds
            guard window != nil,
                  let metalSublayer,
                  bounds.width > 1,
                  bounds.height > 1,
                  let drawable = metalSublayer.nextDrawable(),
                  let commandBuffer = commandQueue.makeCommandBuffer() else {
                return
            }

            let passDesc = MTLRenderPassDescriptor()
            passDesc.colorAttachments[0].texture = drawable.texture
            passDesc.colorAttachments[0].loadAction = .clear
            passDesc.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
            passDesc.colorAttachments[0].storeAction = .store

            if let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDesc) {
                let drawW = Double(drawable.texture.width)
                let drawH = Double(drawable.texture.height)
                let aspectW = Double(NESConstants.screenWidth)
                let aspectH = Double(NESConstants.screenHeight)
                let rawScale = min(drawW / aspectW, drawH / aspectH)

                let vpW: Double
                let vpH: Double
                let roundedScale = rawScale.rounded()
                if roundedScale >= 1.0,
                   abs(rawScale - roundedScale) <= 0.015,
                   aspectW * roundedScale <= drawW + 1.5,
                   aspectH * roundedScale <= drawH + 1.5 {
                    vpW = min(drawW, aspectW * roundedScale)
                    vpH = min(drawH, aspectH * roundedScale)
                } else {
                    vpW = max(1.0, (aspectW * rawScale).rounded())
                    vpH = max(1.0, (aspectH * rawScale).rounded())
                }

                let vpX = max(0.0, ((drawW - vpW) * 0.5).rounded(.down))
                let vpY = max(0.0, ((drawH - vpH) * 0.5).rounded(.down))
                let intMultiple = max(1.0, (vpW / aspectW).rounded())
                let isExactInt = abs(vpW - aspectW * intMultiple) < 0.5
                    && abs(vpH - aspectH * intMultiple) < 0.5

                encoder.setViewport(
                    MTLViewport(originX: vpX, originY: vpY, width: vpW, height: vpH, znear: 0.0, zfar: 1.0)
                )
                encoder.setRenderPipelineState(pipelineState)
                encoder.setFragmentTexture(texture, index: 0)
                encoder.setFragmentSamplerState(nearestSamplerState, index: 0)
                encoder.setFragmentSamplerState(linearSamplerState, index: 1)

                var uniforms = ScanlineUniforms(
                    scanlinesEnabled: crtScanlines ? 1 : 0,
                    isIntegerScale: isExactInt ? 1 : 0,
                    texWidth: Float(frameBuffer.width),
                    texHeight: Float(frameBuffer.height),
                    fitScale: Float(max(1.0, rawScale)),
                    reserved: 0
                )
                encoder.setFragmentBytes(&uniforms, length: MemoryLayout<ScanlineUniforms>.stride, index: 0)
                encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
                encoder.endEncoding()
            }

            commandBuffer.present(drawable)
            commandBuffer.commit()
            return
        }

        // Software CoreGraphics nearest-neighbor fallback
        guard window != nil, let fallbackLayer else { return }
        let displayBuffer: FrameBuffer
        if crtScanlines, let fallbackRenderer {
            let dynamicScale = max(2, min(6, Int((bounds.height / CGFloat(NESConstants.screenHeight)).rounded())))
            displayBuffer = fallbackRenderer.upscale(frameBuffer, scale: dynamicScale, crtScanlines: true)
        } else {
            displayBuffer = frameBuffer
        }

        let byteCount = displayBuffer.pixels.count * 4
        let rawData: Data? = displayBuffer.pixels.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return nil }
            return Data(bytes: base, count: byteCount)
        }
        guard let cfData = rawData as CFData?,
              let provider = CGDataProvider(data: cfData),
              let cs = srgbColorSpace,
              let cgImage = CGImage(
                  width: displayBuffer.width,
                  height: displayBuffer.height,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: displayBuffer.width * 4,
                  space: cs,
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: false,
                  intent: .defaultIntent
              ) else {
            return
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fallbackLayer.contents = cgImage
        CATransaction.commit()
    }

    private func ensureAndUploadTexture(device: MTLDevice, frameBuffer: FrameBuffer) -> MTLTexture? {
        if frameTexture == nil || textureWidth != frameBuffer.width || textureHeight != frameBuffer.height {
            let desc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .rgba8Unorm,
                width: frameBuffer.width,
                height: frameBuffer.height,
                mipmapped: false
            )
            desc.usage = [.shaderRead]
            if device.hasUnifiedMemory {
                desc.storageMode = .shared
            }
            frameTexture = device.makeTexture(descriptor: desc)
            textureWidth = frameBuffer.width
            textureHeight = frameBuffer.height
        }

        guard let texture = frameTexture else { return nil }
        frameBuffer.pixels.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else { return }
            let region = MTLRegionMake2D(0, 0, frameBuffer.width, frameBuffer.height)
            texture.replace(
                region: region,
                mipmapLevel: 0,
                withBytes: baseAddress,
                bytesPerRow: frameBuffer.width * 4
            )
        }
        return texture
    }

    // MARK: - First Responder & Zero-Beep Keyboard Forwarding

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command) {
            return NSApp.mainMenu?.performKeyEquivalent(with: event) ?? false
        }
        return false
    }

    override func keyDown(with event: NSEvent) {
        let state = sceneStateProvider?() ?? (.titleScreen, false)
        _ = inputManager?.handleKeyDown(
            event,
            sceneMode: state.mode,
            pauseMenuOpen: state.pauseMenuOpen
        )
        // Intentionally swallow unhandled non-system keys so macOS never emits NSBeep() during play
    }

    override func keyUp(with event: NSEvent) {
        _ = inputManager?.handleKeyUp(event)
    }

    override func flagsChanged(with event: NSEvent) {
        inputManager?.handleFlagsChanged(event)
    }
}
