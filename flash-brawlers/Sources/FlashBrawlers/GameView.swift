import AppKit
import WebKit
import GameController

@MainActor final class GameView: WKWebView, WKNavigationDelegate, WKScriptMessageHandler {
    var status: ((String,String)->Void)?
    private var pulse: Timer?
    private var slots: [GCController?] = [nil,nil]
    private var previous = [0,0]
    private var lastAim = SIMD2<Float>(0,0)
    let diagnostic: Bool
    init(_ data: CollectionData, game: Edition, offscreen: Bool, original: Bool = false) {
        diagnostic = offscreen
        let config=WKWebViewConfiguration()
        config.setURLSchemeHandler(BundledMovieFiles(root:data.root),forURLScheme:"brawler-local")
        config.preferences.inactiveSchedulingPolicy = .none
        config.mediaTypesRequiringUserActionForPlayback = offscreen ? .all : []
        if offscreen {
            config.websiteDataStore = .nonPersistent()
            config.userContentController.addUserScript(WKUserScript(source:"""
              const queuedFrames = new Map(); let frameNumber = 0;
              Object.defineProperties(document,{hidden:{get:()=>false},visibilityState:{get:()=>"visible"}});
              window.requestAnimationFrame=cb=>{queuedFrames.set(++frameNumber,cb);return frameNumber};
              window.cancelAnimationFrame=id=>queuedFrames.delete(id);
              window.advanceDisplay=()=>{let now=performance.now();for(const [id,cb] of [...queuedFrames]){if(queuedFrames.delete(id))cb(now)}};
              """,injectionTime:.atDocumentStart,forMainFrameOnly:true))
        }
        super.init(frame:NSRect(x:0,y:0,width:800,height:520),configuration:config)
        navigationDelegate=self
        configuration.userContentController.add(self,name:"brawler")
        var parts=URLComponents(string:"brawler-local://game/index.html")!
        parts.queryItems=[URLQueryItem(name:"game",value:game.id)]
        if original {parts.queryItems!.append(URLQueryItem(name:"original",value:"1"))}
        if offscreen { parts.queryItems! += [URLQueryItem(name:"silent",value:"1")] }
        load(URLRequest(url:parts.url!))
        let timer=Timer(timeInterval:1.0/60,repeats:true){[weak self] _ in MainActor.assumeIsolated { self?.tick() }}
        RunLoop.main.add(timer,forMode:.common);pulse=timer
    }
    required init?(coder:NSCoder){nil}
    private var drawing=false
    private func tick(){
        if diagnostic {
            if !drawing { drawing=true;evaluateJavaScript("void window.advanceDisplay?.()"){[weak self] _,_ in self?.drawing=false} }
            return
        }
        guard window?.isKeyWindow == true else {
            if previous != [0,0] { previous=[0,0];evaluateJavaScript("void window.brawler?.release('pad')",completionHandler:nil) }
            return
        }
        let connected=GCController.controllers().filter { $0.extendedGamepad != nil }
        var commands:[String]=[]
        for i in slots.indices {
            if let old=slots[i], !connected.contains(where:{$0 === old}) {
                slots[i]=nil;previous[i]=0;commands.append("brawler.release('pad\(i+1)/')")
            }
        }
        for pad in connected where !slots.contains(where:{$0 === pad}) {
            if let i=slots.firstIndex(where:{$0==nil}) {slots[i]=pad}
        }
        for i in slots.indices {
            guard let p=slots[i]?.extendedGamepad else {continue}
            let x=p.leftThumbstick.xAxis.value,y=p.leftThumbstick.yAxis.value
            let values=[p.dpad.up.isPressed || y>0.45, p.dpad.down.isPressed || y < -0.45,p.dpad.left.isPressed || x < -0.45,p.dpad.right.isPressed || x>0.45,p.buttonX.isPressed || p.rightTrigger.isPressed,p.buttonA.isPressed,p.buttonB.isPressed,p.buttonY.isPressed,p.leftShoulder.isPressed,p.rightShoulder.isPressed]
            var mask=0
            for (k,held) in values.enumerated() {
                if held { mask |= 1<<k }
                if held != (previous[i] & (1<<k) != 0) { commands.append("brawler.pad(\(i+1),\(k),\(held))") }
            }
            previous[i]=mask
            if i==0 { let aim=SIMD2(p.rightThumbstick.xAxis.value,p.rightThumbstick.yAxis.value)
                if aim != lastAim {commands.append("brawler.stick(\(aim.x),\(aim.y))");lastAim=aim}
            }
        }
        if !commands.isEmpty { evaluateJavaScript("if(window.brawler?.ready){"+commands.joined(separator:";")+"}",completionHandler:nil) }
    }
    func dispose(){
        pulse?.invalidate();pulse=nil;configuration.userContentController.removeScriptMessageHandler(forName:"brawler")
        status=nil;stopLoading();evaluateJavaScript("window.brawler?.release();window.brawler?.api?.suspend()",completionHandler:nil)
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        guard message.frameInfo.isMainFrame,let m=message.body as? [String:String],let kind=m["kind"],let data=m["data"] else{return}
        status?(kind,data)
    }
    func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
        decisionHandler(action.request.url?.scheme=="brawler-local" && action.request.url?.host=="game" && action.targetFrame?.isMainFrame==true ? .allow:.cancel)
    }
    func webViewWebContentProcessDidTerminate(_ webView:WKWebView){status?("error","播放器进程已退出，请返回大厅重新选择游戏。")}
    func invoke(_ source:String,_ args:[String:Any]=[:]) async throws -> Any? {
        try await callAsyncJavaScript(source,arguments:args,in:nil,contentWorld:.page)
    }
}
