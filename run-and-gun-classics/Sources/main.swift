import AppKit
let args=CommandLine.arguments
do {
    let c=try Collection()
    if args.contains("list") || args.contains("list-games"){for g in c.games{print("\(g.id)\t\(g.title)\t\(g.engine)")};exit(0)}
    if args.contains("--help"){print("run-and-gun-classics [--game ID | list | --self-test]");exit(0)}
    if let i=args.firstIndex(of:"--game"),i+1>=args.count || !c.games.contains(where:{$0.id==args[i+1]}){throw Failure("未知游戏 ID")}
    let app=NSApplication.shared
    if args.contains("--self-test") || args.contains("--capture"){app.setActivationPolicy(.prohibited)}
    MainActor.assumeIsolated { let delegate=App(c);app.delegate=delegate;withExtendedLifetime(delegate){app.run()} }
} catch {FileHandle.standardError.write(Data((error.localizedDescription+"\n").utf8));exit(1)}
