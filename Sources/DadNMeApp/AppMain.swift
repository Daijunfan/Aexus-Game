import AppKit
import Foundation
import Darwin
@main @MainActor
struct DadNMeMain {
    static func main() {
        do {
            let o=try Options(CommandLine.arguments)
            let app=NSApplication.shared
            if o.command != "play" || o.headless {app.setActivationPolicy(.prohibited);setenv("DAD_SILENT","1",1)}
            switch o.command {
            case "play" where o.headless:try printJSON(Diagnostics.windowCycle(options:o))
            case "help":
                print("""
                Dad 'n Me \(GameResources.version) · 狂扁小豆丁
                dad-n-me play [--mode original|god] [--mute] [--headless]
                dad-n-me self-test [--mode original|god] [--json]
                dad-n-me --self-test
                dad-n-me status [--json]
                dad-n-me controls
                dad-n-me version
                dad-n-me snapshot --scene playground|title|street|boss --out FILE.png [--scale 2] [--mode god]
                dad-n-me render-icon --out FILE.png [--size 1024]
                dad-n-me render-ui --out FILE.png

                playground 为实时静音离屏渲染；其他场景来自经过验证的实机截图。
                模式切换会重新开始。应用资源完整离线，原作以 45 fps 运行。
                """)
            case "version":print("Dad 'n Me \(GameResources.version)")
            case "controls":print(GameControls.plainText)
            case "status":try printJSON(GameResources.verify())
            case "self-test":
                let result=try Diagnostics.player(options:o)
                if o.json {try printJSON(result)}
            case "snapshot":
                if o.scene=="playground" {_=try Diagnostics.player(options:o)}
                else {try Artwork.archivedScene(o.scene,to:o.out!,scale:o.scale)}
            case "render-icon":try Artwork.icon(to:o.out!,size:o.size)
            case "render-ui":try Artwork.renderUI(to:o.out!)
            default:
                app.setActivationPolicy(.regular)
                let delegate=GameDelegate(options:o);app.delegate=delegate
                withExtendedLifetime(delegate){app.run()}
            }
        }catch{
            FileHandle.standardError.write(Data(("Dad 'n Me: "+error.localizedDescription+"\n").utf8));exit(1)
        }
    }
    static func printJSON(_ value:[String:Any]) throws{
        let d=try JSONSerialization.data(withJSONObject:value,options:[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes])
        print(String(decoding:d,as:UTF8.self))
    }
}
@MainActor
final class GameDelegate:NSObject,NSApplicationDelegate {
    let options:Options
    var controller:GameWindow?
    init(options:Options){self.options=options}
    func applicationDidFinishLaunching(_ notification:Notification){
        do{
            controller=try GameWindow(options:options)
            let main=NSMenu(),appItem=NSMenuItem();main.addItem(appItem)
            let menu=NSMenu();appItem.submenu=menu
            menu.addItem(withTitle:"关于 Dad 'n Me",action:#selector(about),keyEquivalent:"").target=self
            menu.addItem(.separator())
            menu.addItem(withTitle:"退出 Dad 'n Me",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
            let gameItem=NSMenuItem();gameItem.title="游戏";main.addItem(gameItem)
            let gameMenu=NSMenu(title:"游戏");gameItem.submenu=gameMenu
            for (title,action,key) in [("重新开始",#selector(GameWindow.restartGame),"r"),("静音",#selector(GameWindow.toggleMute),"m"),("出招速查",#selector(GameWindow.showGuide),"?")] {
                gameMenu.addItem(withTitle:title,action:action,keyEquivalent:key).target=controller
            }
            let f=gameMenu.addItem(withTitle:"切换全屏",action:#selector(GameWindow.toggleFullscreen),keyEquivalent:"f")
            f.keyEquivalentModifierMask=[.control,.command];f.target=controller
            NSApplication.shared.mainMenu=main;controller?.showWindow(nil)
            NSApplication.shared.activate(ignoringOtherApps:true)
        }catch{FileHandle.standardError.write(Data((error.localizedDescription+"\n").utf8));NSApplication.shared.terminate(nil)}
    }
    @objc func about(){
        NSApplication.shared.orderFrontStandardAboutPanel(options:[
            .applicationName:"Dad 'n Me",.applicationVersion:GameResources.version,
            .credits:NSAttributedString(string:"原作：Dan Paladin · Tom Fulp\n音乐：Dustball\n2005 · Newgrounds\n\n离线 Ruffle 运行时 · Swift 6 原生外壳\n无限生命模式仅跳过玩家扣血。\n完整原作、作者署名及许可证随应用保留。")
        ])
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{true}
}
