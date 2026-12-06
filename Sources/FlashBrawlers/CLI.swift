import AppKit
import SwiftUI
import CryptoKit
import Foundation

enum Failure: Error, CustomStringConvertible {
    case check(String)
    var description:String { switch self {case .check(let s): return s} }
}
@MainActor enum Diagnostics {
    static func writePNG(_ image:CGImage,_ url:URL) throws {
        let rep=NSBitmapImageRep(cgImage:image)
        guard let png=rep.representation(using:.png,properties:[:]) else {throw Failure.check("PNG 编码失败")}
        try png.write(to:url,options:.atomic)
    }
    static func draw<V:View>(_ view:V,size:CGSize,scale:CGFloat,to url:URL)throws {
        let renderer=ImageRenderer(content:view.frame(width:size.width,height:size.height).environment(\.colorScheme,.dark))
        renderer.scale=scale
        guard let image=renderer.cgImage else {throw Failure.check("视图绘制失败")}
        try writePNG(image,url)
    }
    static func captureView(_ view:NSView,size:CGSize,to url:URL)throws {
        let host=NSWindow(contentRect:NSRect(origin:.zero,size:size),styleMask:[.borderless],backing:.buffered,defer:false)
        host.contentView=view;view.frame=NSRect(origin:.zero,size:size);view.layoutSubtreeIfNeeded()
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(size.width*2),pixelsHigh:Int(size.height*2),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        rep.size=size;view.cacheDisplay(in:view.bounds,to:rep)
        guard let png=rep.representation(using:.png,properties:[:]) else {throw Failure.check("离屏绘制失败")}
        try png.write(to:url)
    }
    static func state(_ v:GameView)async throws->[String] {
        let value=try await v.invoke("return window.brawler?.ready ? brawler.state() : ''") as? String ?? ""
        return value.components(separatedBy:"|")
    }
    static func findScroll(_ view:NSView) -> NSScrollView? {
        if let scroll=view as? NSScrollView {return scroll}
        for child in view.subviews {if let scroll=findScroll(child){return scroll}}
        return nil
    }
    static func selfTest(_ data:CollectionData) async throws {
        let fm=FileManager.default
        let checks=try String(contentsOf:data.root.appendingPathComponent("SHA256SUMS"),encoding:.utf8)
        var count=0
        for line in checks.split(separator:"\n") {
            let fields=String(line).components(separatedBy:"  ")
            guard fields.count==2,!fields[1].contains(".."),fm.fileExists(atPath:data.root.appendingPathComponent(fields[1]).path) else {throw Failure.check("资源清单损坏")}
            let bytes=try Data(contentsOf:data.root.appendingPathComponent(fields[1]),options:.mappedIfSafe)
            let digest=SHA256.hash(data:bytes).map{String(format:"%02x",$0)}.joined()
            guard digest==fields[0] else{throw Failure.check("SHA-256 错误 "+fields[1])}
            count+=1
        }
        let host=GameWindow(data,offscreen:true)
        defer{host.web?.dispose()}
        for game in data.games {
            host.play(game);guard let v=host.web else{throw Failure.check("WKWebView 创建失败")}
            let deadline=Date().addingTimeInterval(35)
            while !host.state.ready && Date()<deadline{try await Task.sleep(nanoseconds:100_000_000)}
            guard host.state.ready else{ let e=try? await v.invoke("return [location.href,window.brawler?.error,document.body?.innerText,typeof window.RufflePlayer?.newest].join(' ')");throw Failure.check(game.id+" 桥接超时 "+String(describing:e)) }
            let initialDeadline=Date().addingTimeInterval(30)
            var entered=false
            repeat {
                try await Task.sleep(nanoseconds:150_000_000)
                let initial=try await state(v)
                entered=initial.count>=14 && initial[12]=="0" && (Double(initial[2]) ?? 0)>0 && Double(initial[6])?.isFinite==true
            } while !entered && Date()<initialDeadline
            guard entered else {throw Failure.check(game.id+" 大厅直接进入战斗失败")}
            if game.versus {
                let started=try await v.invoke("return await brawler.stage(0,true)") as? Bool ?? false
                guard started else{throw Failure.check(game.id+" 选关未确认")}
            }
            let enter=Date().addingTimeInterval(30);var sample:[String]=[]
            repeat {
                try await Task.sleep(nanoseconds:180_000_000);sample=try await state(v)
                if sample.count>=13,let hp=Double(sample[2]),hp.isFinite,hp>0,Double(sample[6])?.isFinite==true{break}
            }while Date()<enter
            guard sample.count>=13,Double(sample[2])?.isFinite==true,Double(sample[6])?.isFinite==true else{throw Failure.check(game.id+" 未进入战斗 "+sample.joined(separator:"|"))}
            for key in (game.versus ? ["hp1","meter1","ko1","hp2","meter2","ko2"]:["hp1","meter1","ko1"]) {
                for enabled in [true,false] {
                    let value=try await v.invoke("return await brawler.flag(k,e)",["k":key,"e":enabled]) as? Bool
                    guard value==enabled else{throw Failure.check(game.id+" 无指令确认 "+key)}
                }
            }
            host.showGuide()
            host.panel.contentView?.layoutSubtreeIfNeeded()
            host.panel.setContentSize(NSSize(width:345,height:300))
            guard let content=host.panel.contentView else {throw Failure.check("缺少出招面板")}
            content.layoutSubtreeIfNeeded()
            guard let scroll=findScroll(content),let document=scroll.documentView else {throw Failure.check("找不到出招表滚动视图")}
            let y=scroll.contentView.bounds.origin.y
            document.scroll(NSPoint(x:0,y:y+75))
            guard abs(scroll.contentView.bounds.origin.y-y)>1 else{throw Failure.check(game.id+" 出招表未滚动")}

            let afterScroll=try await state(v)
            let baseline=afterScroll.count>=14 ? Int(afterScroll[13]) ?? -1 : -1
            let progressDeadline=Date().addingTimeInterval(4)
            var finalFrame = baseline
            repeat {
                try await Task.sleep(nanoseconds:120_000_000)
                let observation=try await state(v)
                if observation.count>=14 {finalFrame=Int(observation[13]) ?? -1}
            } while finalFrame<=baseline && Date()<progressDeadline
            let loads=try await v.invoke("return brawler.loads") as? Int
            let separate = !host.window.frame.intersects(host.panel.frame)
            guard baseline>=0,finalFrame>baseline,loads==1,!host.panel.canBecomeKey,separate else {
                throw Failure.check("\(game.id) 出招窗检测失败 frames=\(baseline)→\(finalFrame) loads=\(String(describing:loads)) separate=\(separate)")
            }
            print("PASS \(game.id) · WKWebView/Ruffle · hp=\(sample[2]) · frames \(baseline)→\(finalFrame) · loads=1")

        }
        print("PASS \(data.games.count) 款，\(count) 个本地文件 SHA-256")
    }
}
@main @MainActor struct FlashBrawlers {
    static var retained:GameWindow?
    static func main() {
        let args=Array(CommandLine.arguments.dropFirst())
        let app=NSApplication.shared
        do {
            let data=try CollectionData()
            if args.isEmpty {
                app.setActivationPolicy(.regular);let host=GameWindow(data);retained=host
                let menu=NSMenu(),item=NSMenuItem();menu.addItem(item);let sub=NSMenu();sub.addItem(withTitle:"退出 Flash Brawlers",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q");item.submenu=sub;app.mainMenu=menu
                host.window.makeKeyAndOrderFront(nil);app.activate(ignoringOtherApps:true);app.run();return
            }
            app.setActivationPolicy(.prohibited)
            if args==["--self-test"] {
                Task { do { try await Diagnostics.selfTest(data);exit(0) } catch {fputs("\(error)\n",stderr);exit(1)} }
                app.run();return
            }
            if args==["list"] {for g in data.games{print("\(g.id)  \(g.title)  \(g.players)P")};return}
            func option(_ key:String)->String? { guard let i=args.firstIndex(of:key),args.indices.contains(i+1) else{return nil};return args[i+1] }
            if args.first=="snapshot",let scene=option("--scene"),let out=option("--out") {
                let dest=URL(fileURLWithPath:out),s=Session(data)
                if scene=="lobby" {try Diagnostics.captureView(NSHostingView(rootView:Lobby(state:s)),size:CGSize(width:1000,height:700),to:dest)}
                else if scene.hasPrefix("guide-"),let g=data.games.first(where:{$0.id==String(scene.dropFirst(6))}) {try Diagnostics.captureView(NSHostingView(rootView:Guide(game:g)),size:CGSize(width:350,height:730),to:dest)}
                else if let g=data.games.first(where:{$0.id==scene}) {try Data(contentsOf:data.root.appendingPathComponent("movies/\(g.id)/cover.png")).write(to:dest)}
                else {throw Failure.check("未知场景 "+scene)}
                return
            }
            if args.first=="render-icon",let out=option("--out") {let size=Int(option("--size") ?? "1024") ?? 0;guard (16...2048).contains(size) else{throw Failure.check("图标尺寸范围为 16–2048")};try Diagnostics.draw(Emblem(),size:CGSize(width:size,height:size),scale:1,to:URL(fileURLWithPath:out));return}
            if args==["--help"] {print("flash-brawlers [list | --self-test | snapshot --scene lobby|guide-ID|ID --out FILE | render-icon --out FILE --size 1024]");return}
            throw Failure.check("未知参数，请使用 --help")
        } catch {fputs("\(error)\n",stderr);exit(1)}
    }
}
