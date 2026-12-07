import AppKit
import WebKit
@MainActor
enum Diagnostics {
    static func player(options:Options) throws -> [String:Any] {
        var report=try GameResources.verify()
        let scale=options.command=="snapshot" ? options.scale : 1
        let frame=NSRect(x:0,y:0,width:640*scale,height:480*scale)
        let window=NSWindow(contentRect:frame,styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false
        let view=OriginalGameView(frame:frame,resources:try GameResources.root().appendingPathComponent("OriginalPlayer"),offscreen:true,godMode:options.god,startMuted:true)
        view.setAllMediaPlaybackSuspended(true,completionHandler:nil)
        window.contentView=view;view.layoutSubtreeIfNeeded()
        var result:Result<[String:Any],Error>?
        let task=Task { @MainActor in
            do {
                var ready=false
                for _ in 0..<320 {
                    if !view.isLoading {
                        let value=try await view.evaluateJavaScript("""
                        (()=>{const h=window.dadHost;if(h?.error)throw Error(h.error);if(!h?.started)return false;
                        if(!h.checkedAt){h.checkedAt=performance.now();return false}return performance.now()-h.checkedAt>8000})()
                        """,in:nil,contentWorld:.page)
                        if value as? Bool == true {ready=true;break}
                    }
                    try await Task.sleep(for:.milliseconds(100))
                }
                guard ready else{throw GameError("离线播放器未在期限内进入游戏")}
                let details=try await view.evaluateJavaScript("""
                (()=>{const h=window.dadHost,a=h.player.ruffle(),c=h.player.shadowRoot.querySelector('canvas');
                const s=document.createElement('canvas');s.width=64;s.height=48;const x=s.getContext('2d');x.drawImage(c,0,0,64,48);
                const p=x.getImageData(0,0,64,48).data;const colors=new Set();for(let i=0;i<p.length;i+=4)colors.add((p[i]>>4)*256+(p[i+1]>>4)*16+(p[i+2]>>4));
                return {mode:h.mode,source:h.source,volume:a.volume,width:a.metadata.width,height:a.metadata.height,frameRate:a.metadata.frameRate,colors:colors.size,canvasWidth:c.width,canvasHeight:c.height}})()
                """,in:nil,contentWorld:.page) as? [String:Any] ?? [:]
                guard details["width"] as? Int==640,details["height"] as? Int==480,
                      details["frameRate"] as? Int==45,(details["colors"] as? Int ?? 0)>25,
                      details["volume"] as? Int==0,details["mode"] as? String==(options.god ? "god":"original")
                else{throw GameError("播放器画面、版本或静音检查失败：\(details)")}
                if let output=options.out,options.command=="snapshot" {
                    let encoded=try await view.evaluateJavaScript("window.dadHost.player.shadowRoot.querySelector('canvas').toDataURL('image/png')",in:nil,contentWorld:.page) as? String ?? ""
                    guard let comma=encoded.firstIndex(of:","),let data=Data(base64Encoded:String(encoded[encoded.index(after:comma)...])),
                          let rep=NSBitmapImageRep(data:data),rep.pixelsWide==640*scale,rep.pixelsHigh==480*scale else{throw GameError("2× 离屏 PNG 尺寸检查失败")}
                    try FileManager.default.createDirectory(at:output.deletingLastPathComponent(),withIntermediateDirectories:true)
                    try data.write(to:output,options:.atomic)
                }
                result = .success(details)
            }catch{result = .failure(error)}
        }
        defer{task.cancel();view.stopLoading();window.contentView=nil;window.close()}
        let end=ProcessInfo.processInfo.systemUptime+45
        while result==nil && ProcessInfo.processInfo.systemUptime<end {
            _=RunLoop.main.run(mode:.default,before:Date(timeIntervalSinceNow:0.03))
        }
        guard let result else{throw GameError("静默自检超时")}
        report["player"]=try result.get()
        guard try OriginalAudioBridge.verifyOffline() else{throw GameError("原生离线立体声桥验证失败")}
        report["offlineAudio"]=true;report["visibleWindows"]=NSApplication.shared.windows.filter{$0.isVisible}.count
        guard report["visibleWindows"] as? Int==0 else{throw GameError("自检不应显示窗口")}
        report["ok"]=true;return report
    }
}
