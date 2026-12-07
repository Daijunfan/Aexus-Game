import AppKit
import SwiftUI
import WebKit

final class SidePanel:NSPanel{
    override var canBecomeKey:Bool{false}
    override var canBecomeMain:Bool{false}
}
@MainActor final class App:NSObject,NSApplicationDelegate,NSWindowDelegate{
    let collection:Collection
    let selection:Selection
    var mainWindow:NSWindow!
    var display:OriginalGameView?
    var panels=[Bool:SidePanel]()
    var fullFrame:NSRect?
    var isMuted=false
    var capture=false
    init(_ c:Collection){collection=c;selection=Selection(c.games[0].id)}
    var game:Edition{collection.games.first{$0.id==selection.id}!}
    func applicationDidFinishLaunching(_ notification:Notification){
        let args=CommandLine.arguments
        if args.contains("--self-test") || args.contains("--capture") {
            capture=true
            Task { @MainActor in
                do{try await diagnose(self,export:args.contains("--capture"));exit(0)}
                catch{FileHandle.standardError.write(Data("FAIL \(error.localizedDescription)\n".utf8));exit(1)}
            }
            return
        }
        NSApp.setActivationPolicy(.regular)
        setupWindow()
        let menu=NSMenu(), app=NSMenu(), root=NSMenuItem()
        menu.addItem(root);root.submenu=app;app.addItem(withTitle:"退出合集",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let play=NSMenu(),playRoot=NSMenuItem();menu.addItem(playRoot);playRoot.submenu=play;play.title="游戏"
        for (s,a,k) in [("返回大厅",#selector(home),"l"),("操作指南",#selector(help)," /".trimmingCharacters(in:.whitespaces)),("实时金手指",#selector(cheats),"g")] {
            let item=play.addItem(withTitle:s,action:a,keyEquivalent:k);item.target=self
        }
        NSApp.mainMenu=menu
        if let i=args.firstIndex(of:"--game"),i+1<args.count,collection.games.contains(where:{$0.id==args[i+1]}){selection.id=args[i+1];start()}else{home()}
        mainWindow.center();mainWindow.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{!capture}
    func setupWindow(){
        mainWindow=NSWindow(contentRect:NSRect(x:0,y:0,width:1040,height:660),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        mainWindow.isReleasedWhenClosed=false;mainWindow.title="魂斗罗 & 合金弹头经典合集";mainWindow.minSize=NSSize(width:540,height:410);mainWindow.delegate=self
        mainWindow.appearance=NSAppearance(named:.darkAqua)
    }
    func closePanels(){
        for p in panels.values{p.orderOut(nil);mainWindow.removeChildWindow(p)};panels.removeAll()
        if let f=fullFrame{mainWindow.setFrame(f,display:!capture);fullFrame=nil}
    }
    @objc func home(){
        closePanels();display=nil;mainWindow.contentView=NSHostingView(rootView:Lobby(collection:collection,selection:selection){[weak self] in self?.start()})
    }
    @objc func start(){
        closePanels();selection.flags=[];selection.gun="";selection.feedback=""
        let web=OriginalGameView(frame:.init(x:0,y:0,width:800,height:600),resources:collection.engine,offscreen:capture,game:game,startMuted:isMuted)
        display=web
        let container=NSView()
        let bar=NSStackView();bar.spacing=9
        for (title,a) in [("‹ 大厅",#selector(home)),("操作指南",#selector(help)),("金手指",#selector(cheats)),(isMuted ? "开启声音":"静音",#selector(mute(_:)))]{
            let button=NSButton(title:title,target:self,action:a);button.bezelStyle = .rounded;bar.addArrangedSubview(button)
        }
        if !game.isNES {
            let menu=NSButton(title:"原版菜单",target:self,action:#selector(originalMenu));menu.bezelStyle = .rounded;bar.addArrangedSubview(menu)
        }
        let label=NSTextField(labelWithString:game.english);label.font = .monospacedSystemFont(ofSize:13,weight:.semibold);label.textColor = .secondaryLabelColor
        let spacer=NSView();spacer.setContentHuggingPriority(.defaultLow,for:.horizontal);bar.addArrangedSubview(spacer);bar.addArrangedSubview(label)
        for v in [bar,web as NSView]{v.translatesAutoresizingMaskIntoConstraints=false;container.addSubview(v)}
        NSLayoutConstraint.activate([bar.leadingAnchor.constraint(equalTo:container.leadingAnchor,constant:12),bar.trailingAnchor.constraint(equalTo:container.trailingAnchor,constant:-12),bar.topAnchor.constraint(equalTo:container.topAnchor),bar.heightAnchor.constraint(equalToConstant:44),web.topAnchor.constraint(equalTo:bar.bottomAnchor),web.leadingAnchor.constraint(equalTo:container.leadingAnchor),web.trailingAnchor.constraint(equalTo:container.trailingAnchor),web.bottomAnchor.constraint(equalTo:container.bottomAnchor)])
        mainWindow.contentView=container;mainWindow.makeFirstResponder(web)
    }
    @objc func originalMenu(){control("menu",true)}
    @objc func mute(_ button:NSButton){isMuted.toggle();display?.setMuted(isMuted);button.title=isMuted ? "开启声音":"静音"}
    @objc func help(){showPanel(false)}
    @objc func cheats(){showPanel(true)}
    func control(_ key:String,_ value:Any){
        guard let web=display,let args=try? JSONSerialization.data(withJSONObject:[key,value]),let json=String(data:args,encoding:.utf8) else{return}
        web.evaluateJavaScript("window.rgHost?.command(...\(json))"){[weak self,weak web] valueOut,error in
            guard let self,let web,web===self.display else{return}
            guard error==nil,(valueOut as? Bool)==true else{self.selection.feedback="游戏正在初始化，请稍后重试";return}
            if let v=value as? Bool,["life","shield","ammo","hit"].contains(key){if v{self.selection.flags.insert(key)}else{self.selection.flags.remove(key)}}
            if key=="gun"{self.selection.gun=value as? String ?? ""}
            self.selection.feedback = key=="stage" ? "已进入关卡 \(value)" : "已应用"
        }
    }
    func guide(_ cheat:Bool)->Guide{Guide(g:game,cheats:cheat,selection:selection){[weak self] k,v in self?.control(k,v)}}
    func showPanel(_ cheat:Bool){
        guard display != nil else{return}
        if let p=panels[cheat],p.isVisible{p.orderOut(nil);mainWindow.removeChildWindow(p);panels[cheat]=nil;layoutPanels();return}
        let panel=panels[cheat] ?? SidePanel(contentRect:.init(x:0,y:0,width:278,height:500),styleMask:[.titled,.closable,.nonactivatingPanel,.resizable,.utilityWindow],backing:.buffered,defer:false)
        panel.title=cheat ? "实时金手指":"操作指南";panel.becomesKeyOnlyIfNeeded=true;panel.isFloatingPanel=true;panel.hidesOnDeactivate=false;panel.isReleasedWhenClosed=false
        panel.delegate=self;panel.appearance=NSAppearance(named:.darkAqua);panel.contentView=NSHostingView(rootView:guide(cheat));panels[cheat]=panel
        layoutPanels()
        if !capture{mainWindow.addChildWindow(panel,ordered:.above);panel.orderFront(nil)}
    }
    func layoutPanels(){
        guard !panels.isEmpty else{if let f=fullFrame{mainWindow.setFrame(f,display:!capture);fullFrame=nil};return}
        let screen=(mainWindow.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x:0,y:0,width:1400,height:900)
        if fullFrame==nil{fullFrame=mainWindow.frame}
        let w:CGFloat=282,gap:CGFloat=8
        var f=fullFrame!;f.size.width=min(f.width,screen.width-w-gap);f.origin.x=min(max(screen.minX,f.minX),screen.maxX-w-gap-f.width)
        f.size.height=min(f.height,screen.height);mainWindow.setFrame(f,display:!capture)
        let h=min(screen.height,f.height),height=(h-gap*CGFloat(panels.count-1))/CGFloat(panels.count)
        for (i,key) in [false,true].filter({panels[$0] != nil}).enumerated(){
            panels[key]?.setFrame(NSRect(x:f.maxX+gap,y:min(screen.maxY,max(screen.minY+h,f.maxY))-CGFloat(i+1)*height-CGFloat(i)*gap,width:w,height:height),display:!capture)
        }
    }
    func windowWillClose(_ notification:Notification){
        if let p=notification.object as? SidePanel,let key=panels.first(where:{$0.value===p})?.key{mainWindow.removeChildWindow(p);panels[key]=nil;layoutPanels()}
    }
}
