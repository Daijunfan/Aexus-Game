import AppKit
import CoreGraphics
import Metal
import QuartzCore
import TempleCore
import TempleRenderer

// M10 EXCLUSIVE FILE: MetalTempleView.swift
// Zero-allocation 120Hz ProMotion CAMetalLayer + canonical Retina 2560x1800 (or 1280x900 1x) BGRA8 CGContext surface,
// supersampled anti-aliased Metal viewport scaling (eliminating non-integer CGContext nearest-neighbor shimmer on MacBooks),
// occlusion-safe drawable acquisition, precise 1280x900 Y-up hit mapping, and zero-beep responder handling.

private final class BackingCanvasSurface {
    let width: Int
    let height: Int
    let bytesPerRow: Int
    let byteCount: Int
    let rawMemory: UnsafeMutableRawPointer
    let context: CGContext
    let texture: MTLTexture?

    init?(width: Int, height: Int, colorSpace: CGColorSpace, device: MTLDevice?) {
        let rowBytes = ((width * 4) + 63) & ~63
        let totalBytes = rowBytes * height
        let ptr = UnsafeMutableRawPointer.allocate(byteCount: totalBytes, alignment: 64)
        memset(ptr, 0, totalBytes)

        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let ctx = CGContext(
            data: ptr,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: rowBytes,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            ptr.deallocate()
            return nil
        }

        ctx.interpolationQuality = .high
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        let tex: MTLTexture?
        if let device {
            let texDesc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .bgra8Unorm,
                width: width,
                height: height,
                mipmapped: false
            )
            texDesc.usage = [.shaderRead]
            if device.hasUnifiedMemory {
                texDesc.storageMode = .shared
            }
            tex = device.makeTexture(descriptor: texDesc)
        } else {
            tex = nil
        }

        self.width = width
        self.height = height
        self.bytesPerRow = rowBytes
        self.byteCount = totalBytes
        self.rawMemory = ptr
        self.context = ctx
        self.texture = tex
    }

    deinit {
        rawMemory.deallocate()
    }
}

@MainActor
final class MetalTempleView: NSView {
    var onKeyDownEvent: ((NSEvent) -> Void)?
    var onKeyUpEvent: ((NSEvent) -> Void)?
    var onFlagsChangedEvent: ((NSEvent) -> Void)?
    var onLogicalMouseMoved: ((Vec2?) -> Void)?
    var onLogicalMouseClicked: ((Vec2) -> Void)?

    private let mtlDevice: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let pipelineState: MTLRenderPipelineState?
    private let samplerState: MTLSamplerState?
    private let srgbSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    private var metalSublayer: CAMetalLayer?
    private var fallbackSublayer: CALayer?
    private var trackingAreaRef: NSTrackingArea?
    private var surface: BackingCanvasSurface?

    // Adaptive Metal presentation shader:
    // - Bit-exact 1:1 texel hit when viewport matches 2560x1800 / 1280x900
    // - Smooth 4-Rook Rotated-Grid Supersampling (16-texel effective AA) when downscaling onto compact laptop windows
    private static let metalShaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct TempleVertexOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex TempleVertexOut templeQuadVertex(uint vid [[vertex_id]]) {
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
        TempleVertexOut out;
        out.position = float4(positions[vid], 0.0, 1.0);
        out.uv = uvs[vid];
        return out;
    }

    fragment float4 templeQuadFragment(
        TempleVertexOut in [[stage_in]],
        texture2d<float, access::sample> canvasTex [[texture(0)]],
        sampler linearSampler [[sampler(0)]]
    ) {
        float2 texSize = float2(canvasTex.get_width(), canvasTex.get_height());
        float2 dx = dfdx(in.uv);
        float2 dy = dfdy(in.uv);
        float footprint = max(length(dx * texSize), length(dy * texSize));

        float3 centerSample = canvasTex.sample(linearSampler, in.uv).rgb;
        if (footprint <= 1.02) {
            return float4(centerSample, 1.0);
        }

        float3 rgss = 0.25 * (
            canvasTex.sample(linearSampler, in.uv + dx * 0.125 + dy * 0.375).rgb +
            canvasTex.sample(linearSampler, in.uv - dx * 0.375 + dy * 0.125).rgb +
            canvasTex.sample(linearSampler, in.uv + dx * 0.375 - dy * 0.125).rgb +
            canvasTex.sample(linearSampler, in.uv - dx * 0.125 - dy * 0.375).rgb
        );
        float blend = smoothstep(1.02, 1.16, footprint);
        return float4(mix(centerSample, rgss, blend), 1.0);
    }
    """

    override init(frame frameRect: NSRect) {
        let dev = MTLCreateSystemDefaultDevice()
        self.mtlDevice = dev
        self.commandQueue = dev?.makeCommandQueue()

        var builtPipeline: MTLRenderPipelineState?
        var builtSampler: MTLSamplerState?
        if let dev {
            if let lib = try? dev.makeLibrary(source: Self.metalShaderSource, options: nil),
               let vfn = lib.makeFunction(name: "templeQuadVertex"),
               let ffn = lib.makeFunction(name: "templeQuadFragment") {
                let desc = MTLRenderPipelineDescriptor()
                desc.vertexFunction = vfn
                desc.fragmentFunction = ffn
                desc.colorAttachments[0].pixelFormat = .bgra8Unorm
                builtPipeline = try? dev.makeRenderPipelineState(descriptor: desc)
            }
            let samp = MTLSamplerDescriptor()
            samp.minFilter = .linear
            samp.magFilter = .linear
            samp.mipFilter = .notMipmapped
            samp.sAddressMode = .clampToEdge
            samp.tAddressMode = .clampToEdge
            builtSampler = dev.makeSamplerState(descriptor: samp)
        }
        self.pipelineState = builtPipeline
        self.samplerState = builtSampler

        super.init(frame: frameRect)
        setupLayers()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    private func setupLayers() {
        wantsLayer = true
        layerContentsRedrawPolicy = .duringViewResize
        let borderBg = CGColor(srgbRed: 0.08, green: 0.075, blue: 0.045, alpha: 1.0)
        layer?.backgroundColor = borderBg

        if let mtlDevice, pipelineState != nil {
            let mLayer = CAMetalLayer()
            mLayer.device = mtlDevice
            mLayer.pixelFormat = .bgra8Unorm
            mLayer.framebufferOnly = true
            mLayer.displaySyncEnabled = true
            mLayer.maximumDrawableCount = 3
            mLayer.presentsWithTransaction = false
            mLayer.isOpaque = true
            mLayer.colorspace = srgbSpace
            mLayer.backgroundColor = borderBg
            layer?.addSublayer(mLayer)
            self.metalSublayer = mLayer
        } else {
            let fb = CALayer()
            fb.contentsGravity = .resizeAspect
            fb.magnificationFilter = .trilinear
            fb.minificationFilter = .trilinear
            fb.isOpaque = true
            fb.backgroundColor = borderBg
            layer?.addSublayer(fb)
            self.fallbackSublayer = fb
        }
        syncDrawableGeometry()
    }

    override func updateTrackingAreas() {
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

    override func layout() {
        super.layout()
        syncDrawableGeometry()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        syncDrawableGeometry()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        syncDrawableGeometry()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        syncDrawableGeometry()
    }

    private func syncDrawableGeometry() {
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2.0
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let metalSublayer {
            metalSublayer.frame = bounds
            metalSublayer.contentsScale = scale
            let pw = max(1.0, (bounds.width * scale).rounded())
            let ph = max(1.0, (bounds.height * scale).rounded())
            if metalSublayer.drawableSize.width != pw || metalSublayer.drawableSize.height != ph {
                metalSublayer.drawableSize = CGSize(width: pw, height: ph)
            }
        }
        if let fallbackSublayer {
            fallbackSublayer.frame = bounds
            fallbackSublayer.contentsScale = scale
        }
        CATransaction.commit()
    }

    // MARK: - VSync-Aligned Zero-Allocation Render & Metal Present

    func renderAndPresent(world: TempleWorld?, presentation: AppPresentationState, forceWhenOccluded: Bool = false) {
        guard let window, bounds.width > 2, bounds.height > 2 else { return }
        if !forceWhenOccluded && !window.occlusionState.contains(.visible) {
            return
        }

        // Lock CPU rasterization surface strictly to exact 2x Retina (2560x1800) or 1x (1280x900)
        // so cached 2x temple masonry layers blit 1:1 without nearest-neighbor resampling artifacts!
        let rawScale = window.backingScaleFactor
        let integerScale = rawScale >= 1.5 ? 2 : 1
        let targetW = Int(TempleConstants.logicalWidth) * integerScale
        let targetH = Int(TempleConstants.logicalHeight) * integerScale

        guard let surf = ensureSurface(width: targetW, height: targetH) else {
            return
        }

        TempleMasterCompositor.renderFrame(
            in: surf.context,
            canvasSize: CGSize(width: targetW, height: targetH),
            world: world,
            presentation: presentation
        )

        if let commandQueue,
           let pipelineState,
           let samplerState,
           let texture = surf.texture,
           let metalSublayer,
           let drawable = metalSublayer.nextDrawable(),
           let cmdBuf = commandQueue.makeCommandBuffer() {
            let region = MTLRegionMake2D(0, 0, targetW, targetH)
            texture.replace(
                region: region,
                mipmapLevel: 0,
                withBytes: surf.rawMemory,
                bytesPerRow: surf.bytesPerRow
            )

            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = drawable.texture
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].clearColor = MTLClearColor(red: 0.08, green: 0.075, blue: 0.045, alpha: 1.0)
            pass.colorAttachments[0].storeAction = .store

            if let enc = cmdBuf.makeRenderCommandEncoder(descriptor: pass) {
                let drawW = Double(drawable.texture.width)
                let drawH = Double(drawable.texture.height)
                let aspectW = TempleConstants.logicalWidth
                let aspectH = TempleConstants.logicalHeight
                let fitScale = min(drawW / aspectW, drawH / aspectH)
                let vpW = max(1.0, (aspectW * fitScale).rounded())
                let vpH = max(1.0, (aspectH * fitScale).rounded())
                let vpX = ((drawW - vpW) * 0.5).rounded(.down)
                let vpY = ((drawH - vpH) * 0.5).rounded(.down)

                enc.setViewport(MTLViewport(originX: vpX, originY: vpY, width: vpW, height: vpH, znear: 0.0, zfar: 1.0))
                enc.setRenderPipelineState(pipelineState)
                enc.setFragmentTexture(texture, index: 0)
                enc.setFragmentSamplerState(samplerState, index: 0)
                enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
                enc.endEncoding()
            }

            cmdBuf.present(drawable)
            cmdBuf.commit()
        } else if let fallbackSublayer, let cgImg = surf.context.makeImage() {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            fallbackSublayer.contents = cgImg
            CATransaction.commit()
        }
    }

    /// Recompute current mouse logical coordinate (e.g., when transitioning screens while mouse remains stationary).
    func currentMouseLogicalPoint() -> Vec2? {
        guard let window else { return nil }
        let winPt = window.mouseLocationOutsideOfEventStream
        let localPt = convert(winPt, from: nil)
        let fitted = aspectFittedRect(in: bounds)
        guard fitted.width > 1, fitted.height > 1, fitted.contains(localPt) else {
            return nil
        }
        let lx = ((localPt.x - fitted.minX) / fitted.width) * TempleConstants.logicalWidth
        let ly = ((localPt.y - fitted.minY) / fitted.height) * TempleConstants.logicalHeight
        return Vec2(lx, ly)
    }

    private func ensureSurface(width: Int, height: Int) -> BackingCanvasSurface? {
        if let existing = surface, existing.width == width, existing.height == height {
            return existing
        }
        let created = BackingCanvasSurface(width: width, height: height, colorSpace: srgbSpace, device: mtlDevice)
        self.surface = created
        return created
    }

    // MARK: - Aspect-Locked 1280x900 Logical Y-Up Coordinate Mapping

    private func aspectFittedRect(in boundsRect: NSRect) -> NSRect {
        let bw = max(1.0, boundsRect.width)
        let bh = max(1.0, boundsRect.height)
        let scale = min(bw / TempleConstants.logicalWidth, bh / TempleConstants.logicalHeight)
        let fw = TempleConstants.logicalWidth * scale
        let fh = TempleConstants.logicalHeight * scale
        let fx = boundsRect.minX + (bw - fw) * 0.5
        let fy = boundsRect.minY + (bh - fh) * 0.5
        return NSRect(x: fx, y: fy, width: fw, height: fh)
    }

    private func logicalCoordinate(for event: NSEvent) -> Vec2? {
        let localPt = convert(event.locationInWindow, from: nil)
        let fitted = aspectFittedRect(in: bounds)
        guard fitted.width > 1, fitted.height > 1, fitted.contains(localPt) else {
            return nil
        }
        let lx = ((localPt.x - fitted.minX) / fitted.width) * TempleConstants.logicalWidth
        let ly = ((localPt.y - fitted.minY) / fitted.height) * TempleConstants.logicalHeight
        return Vec2(lx, ly)
    }

    // MARK: - Responder Events (Zero System Key-Beep)

    override func keyDown(with event: NSEvent) {
        onKeyDownEvent?(event)
    }

    override func keyUp(with event: NSEvent) {
        onKeyUpEvent?(event)
    }

    override func flagsChanged(with event: NSEvent) {
        onFlagsChangedEvent?(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if mods.contains(.command) {
            return super.performKeyEquivalent(with: event)
        }
        return false
    }

    override func mouseMoved(with event: NSEvent) {
        onLogicalMouseMoved?(logicalCoordinate(for: event))
    }

    override func mouseDragged(with event: NSEvent) {
        onLogicalMouseMoved?(logicalCoordinate(for: event))
    }

    override func mouseExited(with event: NSEvent) {
        onLogicalMouseMoved?(nil)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        if let logical = logicalCoordinate(for: event) {
            onLogicalMouseClicked?(logical)
        }
    }
}
