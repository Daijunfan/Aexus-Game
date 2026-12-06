import AppKit
import CoreGraphics
import Metal
import QuartzCore
import PvZ2Core
import PvZ2Renderer

private final class CanvasBackingSurface {
    let width: Int
    let height: Int
    let bytesPerRow: Int
    let rawMemory: UnsafeMutableRawPointer
    let context: CGContext
    let texture: MTLTexture?

    init?(width: Int, height: Int, device: MTLDevice?) {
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
            space: ArtPalette.srgb,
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
            let desc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .bgra8Unorm,
                width: width,
                height: height,
                mipmapped: false
            )
            desc.usage = [.shaderRead]
            if device.hasUnifiedMemory {
                desc.storageMode = .shared
            }
            tex = device.makeTexture(descriptor: desc)
        } else {
            tex = nil
        }

        self.width = width
        self.height = height
        self.bytesPerRow = rowBytes
        self.rawMemory = ptr
        self.context = ctx
        self.texture = tex
    }

    deinit {
        rawMemory.deallocate()
    }
}

@MainActor
public final class MetalPvZ2View: NSView {
    public var onMouseDownLogical: ((Vec2, Bool) -> Void)?
    public var onMouseDraggedLogical: ((Vec2) -> Void)?
    public var onMouseUpLogical: ((Vec2) -> Void)?
    public var onMouseMovedLogical: ((Vec2) -> Void)?
    public var onKeyDownEvent: ((NSEvent) -> Void)?

    private let mtlDevice: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let pipelineState: MTLRenderPipelineState?
    private let samplerState: MTLSamplerState?
    private var metalSublayer: CAMetalLayer?
    private var trackingAreaRef: NSTrackingArea?
    private var surface: CanvasBackingSurface?

    private static let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct QuadOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex QuadOut pvz2Vertex(uint vid [[vertex_id]]) {
        const float2 pos[4] = {
            float2(-1.0,  1.0),
            float2(-1.0, -1.0),
            float2( 1.0,  1.0),
            float2( 1.0, -1.0)
        };
        const float2 uv[4] = {
            float2(0.0, 0.0),
            float2(0.0, 1.0),
            float2(1.0, 0.0),
            float2(1.0, 1.0)
        };
        QuadOut out;
        out.position = float4(pos[vid], 0.0, 1.0);
        out.uv = uv[vid];
        return out;
    }

    fragment float4 pvz2Fragment(
        QuadOut in [[stage_in]],
        texture2d<float, access::sample> tex [[texture(0)]],
        sampler samp [[sampler(0)]]
    ) {
        float2 texSize = float2(tex.get_width(), tex.get_height());
        float2 dx = dfdx(in.uv);
        float2 dy = dfdy(in.uv);
        float footprint = max(length(dx * texSize), length(dy * texSize));
        float3 c = tex.sample(samp, in.uv).rgb;
        if (footprint <= 1.02) {
            return float4(c, 1.0);
        }
        float3 rgss = 0.25 * (
            tex.sample(samp, in.uv + dx * 0.125 + dy * 0.375).rgb +
            tex.sample(samp, in.uv - dx * 0.375 + dy * 0.125).rgb +
            tex.sample(samp, in.uv + dx * 0.375 - dy * 0.125).rgb +
            tex.sample(samp, in.uv - dx * 0.125 - dy * 0.375).rgb
        );
        return float4(mix(c, rgss, smoothstep(1.02, 1.18, footprint)), 1.0);
    }
    """

    public override init(frame frameRect: NSRect) {
        let dev = MTLCreateSystemDefaultDevice()
        self.mtlDevice = dev
        self.commandQueue = dev?.makeCommandQueue()

        var pipe: MTLRenderPipelineState?
        var samp: MTLSamplerState?
        if let dev {
            if let lib = try? dev.makeLibrary(source: Self.shaderSource, options: nil),
               let vf = lib.makeFunction(name: "pvz2Vertex"),
               let ff = lib.makeFunction(name: "pvz2Fragment") {
                let pDesc = MTLRenderPipelineDescriptor()
                pDesc.vertexFunction = vf
                pDesc.fragmentFunction = ff
                pDesc.colorAttachments[0].pixelFormat = .bgra8Unorm
                pipe = try? dev.makeRenderPipelineState(descriptor: pDesc)
            }
            let sDesc = MTLSamplerDescriptor()
            sDesc.minFilter = .linear
            sDesc.magFilter = .linear
            sDesc.sAddressMode = .clampToEdge
            sDesc.tAddressMode = .clampToEdge
            samp = dev.makeSamplerState(descriptor: sDesc)
        }
        self.pipelineState = pipe
        self.samplerState = samp

        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        if let dev {
            let ml = CAMetalLayer()
            ml.device = dev
            ml.pixelFormat = .bgra8Unorm
            ml.framebufferOnly = true
            ml.displaySyncEnabled = true
            ml.maximumDrawableCount = 3
            layer?.addSublayer(ml)
            self.metalSublayer = ml
        }

        self.surface = CanvasBackingSurface(width: 2880, height: 1800, device: dev)
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var acceptsFirstResponder: Bool { true }

    public override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let vp = aspectFittedViewportRect()
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2.0
        if let ml = metalSublayer {
            ml.frame = vp
            ml.contentsScale = scale
            ml.drawableSize = CGSize(width: max(1, round(vp.width * scale)), height: max(1, round(vp.height * scale)))
        }
        CATransaction.commit()
    }

    public override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingAreaRef {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    private func aspectFittedViewportRect() -> CGRect {
        let targetAspect = CGFloat(PvZ2Constants.logicalWidth / PvZ2Constants.logicalHeight)
        let b = bounds
        guard b.width > 1, b.height > 1 else { return b }
        let viewAspect = b.width / b.height
        if viewAspect > targetAspect {
            let h = b.height
            let w = round(h * targetAspect)
            return CGRect(x: round((b.width - w) * 0.5), y: 0, width: w, height: h)
        } else {
            let w = b.width
            let h = round(w / targetAspect)
            return CGRect(x: 0, y: round((b.height - h) * 0.5), width: w, height: h)
        }
    }

    private func mapEventToLogical(_ event: NSEvent, clampOutsideViewport: Bool) -> Vec2? {
        let local = convert(event.locationInWindow, from: nil)
        let vp = aspectFittedViewportRect()
        guard vp.width > 1, vp.height > 1 else { return nil }
        if !clampOutsideViewport && !vp.contains(local) {
            return nil
        }
        let nx = (local.x - vp.minX) / vp.width
        // Note: NSView local.y is bottom-up, whereas PvZ2 logical coords are top-left (0,0) Y-down!
        let nyTopDown = 1.0 - ((local.y - vp.minY) / vp.height)
        let lx = Double(max(0, min(1, nx))) * PvZ2Constants.logicalWidth
        let ly = Double(max(0, min(1, nyTopDown))) * PvZ2Constants.logicalHeight
        return Vec2(lx, ly)
    }

    public func presentFrame(engine: GameEngine) {
        guard let window, window.occlusionState.contains(.visible),
              let surf = surface else { return }

        WorldAndBattleRenderer.render(
            ctx: surf.context,
            engine: engine,
            pixelWidth: surf.width,
            pixelHeight: surf.height,
            showTrainerCardPreview: false
        )

        guard let ml = metalSublayer,
              let tex = surf.texture,
              let queue = commandQueue,
              let pipe = pipelineState,
              let samp = samplerState,
              let drawable = ml.nextDrawable(),
              let cmd = queue.makeCommandBuffer() else { return }

        tex.replace(
            region: MTLRegionMake2D(0, 0, surf.width, surf.height),
            mipmapLevel: 0,
            withBytes: surf.rawMemory,
            bytesPerRow: surf.bytesPerRow
        )

        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = drawable.texture
        rpd.colorAttachments[0].loadAction = .clear
        rpd.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        rpd.colorAttachments[0].storeAction = .store

        if let enc = cmd.makeRenderCommandEncoder(descriptor: rpd) {
            enc.setRenderPipelineState(pipe)
            enc.setFragmentTexture(tex, index: 0)
            enc.setFragmentSamplerState(samp, index: 0)
            enc.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            enc.endEncoding()
        }

        cmd.present(drawable)
        cmd.commit()
    }

    // MARK: - Input Events
    public override func mouseDown(with event: NSEvent) {
        if let pt = mapEventToLogical(event, clampOutsideViewport: false) {
            onMouseDownLogical?(pt, false)
        }
    }

    public override func rightMouseDown(with event: NSEvent) {
        if let pt = mapEventToLogical(event, clampOutsideViewport: false) {
            onMouseDownLogical?(pt, true)
        }
    }

    public override func mouseDragged(with event: NSEvent) {
        if let pt = mapEventToLogical(event, clampOutsideViewport: true) {
            onMouseDraggedLogical?(pt)
        }
    }

    public override func mouseUp(with event: NSEvent) {
        if let pt = mapEventToLogical(event, clampOutsideViewport: true) {
            onMouseUpLogical?(pt)
        }
    }

    public override func mouseMoved(with event: NSEvent) {
        if let pt = mapEventToLogical(event, clampOutsideViewport: false) {
            onMouseMovedLogical?(pt)
        }
    }

    public override func keyDown(with event: NSEvent) {
        onKeyDownEvent?(event)
    }
}
