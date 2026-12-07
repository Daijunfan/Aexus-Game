import AppKit
import WebKit
import CryptoKit

enum CheckError:Error,CustomStringConvertible{
    case failed(String)
    var description:String{switch self{case .failed(let s):return s}}
}
func require(_ ok:Bool,_ detail:String)throws{if !ok{throw CheckError.failed(detail)}}
@MainActor
enum Diagnostics {
    static func png(_ size:NSSize,_ scale:Double,_ out:URL,_ paint:()->Void)throws {
        let w=Int(size.width*scale),h=Int(size.height*scale)
        guard w>0,h>0,w<=8192,h<=8192,let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0),let ctx=NSGraphicsContext(bitmapImageRep:rep)?.cgContext else{throw CheckError.failed("bitmap")}
        NSGraphicsContext.saveGraphicsState()
        ctx.translateBy(x:0,y:CGFloat(h));ctx.scaleBy(x:scale,y:-scale)
        let gc=NSGraphicsContext(cgContext:ctx,flipped:true);NSGraphicsContext.current=gc
        paint();ctx.flush();NSGraphicsContext.restoreGraphicsState()
        guard let data=rep.representation(using:.png,properties:[:])else{throw CheckError.failed("PNG")}
        try data.write(to:out,options:.atomic)
    }
    static func icon(_ out:URL,_ size:Int)throws{
        try png(NSSize(width:256,height:256),Double(size)/256,out){
            NSGraphicsContext.saveGraphicsState()
            let frame=NSRect(x:9,y:9,width:238,height:238)
            NSBezierPath(roundedRect:frame,xRadius:54,yRadius:54).addClip()
            Art.gradient(8,8,240,240,"203F54","0E2531")
            Art.ellipse(47,32,166,166,"355957");Art.ellipse(55,40,150,150,"F5AE70")
            for i in 0..<9{Art.box(48,111+Double(i*7),164,Double(i)*0.62+1,"B27D65")}
            for i in 0..<22{let x=Double(i*12),h=Double(13+(i*19)%38);Art.box(x,176-h,12,h,"354C55")}
            Art.scoped(0,0,1,1){Art.figure(V(90,229),0,-1,2.38,0.7,1);Art.figure(V(163,223),1,1,2.12,2.1,3)}
            Art.poly([V(12,219),V(245,219),V(245,247),V(12,247)],"182832",0.92)
            for x in [108.0,123.0,138.0]{Art.poly([V(x,234),V(x+6,223),V(x+13,223),V(x+7,234)],x==123 ? Art.mint:Art.ember)}
            let border=NSBezierPath(roundedRect:frame.insetBy(dx:1,dy:1),xRadius:53,yRadius:53);border.lineWidth=3;Art.color("9CAB9F",0.65).setStroke();border.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
    }
    static func combatSample(_ s:Surface,_ level:Int=0)throws {
        s.key(36,true);s.key(36,false)
        if level != 0{s.game.enter(level)}
        for _ in 0..<950{s.game.tick()}
        s.key(3,true);s.key(36,true)
        for _ in 0..<38{s.game.masks=s.keyBits;s.game.tick()}
        s.key(3,false);s.key(36,false);s.game.masks=s.keyBits
        try require(s.game.phase == .combat && !s.game.walkers.isEmpty,"live battle")
    }
    static func clearWave(_ g:Harbor)throws{
        g.masks=[16,16]
        for _ in 0..<(120*125) {if g.phase != .combat{break};g.tick()}
        try require(g.phase == .shop,"wave completion, stage "+String(g.stage))
    }
    static func snapshot(_ name:String,_ out:URL,_ scale:Double)throws{
        let g=Harbor(),s=Surface(game:g)
        switch name{
        case "lobby","cover":break
        case "combat","hero":try combatSample(s,name=="hero" ? 5:0)
        case "shop":g.start();try clearWave(g)
        case "keys","assist":
            g.start();g.assist.life=true;g.assist.ammo=true
            let v=Guide(name=="keys" ? .keys:.assist,g,false,5)
            let panel=SidePanel.make(v,maxHeight:v.bounds.height);defer{panel.close()}
            try require(!panel.isVisible && !panel.canBecomeKey && !panel.canBecomeMain && panel.styleMask.contains(.nonactivatingPanel),"nonactivating inspector")
            guard let frame=panel.contentView?.superview else{throw CheckError.failed("panel hierarchy")}
            frame.layoutSubtreeIfNeeded();frame.displayIfNeeded()
            let size=frame.bounds.size
            guard let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(size.width*scale),pixelsHigh:Int(size.height*scale),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)else{throw CheckError.failed("panel bitmap")}
            rep.size=size;frame.cacheDisplay(in:frame.bounds,to:rep)
            guard let bytes=rep.representation(using:.png,properties:[:])else{throw CheckError.failed("panel capture")}
            try bytes.write(to:out,options:.atomic);return
        default:throw CheckError.failed("unknown scene")
        }
        try png(s.bounds.size,scale,out){s.draw(s.bounds)}
    }
    static func checkNative()throws->[String:Any]{
        let g=Harbor(),s=Surface(game:g);g.start()
        let id=g.run,starts=g.heroes.map(\.pos)
        for k:UInt16 in [2,124,3,36]{s.key(k,true)}
        for _ in 0..<60{g.masks=s.keyBits;g.tick()}
        try require(zip(g.heroes,starts).allSatisfy{$0.pos.x>$1.x && $0.shots>0},"two players move/fire")
        for k:UInt16 in [2,124,3,36]{s.key(k,false)}
        try require(s.keyBits==[0,0],"key release")
        let normal=g.heroes.map{$0.rounds[0]}
        g.assist.ammo=true;g.masks=[16,16];for _ in 0..<130{g.tick()}
        try require(g.heroes.map{$0.rounds[0]}==normal,"ammo held")
        g.assist.ammo=false;for _ in 0..<40{g.tick()}
        try require(zip(g.heroes,normal).allSatisfy{$0.rounds[0]<$1},"ammo normal")
        g.assist.life=true;g.masks=[0,0];g.walkers=[Walker(pos:g.heroes[0].pos,kind:0,hp:48,id:900)]
        let hp=g.heroes[0].hp
        for _ in 0..<100{g.tick()}
        try require(g.heroes[0].hp==hp,"life on")
        g.assist.life=false;for _ in 0..<10{g.tick()};try require(g.heroes[0].hp<hp,"life off")
        g.enter(0);g.assist.life=true;try clearWave(g)
        let purse=g.wallet
        g.assist.cash=true;g.shopPlayer=1;try require(g.purchase(3) && g.wallet==purse,"free shop")
        g.assist.cash=false;try require(g.purchase(4) && g.wallet==purse-70,"paid shop")
        try require(!g.heroes[0].owns[3] && g.heroes[1].owns[3],"independent inventory")
        let bank=g.wallet;g.enter(3);try require(g.wallet==bank && g.heroes[1].owns[3] && g.run==id,"live stage select")
        g.enter(1)
        for n in 1...5{try require(g.stage==n,"campaign order");try clearWave(g);g.advance()}
        try require(g.phase == .rescued,"last extraction")
        let death=Harbor();death.start()
        for _ in 0..<(120*180) where death.phase == .combat{death.tick()}
        try require(death.phase == .fallen,"defeat")
        let rescue=Harbor();rescue.start();rescue.heroes[0].hp=0;rescue.heroes[1].pos=rescue.heroes[0].pos
        for _ in 0..<190{rescue.tick()};try require(rescue.heroes[0].hp>0,"partner rescue")
        return ["ticks":g.ticks,"campaignStages":6,"finalState":"rescued","singleRun":g.run,"paidUpgrade":70,"p2Rifle":g.heroes[1].owns[3],"bothFired":true,"rescue":true,"defeat":true]
    }
    static func checkMovie(_ resources:URL,_ capture:URL?=nil,edition:String="boxhead",scale:Double=2)async throws->[String:Any]{
        let original=try Data(contentsOf:resources.appendingPathComponent("editions/"+edition+"/original.swf"))
        let digest=SHA256.hash(data:original).map{String(format:"%02x",$0)}.joined()
        try require(digest==(edition=="fombies" ? "c40e72ba121f5eaed9b40fd60a6c5da94d5ce76e807ed2cc9a275af74fbaa310":"34ff145d96891ddea20278700c8b1fb6fd6273ca0e71b73d8bdf0df183fdbece"),"publisher SHA-256")
        let frame=NSRect(x:0,y:0,width:800,height:600)
        let window=NSWindow(contentRect:frame,styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false
        let view=OriginalGameView(frame:frame,resources:resources,offscreen:true,startMuted:true,edition:edition)
        window.contentView=view
        defer{window.contentView=nil;window.close()}
        let deadline=Date().addingTimeInterval(65)
        var state="",ready=false
        while Date()<deadline {
            try await Task.sleep(for:.milliseconds(100))
            state=(try? await view.evaluateJavaScript("window.duoHost?.state?.() ?? ''") as? String) ?? ""
            let f=state.components(separatedBy:"|")
            if edition=="fombies"{ready=f.count==11 && f[6]=="battle" && f[10].contains(",10,")}
            else{ready=state.contains("ROOM_Single_0001") && f.filter({$0.contains("pistol")}).count==2}
            if ready{break}
        }
        try require(ready,"WebKit "+edition+" did not reach two-player combat: "+state)
        let token=state.components(separatedBy:"|")[0]
        for bits in [7,0] {
            let v=try await view.evaluateJavaScript("window.duoHost.flags(\(bits))") as? NSNumber
            try require(v?.intValue==bits,"WebKit live assist bridge")
        }
        let result=try await view.evaluateJavaScript("({state:window.duoHost.state(),loads:window.duoHost.loadCount,errors:window.duoDiagnostics})") as? [String:Any]
        try require(result?["loads"] as? Int==1 && (result?["state"] as? String)?.hasPrefix(token+"|")==true,"WebKit session continuity")
        let errors=result?["errors"] as? [String] ?? ["undefined"];try require(errors.isEmpty,"WebKit diagnostics "+errors.prefix(5).joined(separator:" / "))
        if let capture{
            try await Task.sleep(for:.milliseconds(1150))
            let cfg=WKSnapshotConfiguration();cfg.rect=frame;cfg.snapshotWidth=NSNumber(value:frame.width*scale/(window.backingScaleFactor))
            let im=try await view.takeSnapshot(configuration:cfg)
            guard let data=im.tiffRepresentation,let b=NSBitmapImageRep(data:data),let png=b.representation(using:.png,properties:[:])else{throw CheckError.failed("WebKit screenshot")}
            try png.write(to:capture)
        }
        return ["publisherSHA256":digest,"state":state,"loads":1,"errors":errors]
    }
}
