import AppKit
import WebKit

let arguments = Array(CommandLine.arguments.dropFirst())
func option(_ name:String)->String? {guard let i=arguments.firstIndex(of:name),i+1<arguments.count else{return nil};return arguments[i+1]}
func fail(_ text:String)->Never {FileHandle.standardError.write(Data((text+"\n").utf8));exit(1)}
let requested=option("--edition").flatMap(Int.init)
if arguments.contains("--edition") && !(1...6).contains(requested ?? 0){fail("作品编号须为 1–6")}
let app=NSApplication.shared
let mode=arguments.first ?? "launch"
let diagnostic=mode=="--self-test"
let guideSize=NSSize(width:318,height:428)

@MainActor final class Console:NSObject,NSApplicationDelegate,NSWindowDelegate {
    var win:NSWindow!, panel:GuidePanel?, player:Player?, lobby:Lobby?
    var shield=NSButton(), unlockButton=NSButton(), titleLabel=NSTextField(), banner=NSTextField()
    var diagnostics=[Int](), results=[[String:Any]](),deadline=Date(),pending=false,current=0
    var diagnosticStarted=false
    var inspector:Timer?,showShieldOnStart=false
    func applicationDidFinishLaunching(_ note:Notification){
        win=NSWindow(contentRect:NSRect(x:0,y:0,width:1000,height:710),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        win.isReleasedWhenClosed=false;win.title="森林冰火人 · 神庙典藏合集";win.delegate=self;win.minSize=NSSize(width:680,height:520);win.backgroundColor=ink
        if diagnostic {
            do{let count=try auditFiles();print("SHA-256 verified \(count) bundled files")}catch{fail(error.localizedDescription)}
            diagnostics=requested.map{[$0]} ?? Array(1...6);nextTest();return
        }
        if mode=="native-capture" {
            guard let dir=option("--out") else{fail("native-capture --out DIRECTORY")}
            do{
                let folder=URL(fileURLWithPath:dir);try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
                let home=Lobby(frame:NSRect(x:0,y:0,width:1000,height:710));win.contentView=home
                try capture(home,to:folder.appendingPathComponent("lobby.png"))
                let guide=Guide(frame:NSRect(origin:.zero,size:guideSize));let p=createPanel();p.contentView=guide
                try capture(guide,to:folder.appendingPathComponent("guide.png"));exit(0)
            }catch{fail(error.localizedDescription)}
        }
        installMenu();home();win.center()
        if let n=requested {showShieldOnStart=arguments.contains("--invincible");play(n)}
        win.makeKeyAndOrderFront(nil);app.activate(ignoringOtherApps:true)
    }
    func installMenu(){
        let bar=NSMenu();let group=NSMenuItem();bar.addItem(group);let m=NSMenu();group.submenu=m
        for (t,k,a) in [("神庙大厅","1",#selector(home)),("键位与说明","/",#selector(guide)),("退出","q",#selector(quit))] {
            let item=NSMenuItem(title:t,action:a,keyEquivalent:k);item.target=self;m.addItem(item)
        }
        app.mainMenu=bar
    }
    func stop(){inspector?.invalidate();inspector=nil;player?.closePlayer();player=nil}
    @objc func quit(){app.terminate(nil)}
    @objc func home(){
        stop();current=0;let v=Lobby(frame:win.contentView!.bounds);v.choose={[weak self] in self?.play($0)};win.contentView=v;lobby=v;win.makeFirstResponder(v);win.title="森林冰火人 · 神庙典藏合集"
    }
    func button(_ text:String,_ action:Selector)->NSButton{let b=NSButton(title:text,target:self,action:action);b.bezelStyle = .rounded;return b}
    func play(_ n:Int){
        stop();current=n;lobby=nil
        let view=NSView(frame:win.contentView!.bounds), web=Player(n,diagnostic:false);player=web
        let bar=NSStackView();bar.orientation = .horizontal;bar.spacing=9
        titleLabel=NSTextField(labelWithString:Edition.all[n-1].title);titleLabel.font = .boldSystemFont(ofSize:15)
        let spacer=NSView();spacer.setContentHuggingPriority(.init(1),for:.horizontal)
        shield=NSButton(checkboxWithTitle:"冰火无敌",target:self,action:#selector(toggle));shield.isEnabled=false
        unlockButton=button("解锁本作全关",#selector(unlock));unlockButton.isEnabled=false
        for v in [button("‹  大厅",#selector(home)),titleLabel,spacer,shield,unlockButton,button("键位  ⌘/",#selector(guide))] as [NSView]{bar.addArrangedSubview(v)}
        view.addSubview(bar);view.addSubview(web);bar.translatesAutoresizingMaskIntoConstraints=false;web.translatesAutoresizingMaskIntoConstraints=false
        NSLayoutConstraint.activate([bar.leadingAnchor.constraint(equalTo:view.leadingAnchor,constant:12),bar.trailingAnchor.constraint(equalTo:view.trailingAnchor,constant:-12),bar.topAnchor.constraint(equalTo:view.topAnchor),bar.heightAnchor.constraint(equalToConstant:46),web.leadingAnchor.constraint(equalTo:view.leadingAnchor),web.trailingAnchor.constraint(equalTo:view.trailingAnchor),web.topAnchor.constraint(equalTo:bar.bottomAnchor),web.bottomAnchor.constraint(equalTo:view.bottomAnchor)])
        win.contentView=view;win.title="\(n) · \(Edition.all[n-1].title)";win.makeFirstResponder(web)
        inspector=Timer.scheduledTimer(timeInterval:0.25,target:self,selector:#selector(checkControls),userInfo:nil,repeats:true)
    }
    @objc func checkControls(){
        guard let web=player else{return}
            web.evaluateJavaScript("Boolean(window.temple?.status()?.total)"){[weak self,weak web] v,_ in
                guard let self,let web,self.player===web,v as? Bool==true else{return}
                self.inspector?.invalidate();self.inspector=nil;self.shield.isEnabled=true;self.unlockButton.isEnabled=true
                if self.showShieldOnStart{self.showShieldOnStart=false;self.shield.state = .on;self.toggle()}
            }
    }
    @objc func toggle(){guard let web=player else{return};let on=shield.state == .on;web.evaluateJavaScript("temple.setShield(\(on))"){[weak self,weak web] value,_ in guard let self,let web,self.player===web else{return};self.shield.state=value as? Bool==true ? .on:.off;self.win.makeFirstResponder(web)}}
    @objc func unlock(){guard let web=player else{return};web.evaluateJavaScript("temple.unlock()"){[weak self,weak web] value,error in guard let self,let web,self.player===web else{return};if let n=value as? Int,n>0{self.unlockButton.title="已解锁 \(n) 个节点"}else{self.unlockButton.title="重试解锁"};self.win.makeFirstResponder(web)}}
    func createPanel()->GuidePanel{
        let p=GuidePanel(contentRect:NSRect(origin:.zero,size:guideSize),styleMask:[.titled,.closable,.nonactivatingPanel],backing:.buffered,defer:false)
        p.title="键位与说明";p.isReleasedWhenClosed=false;p.becomesKeyOnlyIfNeeded=true;p.isFloatingPanel=false;p.hidesOnDeactivate=false;p.contentView=Guide(frame:NSRect(origin:.zero,size:guideSize));return p
    }
    @objc func guide(){
        if panel==nil {panel=createPanel()};guard let p=panel else{return}
        if p.isVisible {p.orderOut(nil);return}
        let screen=win.screen?.visibleFrame ?? NSScreen.main!.visibleFrame
        let gap:CGFloat=8;var f=win.frame
        if f.maxX+gap+p.frame.width>screen.maxX && f.minX-gap-p.frame.width<screen.minX {
            f.size.width=min(f.width,screen.width-p.frame.width-gap);f.origin.x=screen.minX;win.setFrame(f,display:true)
        }
        let x=f.maxX+gap+p.frame.width<=screen.maxX ? f.maxX+gap:f.minX-gap-p.frame.width
        p.setFrameTopLeftPoint(NSPoint(x:x,y:min(f.maxY,screen.maxY)));p.orderFront(nil)
    }
    func nextTest(){
        stop()
        if diagnostics.isEmpty {print(json(["pass":true,"editions":results]));exit(0)}
        current=diagnostics.removeFirst();let web=Player(current,diagnostic:true);player=web;win.contentView=web;deadline=Date().addingTimeInterval(52);pending=false;diagnosticStarted=false
        inspector=Timer.scheduledTimer(timeInterval:0.2,target:self,selector:#selector(check),userInfo:nil,repeats:true)
    }
    @objc func check(){
        guard let web=player else{return}
        if Date()>deadline{fail("WKWebView edition \(current): title timeout")}
        guard !pending else{return};pending=true
        web.evaluateJavaScript("JSON.stringify({s:window.temple?.status(),r:window.nativeResult,e:window.templeErrors||[]})"){[weak self,weak web] val,err in
            guard let self,let web,self.player===web else{return};self.pending=false
            guard let str=val as? String,let obj=(try? JSONSerialization.jsonObject(with:Data(str.utf8))) as? [String:Any] else{return}
            if let errors=obj["e"] as? [String],!errors.isEmpty{fail("WKWebView edition \(self.current): \(errors)")}
            if let r=obj["r"] as? [String:Any] {
                if let error=r["error"] as? String{fail("WKWebView edition \(self.current): \(error)")}
                self.results.append(r.merging(["edition":self.current]){v,_ in v});self.nextTest();return
            }
            guard !self.diagnosticStarted,let state=obj["s"] as? [String:Any],state["scene"] as? String=="title" else{return}
            self.diagnosticStarted=true;web.evaluateJavaScript("void nativeCheck(\(self.current))")
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
    func windowWillClose(_ n:Notification){panel?.orderOut(nil);stop()}
}
func copyImage(_ source:URL,_ destination:URL,_ size:Int?)throws{
    if let size {
        guard size>0,size<=4096,let img=NSImage(contentsOf:source) else{fail("导出尺寸须为 1–4096")}
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
        img.draw(in:NSRect(x:0,y:0,width:size,height:size));NSGraphicsContext.restoreGraphicsState()
        try bitmap.representation(using:.png,properties:[:])!.write(to:destination,options:.atomic)
    }else{try Data(contentsOf:source).write(to:destination,options:.atomic)}
}
switch mode {
case "list","list-editions","edition-info":
    let rows=try! JSONSerialization.jsonObject(with:Data(contentsOf:resources.appendingPathComponent("editions.json"))) as! [[String:Any]]
    let filtered=rows.filter{requested==nil || $0["id"] as? Int==requested}
    if arguments.contains("--json") || mode=="edition-info"{print(json(filtered))}else{for r in filtered{print("\(r["id"]!)  \(r["title"]!)  \(r["format"]!)  \(r["sha256"]!)")}};exit(0)
case "render-icon","snapshot":
    guard let out=option("--out") else{fail("--out PATH is required")}
    let scene=option("--scene") ?? "level"
    guard ["title","map","level","lobby","guide"].contains(scene) else{fail("Unknown scene")}
    let file=mode=="render-icon" ? "icon.png":(["lobby","guide"].contains(scene) ? scene+".png":"\(requested ?? 1)-\(scene).png")
    if let scale=option("--scale"),scale != "2"{fail("Original captures are exported at scale 2")}
    do{try copyImage(gallery.appendingPathComponent(file),URL(fileURLWithPath:out),mode=="render-icon" ? Int(option("--size") ?? "1024") : nil)}catch{fail(error.localizedDescription)};exit(0)
case "help","--help","-h":
    print("fireboy-watergirl list-editions [--json] | edition-info --edition 1…6 --json | launch [--edition 1…6] [--invincible] | --self-test [--edition 1…6] | snapshot --scene title|map|level|lobby|guide [--edition N] --out FILE [--scale 2] | render-icon --size 1024 --out FILE");exit(0)
case "launch","--edition","--self-test","native-capture":break
default:fail("未知命令。使用 --help")
}
app.setActivationPolicy((diagnostic || mode=="native-capture") ? .prohibited:.regular)
MainActor.assumeIsolated { let delegate=Console();app.delegate=delegate;withExtendedLifetime(delegate){app.run()} }
