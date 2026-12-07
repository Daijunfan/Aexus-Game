import AppKit
import SwiftUI
import WebKit

@MainActor func javascript(_ web:WKWebView,_ code:String) async throws -> Any {
    do { return try await web.evaluateJavaScript(code) ?? NSNull() }
    catch { let e=error as NSError;throw Failure("\(e.userInfo["WKJavaScriptExceptionMessage"] ?? e.localizedDescription) · \(code.prefix(125))") }
}
@MainActor func waitUntil(_ web:WKWebView,_ code:String,seconds:Double=16) async throws {
    let end=Date().addingTimeInterval(seconds)
    while Date()<end{
        if (try? await javascript(web,code)) as? Bool == true{return}
        try await Task.sleep(nanoseconds:100_000_000)
    }
    let message=(try? await javascript(web,"JSON.stringify({url:location.href,ready:document.readyState,error:window.rgHost?.error,body:document.body?.innerText,scripts:document.scripts.length})")) as? String ?? ""
    throw Failure("等待超时 \(code) \(message)")
}
@MainActor func exportView<V:View>(_ view:V,size:NSSize,to url:URL) throws {
    let renderer=ImageRenderer(content:view.frame(width:size.width,height:size.height))
    renderer.scale=2
    guard let image=renderer.cgImage,let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else{throw Failure("离屏绘图失败")}
    try data.write(to:url,options:.atomic)
}
@MainActor func diagnose(_ app:App,export:Bool) async throws {
    let c=app.collection
    let args=CommandLine.arguments
    let path=args.firstIndex(of:"--capture").flatMap { $0+1 < args.count ? args[$0+1] : nil }
    let dir=URL(fileURLWithPath:path ?? FileManager.default.currentDirectoryPath).standardizedFileURL
    if export {
        guard path != nil else { throw Failure("--capture 需要单独的输出目录") }
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    }
    app.setupWindow()
    for g in c.games{
        try c.check(g);app.selection.id=g.id;app.start()
        guard let web=app.display else{throw Failure(g.id)}
        try await waitUntil(web,"window.rgHost?.ready === true")
        let identity=try await javascript(web,"rgHost.session") as? String
        if g.isNES {
            let result=try await javascript(web,"""
              (()=>{const c=rgHost.cart,p=c.p;
                for(let t=0;t<360;t++){if(t===105||t===220)c.nes.buttonDown(1,3);if(t===107||t===222)c.nes.buttonUp(1,3);c.frame();}
                if(!c.command('stage',1))return 'stage';for(let i=0;i<490;i++)c.frame();
                const r=c.ram;c.command('life',true);r[p.lives[0]]=1;c.frame();if(r[p.lives[0]]<29)return 'lives';
                c.command('life',false);r[p.lives[0]]=4;c.frame();if(r[p.lives[0]]!==4)return 'release lives';
                if(p.guns){for(const w of ['M','F','L','S']){c.command('gun',w);r[p.gun]=0;c.frame();if(r[p.gun]!==p.guns[w])return 'weapon '+w;}
                  c.command('gun','');r[p.gun]=0;c.frame();if(r[p.gun]!==0)return 'release weapon';}
                c.command('shield',true);r[p.shield]=0;c.frame();if(!r[p.shield])return 'shield';c.command('shield',false);
                const press=(t,k)=>window.dispatchEvent(new KeyboardEvent(t,{code:k,bubbles:true}));
                press('keydown','KeyD');press('keydown','Slash');rgInput.setController(0,2);rgInput.setController(1,16);press('keyup','KeyD');
                let a=rgHost.inputState();if(!(a[0]&128) || !(a[1]&1) || !(a[1]&2))return 'overlap';
                rgInput.setController(0,0);rgInput.setController(1,0);press('keyup','Slash');
                if(rgHost.inputState().some(Boolean))return 'release';
                return 'ok';})()
            """) as? String
            guard result=="ok" else{throw Failure("\(g.id) RAM / 输入 \(result ?? "?")")}
        }else{
            try await waitUntil(web,"typeof window.rgHost?.gameState?.() === 'string'")
            let accepted=try await javascript(web,"rgHost.command('stage',1)") as? Bool
            guard accepted==true else{throw Failure(g.id+" 关卡入口")}
            try await Task.sleep(nanoseconds:1_900_000_000)
            try await waitUntil(web,"rgHost.command('life',true) === true")
            try await Task.sleep(nanoseconds:180_000_000)
            let raw=try await javascript(web,"rgHost.gameState()") as? String ?? ""
            let v=raw.components(separatedBy:"|")
            let valid=g.avm=="avm2" ? v.count>2 && v[2]=="9" : (g.id.hasPrefix("rampage") ? v.count>6 && v[6]=="1" : v.count>2 && v[2]=="100")
            guard valid else{throw Failure("\(g.id) 生命值 \(raw)")}
            let keys = g.id=="brutal" || g.id.hasPrefix("rampage") ? ["life","hit"]:["life","ammo","hit"]
            for k in keys{
                try await waitUntil(web,"rgHost.audit('\(k)') === 'ok'",seconds:8)
            }
            if g.id.hasPrefix("commando"){
                let aimWorks=try await javascript(web,"""
                (()=>{const c=rgHost.canvas, events=[];
                  const event=e=>events.push([e.type,e.clientX,e.clientY,e.buttons]);
                  const types=['pointermove','pointerdown','pointerup'];
                  for(const t of types)c.addEventListener(t,event,true);
                  try{rgInput.aim(0,0);rgInput.aim(.9,.8);rgInput.setController(0,1024);rgInput.setController(0,0);}
                  finally{for(const t of types)c.removeEventListener(t,event,true);}
                  return events.length>=6&&events[1][1]>events[0][1]&&events[1][2]<events[0][2]
                    &&events.some(e=>e[0]==='pointerdown'&&e[3]===1)&&events.some(e=>e[0]==='pointerup'&&e[3]===0);
                })()
                """) as? Bool
                guard aimWorks==true else{throw Failure(g.id+" 手柄瞄准或扳机")}
            }
            let expectedFrames:[String:[Int]]=["brutal":[21],"brutal-2":[16,16],"commando":[28,45,62,79],"commando-2":[56,73,90,107],"rampage":[344],"rampage-2":[380,410]]
            for i in 1...g.stages{
                guard (try await javascript(web,"rgHost.command('stage',\(i))")) as? Bool==true else{throw Failure(g.id+" 切关")}
                let frame=expectedFrames[g.id]![i-1]
                let condition:String
                if g.id.hasPrefix("commando"){
                    condition="Number(v[1])===\(frame)&&Number(v[5])===\(i)&&Number.isFinite(Number(v[10]))"
                }else if g.id=="brutal-2"{
                    condition="Number(v[1])===16&&Number(v[4])===\(i)&&v[7]==='true'"
                }else if g.id=="rampage-2" && i==2{
                    condition="Number(v[1])>=410&&Number(v[1])<526"
                }else{condition="Number(v[1])===\(frame)"}
                try await waitUntil(web,"(()=>{let v=rgHost.gameState().split('|');return \(condition)})()")
            }
            _=try await javascript(web,"rgHost.command('stage',1)")
            if g.id=="commando-2"{
                // The original samples colored collision geometry through BitmapData.draw.
                // A canvas-only renderer lets the hero fall through a visually correct floor.
                try await Task.sleep(nanoseconds:1_750_000_000)
                try await waitUntil(web,"(()=>{let v=rgHost.gameState().split('|');return v[12]==='true'&&Number(v[2])>0&&Number(v[13])===0})()",seconds:5)
            }
        }
        if !g.isNES{try await waitUntil(web,"typeof rgHost.gameState() === 'string'")}
        app.showPanel(false);app.showPanel(true)
        guard let guide=app.panels[false],let cheats=app.panels[true],!guide.canBecomeKey,!cheats.canBecomeKey,guide.styleMask.contains(.nonactivatingPanel),cheats.styleMask.contains(.nonactivatingPanel),!guide.frame.intersects(app.mainWindow.frame),!cheats.frame.intersects(app.mainWindow.frame),!guide.frame.intersects(cheats.frame) else{throw Failure(g.id+" 辅助窗几何与焦点")}
        if let content=guide.contentView{content.layoutSubtreeIfNeeded();func scroll(_ v:NSView){if let s=v as? NSScrollView{s.contentView.scroll(to:.init(x:0,y:32));s.reflectScrolledClipView(s.contentView)};for child in v.subviews{scroll(child)}};scroll(content)}
        let counter = g.isNES ? "rgHost.cart.state.frames":"Number(rgHost.gameState().split('|')[0])"
        let a=try await javascript(web,counter) as? NSNumber ?? 0
        try await waitUntil(web,"\(counter) > \(a.intValue)+2")
        guard identity==((try await javascript(web,"rgHost.session")) as? String) else{throw Failure(g.id+" 会话意外重载")}
        let colored=try await javascript(web,"""
          (()=>{let c=document.createElement('canvas');c.width=100;c.height=80;let x=c.getContext('2d');x.drawImage(rgHost.canvas,0,0,100,80);let a=x.getImageData(0,0,100,80).data,s=new Set(),lit=0;for(let i=0;i<a.length;i+=4){if(a[i]+a[i+1]+a[i+2]>75)lit++;s.add((a[i]<<16)|(a[i+1]<<8)|a[i+2]);}return lit>180&&s.size>=7;})()
        """) as? Bool
        guard colored==true else{throw Failure(g.id+" 画面像素检查")}
        if export{
            let captureScript = g.isNES ? "(()=>{let c=document.createElement('canvas');c.width=512;c.height=480;let x=c.getContext('2d');x.imageSmoothingEnabled=false;x.drawImage(rgHost.canvas,0,0,512,480);return c.toDataURL().split(',')[1]})()" : "rgHost.canvas.toDataURL('image/png').split(',')[1]"
            let raw=try await javascript(web,captureScript) as? String ?? ""
            guard let data=Data(base64Encoded:raw) else{throw Failure("截图编码错误")}
            try data.write(to:dir.appendingPathComponent(g.id+".png"),options:.atomic)
        }
        print("PASS \(g.id) · offline gameplay · live state · same session · panel tick");fflush(stdout)
        app.home()
    }
    if export{
        app.selection.id="contra"
        try exportView(Lobby(collection:c,selection:app.selection,launch:{}),size:.init(width:1040,height:660),to:dir.appendingPathComponent("lobby.png"))
        try exportView(app.guide(false),size:.init(width:282,height:530),to:dir.appendingPathComponent("guide.png"))
        try exportView(app.guide(true),size:.init(width:282,height:505),to:dir.appendingPathComponent("trainer.png"))
    }
    print("PASS \(c.games.count) games · muted offscreen WKWebView")
}
