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
        var reserved: UInt32
        var texWidth: Float
        var texHeight: Float
    }

    weak var inputManager: InputAndGamepadManager?
    var isGamePausedProvider: (@MainActor () -> Bool)?

    private let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let pipelineState: MTLRenderPipelineState?
    private let samplerState: MTLSamplerState?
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
        uint reserved;
        float texWidth;
        float texHeight;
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
        constant ScanlineUniforms &uniforms [[buffer(0)]]
    ) {
        float2 texSize = float2(max(uniforms.texWidth, 1.0), max(uniforms.texHeight, 1.0));
        float2 texCoord = in.uv * texSize;
        float2 fw = max(fwidth(texCoord), float2(1e-4));
        float2 snapped = floor(texCoord) + clamp((fract(texCoord) - 0.5) / fw + 0.5, 0.0, 1.0);
        float4 color = frameTex.sample(nearestSampler, (snapped + 0.0001) / texSize);
        if (uniforms.scanlinesEnabled != 0u) {
            float rowPhase = fract(in.uv.y * uniforms.texHeight);
            float scanMask = (rowPhase > 0.68) ? 0.76 : 1.0;
            float2 centered = in.uv * 2.0 - 1.0;
            float vignette = clamp(1.0 - dot(centered, centered) * 0.05, 0.90, 1.0);
            color.rgb *= (scanMask * vignette);
        }
        return float4(color.rgb, 1.0);
    }
    """

    override init(frame frameRect: NSRect) {
        let mtlDevice = MTLCreateSystemDefaultDevice()
        self.device = mtlDevice
        self.commandQueue = mtlDevice?.makeCommandQueue()

        var builtPipeline: MTLRenderPipelineState?
        var builtSampler: MTLSamplerState?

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

            let sampDesc = MTLSamplerDescriptor()
            sampDesc.minFilter = .nearest
            sampDesc.magFilter = .nearest
            sampDesc.mipFilter = .notMipmapped
            sampDesc.sAddressMode = .clampToEdge
            sampDesc.tAddressMode = .clampToEdge
            builtSampler = mtlDevice.makeSamplerState(descriptor: sampDesc)
        }

        self.pipelineState = builtPipeline
        self.samplerState = builtSampler

        super.init(frame: frameRect)
        configureLayers()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var isMetalReady: Bool {
        device != nil && commandQueue != nil && pipelineState != nil && samplerState != nil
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
           let samplerState,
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
                let fitScale = min(drawW / aspectW, drawH / aspectH)
                let vpW = max(1.0, (aspectW * fitScale).rounded())
                let vpH = max(1.0, (aspectH * fitScale).rounded())
                let vpX = ((drawW - vpW) * 0.5).rounded(.down)
                let vpY = ((drawH - vpH) * 0.5).rounded(.down)

                encoder.setViewport(
                    MTLViewport(originX: vpX, originY: vpY, width: vpW, height: vpH, znear: 0.0, zfar: 1.0)
                )
                encoder.setRenderPipelineState(pipelineState)
                encoder.setFragmentTexture(texture, index: 0)
                encoder.setFragmentSamplerState(samplerState, index: 0)

                var uniforms = ScanlineUniforms(
                    scanlinesEnabled: crtScanlines ? 1 : 0,
                    reserved: 0,
                    texWidth: Float(frameBuffer.width),
                    texHeight: Float(frameBuffer.height)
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
            displayBuffer = fallbackRenderer.upscale(frameBuffer, scale: 3, crtScanlines: true)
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

    // MARK: - First Responder & Keyboard Forwarding

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        let paused = isGamePausedProvider?() ?? false
        if inputManager?.handleKeyDown(event, isPaused: paused) != true {
            super.keyDown(with: event)
        }
    }

    override func keyUp(with event: NSEvent) {
        if inputManager?.handleKeyUp(event) != true {
            super.keyUp(with: event)
        }
    }

    override func flagsChanged(with event: NSEvent) {
        inputManager?.handleFlagsChanged(event)
        super.flagsChanged(with: event)
    }
}
