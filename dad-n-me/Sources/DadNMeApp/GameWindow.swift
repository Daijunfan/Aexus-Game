import AppKit
import WebKit

@MainActor
final class GameSurface: NSView {
    let header = NSView()
    let stage = NSView()
    let footer = GameControls.label("↑ ↓ ← → 移动     A 轻攻     S 重攻     A + S 升龙",size:11,weight:.medium,color:NSColor(white:0.55,alpha:1))
    let mode = NSButton(checkboxWithTitle:"无限生命",target:nil,action:nil)
    let restart = NSButton(title:"重开",target:nil,action:nil)
    let mute = NSButton(title:"静音",target:nil,action:nil)
    let guide = NSButton(title:"出招表",target:nil,action:nil)
    let fullscreen = NSButton(title:"全屏",target:nil,action:nil)
    let name = GameControls.label("DAD ’N ME",size:22,weight:.heavy,color:.white)
    let subtitle = GameControls.label("狂扁小豆丁  ·  2005",size:10,weight:.medium,color:NSColor(white:0.5,alpha:1))
    var game: NSView? { didSet { oldValue?.removeFromSuperview();if let game { stage.addSubview(game) };needsLayout=true } }
    init(size:NSSize=NSSize(width:1000,height:830)) {
        super.init(frame:NSRect(origin:.zero,size:size))
        appearance=NSAppearance(named:.darkAqua);wantsLayer=true
        layer?.backgroundColor=NSColor(calibratedRed:0.065,green:0.06,blue:0.085,alpha:1).cgColor
        addSubview(header);addSubview(stage);addSubview(footer)
        header.addSubview(name);header.addSubview(subtitle)
        for b in [mode,restart,mute,guide,fullscreen] {
            b.controlSize = .regular;b.bezelStyle = .rounded
            b.font = .systemFont(ofSize:12,weight:.medium);header.addSubview(b)
        }
        mode.contentTintColor=NSColor(calibratedRed:0.78,green:0.57,blue:1,alpha:1)
        stage.wantsLayer=true;stage.layer?.backgroundColor=NSColor.black.cgColor
        stage.layer?.cornerRadius=8;stage.layer?.masksToBounds=true
    }
    required init?(coder:NSCoder){fatalError()}
    override func layout() {
        super.layout();let w=bounds.width,h=bounds.height
        header.frame=NSRect(x:24,y:h-70,width:w-48,height:58)
        name.frame=NSRect(x:0,y:24,width:210,height:28);subtitle.frame=NSRect(x:1,y:7,width:220,height:16)
        var x=header.bounds.width-400
        for (b,bw) in [(mode,108.0),(restart,58.0),(mute,58.0),(guide,70.0),(fullscreen,58.0)] {
            b.frame=NSRect(x:x,y:17,width:bw,height:28);x+=bw+10
        }
        let available=NSSize(width:w-48,height:h-116)
        let width=min(available.width,available.height*4/3),height=width*3/4
        stage.frame=NSRect(x:(w-width)/2,y:48+(available.height-height)/2,width:width,height:height)
        game?.frame=stage.bounds;footer.frame=NSRect(x:26,y:14,width:w-52,height:19)
    }
}

@MainActor
final class GameWindow: NSWindowController,NSWindowDelegate {
    let surface=GameSurface()
    private var player:OriginalGameView?
    private let headless:Bool
    private var god:Bool
    private var muted:Bool
    private var paused=false
    private var guidePopover:NSPopover?
    private var monitor:Any?
    init(options:Options) throws {
        headless=options.headless
        god=options.explicitMode ? options.god : UserDefaults.standard.bool(forKey:"invincible")
        muted=options.muted || UserDefaults.standard.bool(forKey:"muted")
        let window=NSWindow(contentRect:surface.bounds,styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title="Dad 'n Me";window.titlebarAppearsTransparent=true
        window.backgroundColor=NSColor(calibratedRed:0.065,green:0.06,blue:0.085,alpha:1)
        window.contentMinSize=NSSize(width:820,height:650);window.collectionBehavior=[.fullScreenPrimary]
        window.isReleasedWhenClosed=false
        super.init(window:window);window.delegate=self;window.contentView=surface
        if !headless {window.setFrameAutosaveName("DadNMeWindow");window.center()}
        let actions:[(NSButton,Selector)]=[(surface.mode,#selector(toggleMode)),(surface.restart,#selector(restartGame)),
            (surface.mute,#selector(toggleMute)),(surface.guide,#selector(showGuide)),(surface.fullscreen,#selector(toggleFullscreen))]
        for (b,a) in actions { b.target=self;b.action=a }
        surface.mode.state=god ? .on : .off
        try loadGame()
        monitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown){[weak self] event in
            guard let self,self.window?.isKeyWindow==true else{return event}
            if event.keyCode==53 || event.keyCode==49 {
                self.togglePause();return nil
            }
            return event
        }
    }
    required init?(coder:NSCoder){fatalError()}
    private func loadGame() throws {
        player?.setNativeInputSuppressed(true)
        player=OriginalGameView(frame:surface.stage.bounds,resources:try GameResources.root().appendingPathComponent("OriginalPlayer"),offscreen:headless,godMode:god,startMuted:muted)
        player?.onMenuPressed={ [weak self] in self?.togglePause() };surface.game=player;surface.layoutSubtreeIfNeeded();paused=false
        surface.mute.title=muted ? "已静音" : "静音"
        surface.footer.stringValue=(god ? "无限生命 · " : "原版 · ")+"↑ ↓ ← → 移动    A 轻攻    S 重攻    A + S 升龙    Esc 暂停"
        window?.makeFirstResponder(player)
    }
    @objc func toggleMode(){god=surface.mode.state == .on;if !headless {UserDefaults.standard.set(god,forKey:"invincible")};restartGame()}
    @objc func restartGame(){do{try loadGame()}catch{surface.footer.stringValue=error.localizedDescription}}
    @objc func toggleMute(){
        muted.toggle();if !headless {UserDefaults.standard.set(muted,forKey:"muted")}
        player?.evaluateJavaScript("void window.dadHost?.setMuted(\(muted))",completionHandler:nil)
        surface.mute.title=muted ? "已静音" : "静音";window?.makeFirstResponder(player)
    }
    @objc func togglePause(){
        paused.toggle();player?.evaluateJavaScript("void window.dadHost?.\(paused ? "suspend" : "resume")?.()",completionHandler:nil)
        surface.footer.stringValue=paused ? "已暂停 · 按 Esc / Space 或手柄 Menu 继续" : (god ? "无限生命 · " : "原版 · ")+"↑ ↓ ← → 移动    A 轻攻    S 重攻    A + S 升龙"
    }
    @objc func toggleFullscreen(){window?.toggleFullScreen(nil)}
    @objc func showGuide(){
        if let p=guidePopover,p.isShown {p.performClose(nil);return}
        let p=NSPopover();p.behavior = .transient
        let controller=NSViewController();controller.view=GameControls.panel()
        p.contentViewController=controller;p.contentSize=controller.view.bounds.size
        p.show(relativeTo:surface.guide.bounds,of:surface.guide,preferredEdge:.minY);guidePopover=p
    }
    func windowWillClose(_ notification:Notification){
        if let monitor {NSEvent.removeMonitor(monitor);self.monitor=nil}
        surface.game=nil;player=nil;if !headless {NSApplication.shared.terminate(nil)}
    }
}
