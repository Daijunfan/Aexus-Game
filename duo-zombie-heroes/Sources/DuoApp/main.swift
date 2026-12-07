import AppKit
import Foundation

@MainActor
func playerResources()->URL{
    if let res=Bundle.main.resourceURL {
        let dir=res.appendingPathComponent("OriginalPlayer")
        if FileManager.default.fileExists(atPath:dir.appendingPathComponent("index.html").path){return dir}
    }
    return URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("OriginalPlayer")
}
let app=NSApplication.shared
let args=Array(CommandLine.arguments.dropFirst())
func value(_ flag:String)->String?{
    guard let i=args.firstIndex(of:flag),args.indices.contains(i+1) else{return nil};return args[i+1]
}
if args.isEmpty || args[0].hasPrefix("-psn_"){
    app.setActivationPolicy(.regular)
    let session=Session(resources:playerResources());app.delegate=session
    withExtendedLifetime(session){app.run()}
}else{
    app.setActivationPolicy(.prohibited)
    Task{@MainActor in
        do{
            switch args[0]{
            case "--self-test","audit":
                let native=try Diagnostics.checkNative(),movie=try await Diagnostics.checkMovie(playerResources(),value("--capture").map{URL(fileURLWithPath:$0)})
                let fombies=try await Diagnostics.checkMovie(playerResources(),edition:"fombies")
                if args[0]=="audit"{let data=try JSONSerialization.data(withJSONObject:["native":native,"boxhead":movie,"fombies":fombies],options:[.prettyPrinted,.sortedKeys]);FileHandle.standardOutput.write(data)}
            case "snapshot","render-icon":
                guard let file=value("--out") else{throw CheckError.failed("--out required")}
                let out=URL(fileURLWithPath:file)
                if args[0]=="render-icon"{guard let size=Int(value("--size") ?? "1024"),(16...4096).contains(size)else{throw CheckError.failed("size")};try Diagnostics.icon(out,size)}
                else{guard let scale=Double(value("--scale") ?? "2"),scale.isFinite,(0.25...4).contains(scale)else{throw CheckError.failed("scale")}
                    let scene=value("--scene") ?? "lobby"
                    if ["boxhead","fombies"].contains(scene){_=try await Diagnostics.checkMovie(playerResources(),out,edition:scene,scale:scale)}else{try Diagnostics.snapshot(scene,out,scale)}}
            case "--help","help":print("duo-zombie-heroes [--self-test | audit | snapshot --scene lobby|combat|shop|assist|keys|boxhead|fombies --out FILE --scale 2 | render-icon --out FILE --size 1024]")
            default:throw CheckError.failed("unknown command")
            }
            exit(0)
        }catch{FileHandle.standardError.write(Data((String(describing:error)+"\n").utf8));exit(1)}
    }
    app.run()
}
