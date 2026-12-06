import SwiftUI
import AppKit

struct Lobby: View {
    @ObservedObject var state: Session
    var body: some View {
        VStack(alignment:.leading, spacing:18) {
            HStack(alignment:.bottom) {
                VStack(alignment:.leading,spacing:6) {
                    Text("FLASH BRAWLERS").font(.system(size:13,weight:.heavy,design:.monospaced)).tracking(3).foregroundStyle(ember)
                    Text("4399 经典格斗打斗终极合集").font(.system(size:34,weight:.heavy))
                }
                Spacer()
                Text("\(state.library.games.count) 款原作").font(.system(size:13,weight:.semibold)).foregroundStyle(.secondary)
            }
            Divider()
            ScrollView {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:16),count:3),alignment:.leading,spacing:16) {
                    ForEach(state.library.games) { game in
                        Button { state.play(game) } label: {
                            VStack(alignment:.leading,spacing:0) {
                                GeometryReader { proxy in
                                    if let image=state.library.cover(game) {
                                        Image(nsImage:image).resizable().aspectRatio(contentMode:.fill).frame(width:proxy.size.width,height:proxy.size.height).clipped()
                                    }
                                }.aspectRatio(1.95,contentMode:.fit)
                                VStack(alignment:.leading,spacing:7) {
                                    HStack { Text(game.title).font(.system(size:19,weight:.bold)); Spacer(); Image(systemName:"play.fill").font(.caption).foregroundStyle(ember) }
                                    HStack { Text(game.subtitle); Spacer(); Text(game.versus ? "1–2 人" : "单人") }.font(.caption).foregroundStyle(.secondary)
                                    Text(game.summary).font(.system(size:12)).foregroundStyle(paper.opacity(0.77)).lineLimit(2).fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:.leading)
                                }.padding(13)
                            }.background(ink,in:RoundedRectangle(cornerRadius:12)).clipShape(RoundedRectangle(cornerRadius:12))
                        }.buttonStyle(.plain).accessibilityLabel("开始"+game.title)
                    }
                }.padding(.bottom,4)
            }
        }.padding(24).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).foregroundStyle(paper).background(lacquer).environment(\.colorScheme,.dark)
    }
}
struct Caps: View {
    let keys: [String]
    var body: some View {
        HStack(spacing:3) { ForEach(Array(keys.enumerated()),id:\.offset) { _, key in
            if ["＋","/"].contains(key) { Text(key).font(.caption).foregroundStyle(.secondary) }
            else { Text(key).font(.system(size:12,weight:.bold,design:.monospaced)).padding(.horizontal,6).frame(minWidth:23,minHeight:25).background(Color.white.opacity(0.09),in:RoundedRectangle(cornerRadius:5)) }
        }}
    }
}
struct Guide: View {
    let game: Edition
    @State private var fighterIndex = 0
    func card<Content:View>(_ title:String,@ViewBuilder content:()->Content)->some View {
        VStack(alignment:.leading,spacing:9){ Text(title).font(.headline).foregroundStyle(ember); content() }.padding(14).frame(maxWidth:.infinity,alignment:.leading).background(ink,in:RoundedRectangle(cornerRadius:12))
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:13){
                Text(game.title).font(.system(size:26,weight:.bold))
                Text("出招表").font(.system(size:13,weight:.semibold)).foregroundStyle(ember)
                card("键盘") {
                    HStack { Text("P1 移动"); Spacer(); Caps(keys:["W","A","S","D"]) }
                    if game.versus {
                        HStack { Text("P2 移动"); Spacer(); Caps(keys:["↑","←","↓","→"]) }
                        Text("P2 小键盘 1 / 2 / 3 / 4 / 5 / 6 对应 P1 的 J / K / L / U / I / O。").font(.caption).foregroundStyle(.secondary)
                    }
                }
                card(game.id == "wing" ? "草薙京 · 标准模式" : game.id == "bvn" ? "黑崎一护 · 基础与必杀" : "招式与行动") {
                    ForEach(Array(game.moves.enumerated()),id:\.offset) { index,move in
                        if index>0 { Divider() }
                        HStack { Text(move.name).font(.callout); Spacer(minLength:4); Caps(keys:move.keys) }
                    }
                    if ["wing","cf2","cf3"].contains(game.id) { Text("箭头按角色面向右侧标示，面向左侧时反向输入。").font(.caption).foregroundStyle(.secondary) }
                }
                if let fighters = game.fighters, !fighters.isEmpty {
                    let fighter = fighters[fighterIndex % fighters.count]
                    card("角色超必杀 · 标准模式") {
                        HStack {
                            Button { fighterIndex = (fighterIndex + fighters.count - 1) % fighters.count } label: { Image(systemName:"chevron.left") }.accessibilityLabel("上一位角色")
                            Spacer()
                            Text(fighter.name).font(.headline)
                            Spacer()
                            Button { fighterIndex = (fighterIndex + 1) % fighters.count } label: { Image(systemName:"chevron.right") }.accessibilityLabel("下一位角色")
                        }
                        ForEach(Array(fighter.moves.enumerated()), id:\.offset) { _, move in
                            HStack { Text(move.name).font(.callout); Spacer(minLength:3); Caps(keys:move.keys) }
                        }
                    }
                }
                card("手柄") {
                    Text("十字键或左摇杆移动。X / A / B 对应 J / K / L，Y / LB / RB 对应 U / I / O。").font(.callout)
                    if game.versus { Text("第二只手柄独立控制 P2。").font(.caption).foregroundStyle(.secondary) }
                    if ["cf4","cf5"].contains(game.id) { Text("右摇杆瞄准，X 或 RT 攻击。").font(.caption).foregroundStyle(.secondary) }
                }
            }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
        }.background(lacquer).foregroundStyle(paper).environment(\.colorScheme,.dark)
    }
}
struct PlayBar: View {
    @ObservedObject var state: Session
    let game: Edition
    var body: some View {
        HStack(spacing:12) {
            Button {state.host?.lobby()} label:{Label("大厅",systemImage:"chevron.left")}
            Text(game.title).font(.headline)
            Spacer()
            if game.versus { Toggle("双人练习",isOn:$state.two).toggleStyle(.checkbox).help("应用于下一次快捷对战") }
            Menu(game.versus ? "选择对手" : "选择关卡") { ForEach(Array(game.stages.enumerated()),id:\.offset){index,title in Button(title){state.host?.startStage(index)} };Divider();Button("重新从原作片头开始"){state.host?.play(game,original:true)} }.fixedSize().disabled(!state.ready)
            Menu("战斗辅助") {
                ForEach(1...game.players,id:\.self) { side in
                    Section("P"+String(side)){
                        ForEach(["hp","meter","ko"],id:\.self){ kind in
                            let key=kind+String(side)
                            let title=kind == "hp" ? "无限生命" : kind == "ko" ? "一击必杀" : game.resource
                            Button {state.host?.flag(key)} label: { Label(title,systemImage:state.flags.contains(key) ? "checkmark.circle.fill" : "circle") }
                        }
                    }
                }
            }.fixedSize().disabled(!state.ready)
            Button {state.host?.showGuide()} label:{Label("出招表",systemImage:"rectangle.on.rectangle")}
        }.padding(10)
    }
}
