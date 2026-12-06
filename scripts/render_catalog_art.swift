import AppKit
import Foundation
// Artwork for the companion Old Games catalog, using the actual game captures.
let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
func color(_ n: Int) -> NSColor { NSColor(srgbRed: CGFloat(n >> 16 & 255)/255, green: CGFloat(n >> 8 & 255)/255, blue: CGFloat(n & 255)/255, alpha: 1) }
func box(_ r: NSRect, _ c: NSColor, _ radius: CGFloat = 0) {c.setFill();NSBezierPath(roundedRect:r,xRadius:radius,yRadius:radius).fill()}
func type(_ s:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ weight:NSFont.Weight,_ c:NSColor,_ mono:Bool=false) { (s as NSString).draw(at:NSPoint(x:x,y:y),withAttributes:[.font:mono ? NSFont.monospacedSystemFont(ofSize:size,weight:weight) : NSFont.systemFont(ofSize:size,weight:weight),.foregroundColor:c]) }
func img(_ name:String,_ r:NSRect,_ round:CGFloat=0,_ anchor:CGFloat=0.5) {
 guard let im=NSImage(contentsOf:base.appendingPathComponent(name)) else {fatalError(name)}
 let factor=max(r.width/im.size.width,r.height/im.size.height)
 let w=r.width/factor,h=r.height/factor
 let source=NSRect(x:(im.size.width-w)/2,y:(im.size.height-h)*anchor,width:w,height:h)
 NSGraphicsContext.saveGraphicsState();NSBezierPath(roundedRect:r,xRadius:round,yRadius:round).addClip()
 im.draw(in:r,from:source,operation:.sourceOver,fraction:1);NSGraphicsContext.restoreGraphicsState()
}
func export(_ name:String,_ w:Int,_ h:Int,_ draw:()->Void) {
 let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
 let ctx=NSGraphicsContext(bitmapImageRep:rep)!;NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=ctx;draw();ctx.flushGraphics();NSGraphicsContext.restoreGraphicsState()
 try! rep.representation(using:.png,properties:[:])!.write(to:base.appendingPathComponent("assets/"+name+".png"))
}
let paper=color(0xfff1df),red=color(0xff6345),gold=color(0xffc268),muted=color(0xbcaa98),dark=color(0x171413)
let all=["mario-combat","mario-combat-deluxe","super-smash-flash","mario-remix-boss","super-mario-rampage","gangster-bros"]
export("cover",900,1200) {
 box(NSRect(x:0,y:0,width:900,height:1200),dark)
 img("assets/AppIcon-1024.png",NSRect(x:130,y:492,width:640,height:640),86)
 type("A R C A D E   A R C H I V E",54,1118,22,.semibold,gold,true)
 box(NSRect(x:55,y:438,width:90,height:8),red,4)
 type("MARIO",52,300,120,.black,paper);type("COMBAT",50,169,132,.black,paper)
 type("马里奥战斗典藏",57,105,40,.bold,gold)
 type("06 GAMES    /    2003—2009",59,49,22,.medium,muted,true)
}
export("hero",1600,900) {
 box(NSRect(x:0,y:0,width:1600,height:900),dark)
 box(NSRect(x:52,y:79,width:6,height:740),red,3)
 type("M A R I O   /   C O M B A T",90,765,23,.semibold,gold,true)
 type("马里奥战斗",84,610,85,.black,paper)
 type("离线典藏",88,526,63,.heavy,paper)
 type("MARIO COMBAT",90,435,44,.black,red)
 type("六款 Flash 原作",92,317,32,.semibold,paper)
 type("原版与无限生命模式",92,260,31,.medium,muted)
 type("2003 — 2009",94,108,27,.medium,gold,true)
 let sx:CGFloat=682,sw:CGFloat=419,sh:CGFloat=216,gap:CGFloat=16
 for (i,id) in all.enumerated() {let col=CGFloat(i%2),row=CGFloat(i/2);let r=NSRect(x:sx+col*(sw+gap),y:601-row*(sh+gap),width:sw,height:sh)
   img("OriginalPlayer/frames/"+id+".png",r,14,0.34)
   box(NSRect(x:r.minX+10,y:r.maxY-38,width:43,height:27),color(0x231d1b),5)
   type(String(format:"%02d",i+1),r.minX+18,r.maxY-35,16,.bold,paper,true)
 }
}
print("Native catalog cover and hero rendered.")
