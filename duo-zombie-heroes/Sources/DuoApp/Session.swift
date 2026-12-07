import AppKit
import WebKit

@MainActor
final class Session:NSObject,NSApplicationDelegate,NSWindowDelegate {
    let game=Harbor()
    lazy var surface=Surface(game:game)
    let resources:URL
    var window:NSWindow!,side:SidePanel?,guide:Guide?,web:OriginalGameView?
    var movieBits=0, movieRoom=0, monitor:Any?, originalFrame:NSRect?
    init(resources:URL){self.resources=resources;super.init()}
    func applicationDidFinishLaunching(_ n:Notification){
        let mask:NSWindow.StyleMask=[.titled,.closable,.miniaturizable,.resizable]
        window=NSWindow(contentRect:surface.bounds,styleMask:mask,backing:.buffered,defer:false)
        window.appearance=NSAppearance(named:.darkAqua)
        window.title="双人英雄  ·  Duo Zombie Heroes";window.contentView=surface;window.delegate=self
        window.minSize=NSSize(width:640,height:396);window.isReleasedWhenClosed=false
        if let frame=NSScreen.main?.visibleFrame {
            let w=min(1120,frame.width*0.92),h=min(w*640/1120,frame.height*0.82)
            window.setContentSize(NSSize(width:h*1120/640,height:h))
        }
        surface.muted=ProcessInfo.processInfo.environment["DUO_SILENT"]=="1"
        if !surface.muted{surface.sound=HarborSound()}
        surface.onMute={[weak self] in
            guard let self else{return}
            surface.muted.toggle();if surface.muted{surface.sound?.stop()}
            web?.evaluateJavaScript("void window.duoHost?.setMuted(\(surface.muted))",completionHandler:nil)
            surface.needsDisplay=true
        }
        surface.onKeys={[weak self] in self?.panel(.keys)}
        surface.onAssist={[weak self] in self?.panel(.assist)}
        surface.onMovie={[weak self] id in self?.startMovie(id)}
        surface.onLobby={[weak self] in self?.lobby()}
        window.center();window.makeKeyAndOrderFront(nil);window.makeFirstResponder(surface);surface.animate()
        monitor=NSEvent.addLocalMonitorForEvents(matching:.keyDown){[weak self] e in
            guard let self,self.web != nil,e.window===self.window,!e.isARepeat,e.modifierFlags.intersection([.command,.control,.option]).isEmpty else{return e}
            if e.keyCode==46{self.surface.onMute?();return nil};if e.keyCode==8{self.panel(.assist);return nil};if e.keyCode==40{self.panel(.keys);return nil};return e
        }
        let bar=NSMenu(),item=NSMenuItem();bar.addItem(item);let appMenu=NSMenu()
        appMenu.addItem(withTitle:"退出双人英雄",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.submenu=appMenu;NSApp.mainMenu=bar;NSApp.activate(ignoringOtherApps:true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
    func windowDidResignKey(_ n:Notification){surface.clear()}
    func windowDidResize(_ n:Notification){placeMovie()}
    func windowWillClose(_ n:Notification){
        if (n.object as? NSWindow) === side {closePanel();return}
        if (n.object as? NSWindow) === window {surface.stop();side?.orderOut(nil);web?.removeFromSuperview();if let monitor{NSEvent.removeMonitor(monitor)}}
    }
    func placeMovie(){
        let f=surface.fit
        web?.frame=NSRect(x:surface.ox,y:surface.oy+52*f,width:1120*f,height:588*f)
    }
    func lobby(){
        web?.removeFromSuperview();web=nil;surface.movie=false;surface.paused=false;surface.clear()
        game.phase = .lobby;game.stage=0;surface.needsDisplay=true;closePanel();window.makeFirstResponder(surface)
    }
    func startMovie(_ edition:String){
        surface.edition=edition
        closePanel();surface.clear();surface.movie=true;surface.needsDisplay=true
        let view=OriginalGameView(frame:.zero,resources:resources,startMuted:surface.muted,edition:edition);web=view;surface.addSubview(view)
        placeMovie();window.makeFirstResponder(view);movieBits=0;movieRoom=0
    }
    func closePanel(){
        if let side{window.removeChildWindow(side);side.orderOut(nil)}
        side=nil;guide=nil
        if let originalFrame{window.setFrame(originalFrame,display:true);self.originalFrame=nil}
        window.makeFirstResponder(web as NSView? ?? surface)
    }
    func panel(_ mode:GuideMode){
        if let guide,guide.mode==mode,side?.isVisible==true{closePanel();return}
        closePanel()
        let bits=web != nil ? movieBits:((game.assist.life ? 1:0)|(game.assist.cash ? 2:0)|(game.assist.ammo ? 4:0))
        let view=Guide(mode,game,web != nil,bits,edition:surface.edition);guide=view
        view.supply={[weak self] in self?.web?.evaluateJavaScript("void window.duoHost?.player?.ruffle().callExternalInterface(\"harborShop\")",completionHandler:nil)}
        view.change={[weak self] n in
            guard let self else{return}
            if let web{movieBits=n;web.evaluateJavaScript("void window.duoHost?.setFlags(\(n))",completionHandler:nil)}
            else{game.assist=Assist(life:n&1 != 0,cash:n&2 != 0,ammo:n&4 != 0);surface.needsDisplay=true}
        }
        view.jump={[weak self] n in
            guard let self else{return}
            if let web{movieRoom=n;web.evaluateJavaScript("void window.duoHost?.selectRoom(\(n))",completionHandler:nil)}
            else{surface.paused=false;if game.phase == .lobby || game.phase == .fallen || game.phase == .rescued{game.start(n)}else{game.enter(n)};surface.needsDisplay=true}
        }
        if web != nil{view.selection=movieRoom}
        let visible=window.screen?.visibleFrame ?? NSScreen.main!.visibleFrame
        let p=SidePanel.make(view,maxHeight:visible.height-46)
        p.delegate=self;side=p
        let gap=8.0,width=p.frame.width
        var main=window.frame
        let leftSpace=main.minX-visible.minX,rightSpace=visible.maxX-main.maxX
        let putLeft=leftSpace>=width+gap && rightSpace<width+gap
        if !putLeft && rightSpace<width+gap {
            originalFrame=main
            let maxW=visible.width-width-gap
            if main.width>maxW{let ratio=maxW/main.width;main.size.width=maxW;main.size.height*=ratio}
            main.origin.x=visible.maxX-width-gap-main.width
            window.setFrame(main,display:true)
        }
        let x=putLeft ? main.minX-width-gap:main.maxX+gap
        p.setFrameTopLeftPoint(NSPoint(x:x,y:min(visible.maxY,max(main.maxY,visible.minY+p.frame.height))))
        window.addChildWindow(p,ordered:.above);p.orderFront(nil);window.makeFirstResponder(web as NSView? ?? surface)
    }
}
