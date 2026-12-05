import AppKit
import MetalKit
import CoreImage
import OldGamesArcade

/// Presents the same drawing commands as the headless renderer on the display's Metal device.
@MainActor
final class ArcadeMetalSurface: NSView {
    private let surface = CAMetalLayer()
    private let ci: CIContext
    private let commands: MTLCommandQueue
    private let space = CGColorSpaceCreateDeviceRGB()
    private var bitmap: CGContext?
    init?(device: MTLDevice) {
        guard let queue = device.makeCommandQueue() else { return nil }
        commands = queue; ci = CIContext(mtlCommandQueue:queue,options:[.cacheIntermediates:false])
        super.init(frame:.zero)
        surface.device = device; surface.framebufferOnly = false; surface.pixelFormat = .bgra8Unorm
        surface.maximumDrawableCount = 3; surface.allowsNextDrawableTimeout = true
        wantsLayer = true; layer = surface; isHidden = true
        bitmap = CGContext(data:nil,width:960,height:540,bitsPerComponent:8,bytesPerRow:3840,space:space,
                           bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
        bitmap?.translateBy(x:0,y:540); bitmap?.scaleBy(x:1,y:-1)
    }
    required init?(coder:NSCoder) { return nil }
    override func layout() {
        super.layout()
        let scale = window?.backingScaleFactor ?? 1
        surface.contentsScale = scale
        surface.drawableSize = CGSize(width:max(1,bounds.width*scale),height:max(1,bounds.height*scale))
    }
    override func viewDidChangeBackingProperties() { super.viewDidChangeBackingProperties(); needsLayout = true }
    override func hitTest(_ point:NSPoint) -> NSView? { nil }
    private func encode(_ cg:CGImage,to target:MTLTexture,commands cmd:MTLCommandBuffer) {
        let image = CIImage(cgImage:cg).transformed(by:CGAffineTransform(a:CGFloat(target.width)/CGFloat(cg.width),b:0,c:0,d:-CGFloat(target.height)/CGFloat(cg.height),tx:0,ty:CGFloat(target.height)))
        ci.render(image,to:target,commandBuffer:cmd,bounds:CGRect(x:0,y:0,width:target.width,height:target.height),colorSpace:space)
    }
    static func probe() -> Bool {
        guard let device=MTLCreateSystemDefaultDevice(),let renderer=ArcadeMetalSurface(device:device),
              let cmd=renderer.commands.makeCommandBuffer(),let bitmap=renderer.bitmap else { return false }
        let c=Canvas(bitmap)
        c.rect(0,0,960,540,0x000000); c.rect(0,0,480,270,0xFF0000); c.rect(480,0,480,270,0x00FF00)
        c.rect(0,270,480,270,0x0000FF); c.rect(480,270,480,270,0xFFFFFF)
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:128,height:72,mipmapped:false)
        desc.storageMode = .shared; desc.usage = [.shaderRead,.shaderWrite,.renderTarget]
        guard let texture=device.makeTexture(descriptor:desc),let image=bitmap.makeImage() else { return false }
        renderer.encode(image,to:texture,commands:cmd); cmd.commit(); cmd.waitUntilCompleted()
        guard cmd.status == .completed else { return false }
        var bytes = [UInt8](repeating:0,count:128*72*4)
        texture.getBytes(&bytes,bytesPerRow:128*4,from:MTLRegionMake2D(0,0,128,72),mipmapLevel:0)
        func pixel(_ x:Int,_ y:Int) -> String {
            let i=(y*128+x)*4
            return [bytes[i+2],bytes[i+1],bytes[i]].map { $0 > 200 ? "1":"0" }.joined()
        }
        let four=[pixel(32,18),pixel(96,18),pixel(32,54),pixel(96,54)]
        print("ARCADE_METAL quadrants=\(four)")
        return four == ["100","010","001","111"]
    }
    func present(game: any ArcadeGame) -> Bool {
        guard let ctx = bitmap, let drawable=surface.nextDrawable(), let cmd=commands.makeCommandBuffer() else { return false }
        ctx.clear(CGRect(x:0,y:0,width:960,height:540))
        ctx.saveGState(); game.draw(Canvas(ctx)); ctx.restoreGState()
        guard let cg=ctx.makeImage() else { return false }
        let target=drawable.texture
        encode(cg,to:target,commands:cmd)
        cmd.present(drawable); cmd.commit()
        return true
    }
}
