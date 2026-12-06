import AppKit
import SwiftUI

final class MovePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
@MainActor final class GameWindow: NSObject, NSWindowDelegate {
    let state:Session
    let window:NSWindow
    let panel:MovePanel
    var web:GameView?
    private let offscreen:Bool
    private var beforeGuide:NSRect?
    var guideOpen=false
    init(_ library:CollectionData,offscreen:Bool=false){
        self.offscreen=offscreen;state=Session(library)
        window=NSWindow(contentRect:NSRect(x:0,y:0,width:1000,height:700),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        panel=MovePanel(contentRect:NSRect(x:0,y:0,width:344,height:640),styleMask:[.titled,.closable,.nonactivatingPanel,.utilityWindow],backing:.buffered,defer:false)
        super.init()
        state.host=self;window.title="Flash Brawlers";window.minSize=NSSize(width:600,height:430);window.isReleasedWhenClosed=false
        panel.title="出招表";panel.isReleasedWhenClosed=false;panel.hidesOnDeactivate=false;panel.becomesKeyOnlyIfNeeded=true;panel.delegate=self
        window.delegate=self;window.center();lobby()
    }
    func lobby(){
        web?.dispose();web=nil;state.selected=nil;state.ready=false;state.flags=[]
        window.contentView=NSHostingView(rootView:Lobby(state:state))
        window.title="4399 经典格斗打斗终极合集"
    }
    func play(_ game:Edition, original:Bool=false){
        web?.dispose();state.selected=game;state.guideEdition=game;state.two=false;state.flags=[];state.ready=false;state.message=""
        let gameView=GameView(state.library,game:game,offscreen:offscreen,original:original);web=gameView
        gameView.status = {[weak self,weak gameView] kind,data in
            guard let self,self.web === gameView else{return}
            self.state.ready=kind=="ready"
            self.window.title=kind=="ready" ? game.title+" · Flash Brawlers" : data
        }
        let stack=NSStackView();stack.orientation = .vertical;stack.spacing=0;stack.alignment = .width
        let bar=NSHostingView(rootView:PlayBar(state:state,game:game))
        stack.addArrangedSubview(bar);stack.addArrangedSubview(gameView)
        bar.heightAnchor.constraint(equalToConstant:44).isActive=true
        gameView.setContentHuggingPriority(.init(1),for:.vertical)
        window.title="载入 "+game.title;window.contentView=stack;window.makeFirstResponder(gameView)
        panel.contentView=NSHostingView(rootView:Guide(game:game))
    }
    func flag(_ key:String){
        guard let view=web,state.ready else{return}
        let val = !state.flags.contains(key)
        Task {
            do { let reply=try await view.invoke("return await brawler.flag(k,v)",["k":key,"v":val]) as? Bool
                guard web === view,reply==val else{return}
                if val {state.flags.insert(key)}else{state.flags.remove(key)}
                window.makeFirstResponder(view)
            } catch { if web === view {window.title="辅助切换失败 · "+error.localizedDescription} }
        }
    }
    func startStage(_ n:Int){
        guard let view=web,state.ready else{return}
        Task { do { _=try await view.invoke("return await brawler.stage(n,d)",["n":n,"d":state.two]);if web === view {window.makeFirstResponder(view)} }
               catch { if web === view {window.title=error.localizedDescription} } }
    }
    func showGuide(){
        panel.contentView=NSHostingView(rootView:Guide(game:state.guideEdition))
        guideOpen=true
        if beforeGuide==nil {beforeGuide=window.frame}
        arrangeGuide()
        if !offscreen { panel.orderFront(nil);window.makeFirstResponder(web) }
    }
    private var arranging=false
    func arrangeGuide(){
        guard guideOpen,!arranging,let screen=window.screen ?? NSScreen.main else{return}
        arranging=true;defer{arranging=false}
        let limits=screen.visibleFrame, gap:CGFloat=8
        let width=min(350,max(290,limits.width*0.265))
        var main=window.frame;main.size.width=min(main.width,limits.width-width-gap)
        main.origin.x=max(limits.minX,min(main.minX,limits.maxX-width-gap-main.width))
        if window.frame != main {window.setFrame(main,display:!offscreen)}
        panel.setFrame(NSRect(x:main.maxX+gap,y:max(limits.minY,main.maxY-min(main.height,limits.height)),width:width,height:min(main.height,limits.height)),display:!offscreen)
    }
    func windowDidMove(_ n:Notification) {if n.object as? NSWindow === window {arrangeGuide()}}
    func windowDidResize(_ n:Notification){if n.object as? NSWindow === window {arrangeGuide()}}
    func windowWillClose(_ n:Notification){
        if n.object as? NSWindow === panel {guideOpen=false;if let old=beforeGuide{window.setFrame(old,display:!offscreen)};beforeGuide=nil}
        else if !offscreen {panel.orderOut(nil);web?.dispose();NSApp.terminate(nil)}
    }
}
