import AppKit
import SwiftUI

private let ink=Color(red:0.052,green:0.089,blue:0.093)
private let card=Color(red:0.091,green:0.137,blue:0.140)
private let cream=Color(red:0.96,green:0.94,blue:0.84)
private let accent=Color(red:0.96,green:0.69,blue:0.27)
private let muted=Color(red:0.66,green:0.73,blue:0.69)
func mono(_ size:CGFloat,_ weight:Font.Weight = .medium)->Font { .system(size:size,weight:weight,design:.monospaced) }

@MainActor final class Selection:ObservableObject {
    @Published var id:String
    @Published var flags:Set<String>=[]
    @Published var gun=""
    @Published var feedback=""
    init(_ id:String){self.id=id}
}
struct FittingScroll<Content:View>:View{
    @ViewBuilder let content:()->Content
    var body:some View{ViewThatFits(in:.vertical){content().fixedSize(horizontal:false,vertical:true);ScrollView{content()}}}
}
struct Shot:View {
    let root:URL
    let id:String
    var body:some View {
        GeometryReader { geo in
            if let img=NSImage(contentsOf:root.appendingPathComponent("assets/\(id).png")) {
                Image(nsImage:img).resizable().interpolation(.none).scaledToFill().frame(width:geo.size.width,height:geo.size.height).clipped()
            } else { card }
        }
    }
}
struct Lobby:View {
    let collection:Collection
    @ObservedObject var selection:Selection
    let launch:()->Void
    var current:Edition {collection.games.first{$0.id==selection.id} ?? collection.games[0]}
    var body:some View {
        VStack(alignment:.leading,spacing:0){
            HStack {
                RoundedRectangle(cornerRadius:2).fill(accent).frame(width:7,height:26)
                Text("RUN & GUN").font(mono(24,.heavy)).tracking(1.5)
                Text("CLASSICS").font(mono(12)).foregroundStyle(muted)
                Spacer()
                Text("FC  /  FLASH").font(mono(12)).foregroundStyle(muted)
            }.padding(.horizontal,26).frame(height:61)
            Divider().overlay(muted.opacity(0.4))
            HStack(alignment:.top,spacing:20){
                VStack(alignment:.leading,spacing:13){
                    Text("魂斗罗 & 合金弹头").font(.system(size:29,weight:.heavy))
                    Text("经典横版射击合集").font(.system(size:15)).foregroundStyle(muted)
                    FittingScroll {
                        VStack(alignment:.leading,spacing:4){
                            ForEach([true,false],id:\.self){ nes in
                                Text(nes ? "FC  红白机":"FLASH  经典动作").font(mono(11,.bold)).tracking(1.3).foregroundStyle(accent).padding(.top,12).padding(.bottom,4)
                                ForEach(collection.games.filter{$0.isNES==nes},id:\.id){ g in
                                    Button { selection.id=g.id } label:{
                                        HStack{Rectangle().fill(selection.id==g.id ? accent:.clear).frame(width:3);Text(g.title).font(.system(size:14,weight:selection.id==g.id ? .bold:.medium));Spacer();if selection.id==g.id{Image(systemName:"chevron.right").font(mono(11))}}.padding(.trailing,12).frame(height:34).background(selection.id==g.id ? card : .clear)
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }.frame(width:235)
                VStack(alignment:.leading,spacing:0){
                    ZStack(alignment:.bottomLeading){
                        Shot(root:collection.root,id:current.id)
                        LinearGradient(colors:[.clear,.black.opacity(0.7)],startPoint:.center,endPoint:.bottom)
                        Text(current.isNES ? "NINTENDO ENTERTAINMENT SYSTEM":"FLASH PLAYER ARCHIVE").font(mono(11,.bold)).tracking(1.3).foregroundStyle(.white).padding(15)
                    }.clipShape(RoundedRectangle(cornerRadius:8)).frame(maxHeight:.infinity)
                    HStack(alignment:.bottom){
                        VStack(alignment:.leading,spacing:5){
                            Text(current.english.uppercased()).font(mono(12,.semibold)).tracking(1).foregroundStyle(accent)
                            Text(current.title).font(.system(size:33,weight:.heavy))
                            Text(current.isNES ? "本地双人合作    /    NES 卡带":"单人动作射击    /    Flash 原作").foregroundStyle(muted).font(.system(size:13))
                        }
                        Spacer()
                        Button(action:launch){Label("开始游戏",systemImage:"play.fill").font(.system(size:15,weight:.bold)).padding(.horizontal,16).frame(height:43).background(accent).foregroundStyle(ink).clipShape(RoundedRectangle(cornerRadius:6))}.buttonStyle(.plain)
                    }.padding(.top,18)
                }.padding(16).background(card).clipShape(RoundedRectangle(cornerRadius:12))
            }.padding(24)
        }.foregroundStyle(cream).background(ink).preferredColorScheme(.dark)
    }
}
struct Guide:View {
    let g:Edition
    let cheats:Bool
    @ObservedObject var selection:Selection
    let action:(String,Any)->Void
    func tile(_ key:String,_ label:String,_ color:Color = cream)->some View{
        HStack(spacing:12){Text(key).font(mono(12,.bold)).frame(minWidth:56).padding(.vertical,6).background(ink).clipShape(RoundedRectangle(cornerRadius:4)).foregroundStyle(color);Text(label).font(.system(size:13));Spacer()}.padding(8).background(card).clipShape(RoundedRectangle(cornerRadius:6))
    }
    func toggle(_ id:String,_ title:String)->some View{
        let on=selection.flags.contains(id)
        return Button{action(id,!on)} label:{tile(on ? "ON":"OFF",title,on ? accent:muted)}.buttonStyle(.plain)
    }
    var body:some View{
        VStack(alignment:.leading,spacing:12){
            Text(g.english.uppercased()).font(mono(11,.bold)).tracking(1).foregroundStyle(accent)
            Text(cheats ? "实时金手指":"操作指南").font(.system(size:25,weight:.heavy))
            if cheats{
                FittingScroll{
                    VStack(alignment:.leading,spacing:7){
                        toggle("life","无限生命")
                        if g.isNES{
                            Button{action("stock",true)} label:{tile("+30","补充至 30 命")}.buttonStyle(.plain)
                            toggle("shield","无敌护盾")
                            if g.id != "contra-force"{
                                Text("锁定武器").font(.headline).padding(.top,5)
                                HStack{ForEach(["","M","F","L","S"],id:\.self){ w in
                                    Button{action("gun",w)}label:{Text(w.isEmpty ? "原版":w).font(mono(12,.bold)).padding(8).background(selection.gun==w ? accent:card).foregroundStyle(selection.gun==w ? ink:cream).cornerRadius(4)}.buttonStyle(.plain)
                                }}
                            }
                        }else{
                            if g.id=="brutal-2" || g.id.hasPrefix("commando"){toggle("ammo","无限弹药 / 手雷")}else{tile("∞","原作射击不耗弹",accent)}
                            toggle("hit","一击必杀")
                        }
                        Text("直达关卡").font(.headline).padding(.top,7)
                        LazyVGrid(columns:[GridItem(.adaptive(minimum:38))],spacing:6){ForEach(1...g.stages,id:\.self){i in Button{action("stage",i)}label:{Text(String(format:"%02d",i)).font(mono(13,.bold)).frame(maxWidth:.infinity).padding(.vertical,8).background(card).cornerRadius(4)}.buttonStyle(.plain)}}
                        if !selection.feedback.isEmpty{Text(selection.feedback).foregroundStyle(accent).font(.caption)}
                    }
                }
            }else{
                FittingScroll{VStack(alignment:.leading,spacing:8){
                    if g.isNES{tile("1P","玩家一");tile("WASD","移动 / 瞄准");tile("J   K","射击 / 跳跃");tile("↩   ⇥","开始 / 选择");tile("2P","玩家二");tile("↑ ↓ ← →","移动 / 瞄准");tile("/   .","射击 / 跳跃");tile("手柄","十字键移动 · A 跳跃 · B 射击")}
                    else{ForEach(g.controls.components(separatedBy:" · "),id:\.self){part in
                        let s=part.split(separator:" ",maxSplits:1)
                        tile(String(s.first ?? ""),s.count>1 ? String(s[1]):"")
                    }}
                }}
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).background(ink).foregroundStyle(cream).preferredColorScheme(.dark)
    }
}
