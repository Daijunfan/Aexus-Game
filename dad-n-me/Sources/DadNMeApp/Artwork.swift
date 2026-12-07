import AppKit
@MainActor
enum Artwork {
    static func write(_ image:CGImage,to url:URL) throws {
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
        guard let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else{throw GameError("PNG 编码失败")}
        try data.write(to:url,options:.atomic)
    }
    static func bitmap(width:Int,height:Int,draw:()throws->Void) throws -> CGImage {
        guard let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:height,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:width*4,bitsPerPixel:32),
              let context=NSGraphicsContext(bitmapImageRep:rep) else{throw GameError("无法创建离屏画布")}
        NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=context
        defer{NSGraphicsContext.restoreGraphicsState()}
        context.imageInterpolation = .high;try draw()
        guard let result=rep.cgImage else{throw GameError("无法读取离屏画布")};return result
    }
    static func icon(to url:URL,size:Int) throws {
        let character=try GameResources.root().appendingPathComponent("assets/character.png")
        guard let image=NSImage(contentsOf:character) else{throw GameError("缺少原版角色图像")}
        let result=try bitmap(width:size,height:size){
            let c=NSGraphicsContext.current!.cgContext;c.scaleBy(x:CGFloat(size)/1024,y:CGFloat(size)/1024)
            let tile=NSBezierPath(roundedRect:NSRect(x:68,y:68,width:888,height:888),xRadius:190,yRadius:190)
            NSGraphicsContext.saveGraphicsState()
            let shadow=NSShadow();shadow.shadowColor=NSColor.black.withAlphaComponent(0.45);shadow.shadowBlurRadius=30;shadow.shadowOffset=NSSize(width:0,height:-12);shadow.set()
            NSColor(calibratedRed:0.12,green:0.06,blue:0.2,alpha:1).setFill();tile.fill()
            NSGraphicsContext.restoreGraphicsState();tile.addClip()
            NSGradient(colors:[NSColor(calibratedRed:0.13,green:0.065,blue:0.23,alpha:1),NSColor(calibratedRed:0.43,green:0.20,blue:0.69,alpha:1)])!.draw(in:tile,angle:45)
            NSColor(calibratedRed:0.68,green:0.42,blue:1,alpha:0.17).setFill()
            NSBezierPath(ovalIn:NSRect(x:120,y:125,width:780,height:780)).fill()
            let height:CGFloat=790,width=height*image.size.width/image.size.height
            image.draw(in:NSRect(x:(1024-width)/2,y:110,width:width,height:height),from:.zero,operation:.sourceOver,fraction:1)
            NSColor.white.withAlphaComponent(0.25).setStroke();tile.lineWidth=3;tile.stroke()
        }
        try write(result,to:url)
    }
    static func capture(_ view:NSView,to url:URL,scale:Int=2) throws {
        let window=NSWindow(contentRect:view.bounds,styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false;window.contentView=view
        view.layoutSubtreeIfNeeded()
        defer{window.contentView=nil;window.close()}
        let size=view.bounds.size
        guard let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(size.width)*scale,pixelsHigh:Int(size.height)*scale,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0) else{throw GameError("无法创建界面截图")}
        rep.size=size;view.cacheDisplay(in:view.bounds,to:rep)
        guard let image=rep.cgImage else{throw GameError("无法生成界面截图")};try write(image,to:url)
    }
    static func renderUI(to url:URL) throws {
        let surface=GameSurface()
        let preview=NSImageView();preview.image=NSImage(contentsOf:try GameResources.root().appendingPathComponent("assets/hero.png"));preview.imageScaling = .scaleProportionallyUpOrDown
        surface.game=preview;try capture(surface,to:url)
        try capture(GameControls.panel(),to:url.deletingPathExtension().appendingPathExtension("controls.png"))
    }
    static func archivedScene(_ scene:String,to url:URL,scale:Int) throws {
        let files=["title":"title.png","street":"shot3.png","boss":"shot4.png"]
        guard let file=files[scene],let image=NSImage(contentsOf:try GameResources.root().appendingPathComponent("assets/"+file)) else{throw GameError("场景图片不可用")}
        try write(bitmap(width:640*scale,height:480*scale){image.draw(in:NSRect(x:0,y:0,width:640*scale,height:480*scale))},to:url)
    }
}
