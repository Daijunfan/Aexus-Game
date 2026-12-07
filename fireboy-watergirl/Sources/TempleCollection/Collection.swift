import AppKit
import CryptoKit

struct Edition {
    let id: Int, title: String, english: String
    static let all = [
        Edition(id:1,title:"森林神庙",english:"The Forest Temple"),Edition(id:2,title:"光明神庙",english:"The Light Temple"),
        Edition(id:3,title:"冰冻神庙",english:"The Ice Temple"),Edition(id:4,title:"水晶神庙",english:"The Crystal Temple"),
        Edition(id:5,title:"元素神庙",english:"Elements"),Edition(id:6,title:"童话神庙",english:"Fairy Tales")
    ]
    var format: String { id <= 4 ? "Flash" : "HTML5" }
}
let resources = Bundle.main.resourceURL ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let archive = resources.appendingPathComponent("OriginalPlayer")
let gallery = resources.appendingPathComponent("assets")
func hashFile(_ url: URL) throws -> String {
    SHA256.hash(data:try Data(contentsOf:url,options:.mappedIfSafe)).map {String(format:"%02x",$0)}.joined()
}
func auditFiles() throws -> Int {
    let hashes=try JSONDecoder().decode([String:String].self,from:Data(contentsOf:resources.appendingPathComponent("checksums.json")))
    for (file, expected) in hashes where try hashFile(resources.appendingPathComponent(file)) != expected {
        throw NSError(domain:"Archive",code:1,userInfo:[NSLocalizedDescriptionKey:"Checksum mismatch: "+file])
    }
    return hashes.count
}
func json(_ value:Any)->String { (try? String(data:JSONSerialization.data(withJSONObject:value,options:[.sortedKeys]),encoding:.utf8)) ?? "{}" }
let paper=NSColor(calibratedRed:0.92,green:0.91,blue:0.83,alpha:1)
let subdued=NSColor(calibratedRed:0.66,green:0.71,blue:0.66,alpha:1)
let ink=NSColor(calibratedRed:0.075,green:0.106,blue:0.094,alpha:1)
let cardColor=NSColor(calibratedRed:0.116,green:0.151,blue:0.130,alpha:1)

func label(_ value:String,_ size:CGFloat,_ weight:NSFont.Weight,_ color:NSColor,_ frame:NSRect,serif:Bool=false) {
    let f = serif ? (NSFont(name:"Songti SC Bold",size:size) ?? NSFont.systemFont(ofSize:size,weight:weight)) : .systemFont(ofSize:size,weight:weight)
    (value as NSString).draw(in:frame,withAttributes:[.font:f,.foregroundColor:color])
}
class PaperView:NSView {
    override var isFlipped:Bool { true }
    override func draw(_ dirtyRect:NSRect) { ink.setFill();bounds.fill() }
}
final class Lobby:PaperView {
    var choose:((Int)->Void)?
    var selection=0
    let covers = Edition.all.map{NSImage(contentsOf:gallery.appendingPathComponent("\($0.id)-title.png"))}
    override var acceptsFirstResponder:Bool {true}
    func card(_ i:Int)->NSRect {
        let gap:CGFloat=15, side:CGFloat=30, top:CGFloat=102
        let w=(bounds.width-2*side-gap*2)/3, h=(bounds.height-top-27-gap)/2
        return NSRect(x:side+CGFloat(i%3)*(w+gap),y:top+CGFloat(i/3)*(h+gap),width:w,height:h)
    }
    override func draw(_ dirtyRect:NSRect){
        super.draw(dirtyRect)
        label("森林冰火人",34,.bold,paper,NSRect(x:30,y:15,width:260,height:53),serif:true)
        label("神庙典藏合集",19,.medium,paper,NSRect(x:215,y:34,width:205,height:34))
        label("Oslo Albet  ·  Fireboy & Watergirl",13,.regular,subdued,NSRect(x:32,y:67,width:360,height:26))
        for (i,e) in Edition.all.enumerated(){
            let r=card(i), outline=NSBezierPath(roundedRect:r,xRadius:10,yRadius:10)
            cardColor.setFill();outline.fill()
            let area=NSRect(x:r.minX+1,y:r.minY+1,width:r.width-2,height:r.height-64)
            NSGraphicsContext.saveGraphicsState();outline.addClip();NSColor.black.setFill();area.fill()
            if let im=covers[i] {
                let ratio=min(area.width/im.size.width,area.height/im.size.height)
                let sz=NSSize(width:im.size.width*ratio,height:im.size.height*ratio)
                im.draw(in:NSRect(x:area.midX-sz.width/2,y:area.midY-sz.height/2,width:sz.width,height:sz.height),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:[.interpolation:NSImageInterpolation.high.rawValue])
            }
            NSGraphicsContext.restoreGraphicsState()
            label("\(e.id)   \(e.title)",20,.semibold,paper,NSRect(x:r.minX+14,y:area.maxY+6,width:r.width-30,height:32))
            label(e.english,12,.regular,subdued,NSRect(x:r.minX+15,y:r.maxY-23,width:r.width-100,height:20))
            label(e.format,11,.medium,subdued,NSRect(x:r.maxX-56,y:r.maxY-23,width:50,height:20))
            (i==selection ? NSColor(calibratedRed:0.86,green:0.70,blue:0.36,alpha:1):NSColor.white.withAlphaComponent(0.14)).setStroke()
            outline.lineWidth=i==selection ? 2:1;outline.stroke()
        }
    }
    override func mouseDown(with event:NSEvent) {
        let p=convert(event.locationInWindow,from:nil)
        if let i=(0..<6).first(where:{card($0).contains(p)}) {selection=i;needsDisplay=true;choose?(i+1)}
    }
    override func keyDown(with event:NSEvent) {
        switch event.keyCode {case 123:selection=(selection+5)%6;case 124:selection=(selection+1)%6;case 125,126:selection=(selection+3)%6;case 36,76:choose?(selection+1);default:super.keyDown(with:event);return};needsDisplay=true
    }
}
final class Guide:PaperView {
    override func draw(_ dirtyRect:NSRect){
        super.draw(dirtyRect);let w=bounds.width-44
        label("双人操作",26,.bold,paper,NSRect(x:22,y:20,width:w,height:42),serif:true)
        let rows=[("火娃","←  →  移动       ↑  跳跃","手柄 1  ·  方向键 / 左摇杆，A 跳跃"),("冰娃","A   D  移动       W  跳跃","手柄 2  ·  方向键 / 左摇杆，A 跳跃"),("童话神庙","按住鼠标拖动精灵","用对应颜色的精灵点灯或拨动机关。"),("游戏选项","⌘1  大厅       ⌘/  键位","顶栏可切换无敌或解锁本作地图。")]
        for (i,row) in rows.enumerated(){
            let y=CGFloat(74+i*87)
            NSColor.white.withAlphaComponent(0.15).setFill();NSRect(x:22,y:y-7,width:w,height:1).fill()
            let c=i==0 ? NSColor.systemOrange:i==1 ? NSColor.systemTeal:subdued
            label(row.0,12,.semibold,c,NSRect(x:22,y:y,width:w,height:20))
            label(row.1,16,.semibold,paper,NSRect(x:22,y:y+21,width:w,height:26))
            label(row.2,12,.regular,subdued,NSRect(x:22,y:y+47,width:w,height:24))
        }
    }
}
final class GuidePanel:NSPanel {override var canBecomeKey:Bool{false};override var canBecomeMain:Bool{false}}
func capture(_ view:NSView,to url:URL,scale:Int=2)throws{
    let s=view.bounds.size,w=Int(s.width)*scale,h=Int(s.height)*scale
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    rep.size=s
    let ctx=NSGraphicsContext(bitmapImageRep:rep)!
    view.displayIfNeeded();NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=ctx
    view.displayIgnoringOpacity(view.bounds,in:ctx);NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using:.png,properties:[:])!.write(to:url)
}
