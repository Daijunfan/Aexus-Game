import Foundation
import OldGamesArcadeCore

struct Identity: Sendable {
    let name:String,english:String,tag:String,help:[String],accent:UInt32,ground:UInt32
    init(_ n:String,_ e:String,_ tag:String,_ help:[String],_ accent:UInt32,_ ground:UInt32) {
        name=n;english=e;self.tag=tag;self.help=help;self.accent=accent;self.ground=ground
    }
}
let identities = [
    Identity("五子棋","Gomoku","竹庭",["轮流落下一子。","横、竖或斜向连成五子即胜。"],0xF1C47E,0xA87E4D),
    Identity("围棋","Go","九路棋院",["包围对手的最后一口气即可提子。","双方连续停着后数子，白贴六目半。"],0xF3D38D,0xB89156),
    Identity("国际象棋","Chess","皇家棋室",["选择白棋，再选高亮格。","将死黑王取胜。兵到底线可升变。"],0xE7CBA2,0x6A5947),
    Identity("中国象棋","Xiangqi","楚河汉界",["红方先走。炮隔子吃，马走日。","困毙或将死敌将即可取胜。"],0xF5AD79,0xAE794F),
    Identity("黑白棋","Reversi","翡翠会馆",["点亮格落子，夹住的白子会翻面。","双方无着时，盘上子多者胜。"],0x7ED6AA,0x205C4D),
    Identity("西洋跳棋","English Draughts","红黑竞技场",["斜向前进；有子可跳时必须跳。","可连续跳吃，抵达底线升王。"],0xFF967C,0x7C4940),
    Identity("中国跳棋","Chinese Checkers","六芒星庭",["沿六个方向移一格或隔子连续跳。","先把十枚棋子送至对面营地即胜。"],0x97DACC,0x23545B),
    Identity("四子棋","Connect Four","垂直棋塔",["点一列，从顶端落下一枚棋子。","横、竖或斜向连成四子即胜。"],0xF8CA64,0x245A85),
    Identity("六贯棋","Hex","连通领域",["蓝方连接上边与下边。","橙方连接左右边。相邻同色格互通。"],0x7BD2E8,0x2A5866),
    Identity("磨坊棋","Nine Men's Morris","磨坊广场",["先放九子，然后沿线移子。","成三可提敌子；仅剩三子可以飞。"],0xF4C587,0x776047),
    Identity("播棋","Kalah","撒哈拉石坑",["选下排任一有籽坑，逆时针播籽。","末籽落己仓续手，落己空坑可俘获。"],0xFFD292,0x875632),
    Identity("翻转棋","Ataxx","孢子庭园",["落到邻格可复制，距两格则跳跃。","落点四周的敌子都会同化。"],0xB6E47F,0x385B3D),
    Identity("亚马逊棋","Amazons","箭羽迷宫",["任选己方弓手沿直线或斜线移动。","然后射箭封一格，困住对手即胜。"],0xE5AEF7,0x60456C),
    Identity("斗兽棋","Dou Shou Qi","山林河谷",["大兽吃小兽，鼠可吃象、涉水。","狮虎可越河；攻入对方兽穴即胜。"],0xEBC973,0x526D41),
    Identity("海战棋","Battleship","北海巡弋",["点选敌方海域试射。红点代表命中。","击沉五艘战舰取胜。右方为己方海图。"],0x82D9E6,0x285871)
]
extension Table {
    /// Level 1 teaches the opening. Levels 2 and 3 enter a different playable midgame.
    static func challenge(_ kind:Int,_ level:Int)->Table {
        var t=Table(kind,max(1,level))
        guard level>1 && kind != 14 else{return t}
        if kind==2 {
            let book = level==2 ? [(52,36),(12,28),(62,45),(1,18),(61,34),(5,26)] : [(51,35),(11,27),(50,34),(12,20),(57,42),(6,21),(58,30),(5,12)]
            for (a,b) in book {
                guard let m=t.royalMoves(a).first(where:{$0.b==b}) else{break}
                t.play(m)
            }
            return t
        }
        let target=level==2 ? 4:10
        var state=UInt64(157+kind*29+level*349)
        for _ in 0..<(target+10) {
            if (t.ply>=target && t.side==1 && t.must<0) || t.result != 0 {break}
            let choices=t.legal().filter{$0.a>=0}
            if choices.isEmpty {break}
            state=state &* 6364136223846793005 &+ 1
            let index=Int((state>>33)%UInt64(choices.count))
            t.play(choices[index])
        }
        if t.side != 1 || t.result != 0 {return Table(kind,level)}
        return t
    }
}

final class BoardGame: ArcadeGame {
    var board:Table, options:[Move],selected = -1,cursor:Int,delay=0,promotion=5
    var repetition:[String:Int]=[:]
    var motionTicks=0, motionFrom = -1, motionTo = -1
    var changedCells:[Int]=[]
    var tones:[ArcadeTone]=[]
    let id:Identity
    init(_ kind:Int,_ level:Int) {
        board=Table.challenge(kind,level);id=identities[kind];options=board.legal()
        cursor=options.first(where:{$0.a>=0})?.a ?? 0
    }
    var score:Int {max(0,board.ply + (board.result==1 ? 1000:0))}
    var outcome:Outcome {
        switch board.result {case 1:return .won;case -1:return .lost;case 2:return .draw;default:return .playing}
    }
    var stateKey:String {
        "\(board.cells)|\(board.side)|\(board.result)|\(board.ply)|\(board.must)|\(board.hits)"
    }
    func move(_ m:Move) {
        let previous=board.cells
        board.play(m);selected = -1
        motionTicks=18;motionFrom=m.b>=0 ? m.a:-1;motionTo=m.b>=0 ? m.b:m.a
        changedCells=previous.indices.filter{previous[$0] != board.cells[$0]}
        strike(m,previous)
        if [2,3,5,6,9,11,13].contains(board.kind) && board.must<0 && board.result==0 {
            let key="\(board.cells)|\(board.side)|\(board.castle)|\(board.ep)|\(board.reserve)"
            repetition[key,default:0]+=1
            if repetition[key,default:0]>=3 {board.result=2}
        }
        options=board.legal()
        if board.kind==5 && board.must>=0 {selected=board.must}
        delay=20
    }
    func request(_ i:Int) {
        if board.kind==7,let m=options.first(where:{$0.a%board.w==i%board.w}) {move(m);return}
        if selected>=0 {
            let dest=options.filter{$0.a==selected && $0.b==i}
            if let m=dest.first(where:{$0.c==promotion}) ?? dest.first {move(m);return}
        }
        if let m=options.first(where:{$0.a==i && $0.b<0}) {move(m);return}
        if options.contains(where:{$0.a==i}) {selected=i}
    }
    func step(_ f:InputFrame) {
        motionTicks=max(0,motionTicks-1)
        guard board.result==0 else{return}
        if board.side == -1 {
            if delay>0{delay-=1;return}
            if let best=options.map({($0,board.priority($0))}).max(by:{$0.1<$1.1}) {move(best.0)}
            return
        }
        let layout=BoardLayout(t:board)
        if f.pressed.contains(.alt) {
            if board.kind==1 {move(Move(-1));return}
            if board.kind==2 {promotion=[5:4,4:3,3:2,2:5][promotion] ?? 5}
            if board.must<0{selected = -1}
        }
        for (key,dx,dy) in [(Button.left,-1,0),(.right,1,0),(.up,0,-1),(.down,0,1)] where f.pressed.contains(key) {
            if board.kind==9 || board.kind==10 {cursor=(cursor+dx+dy+board.cells.count)%board.cells.count}
            else if let target=board.off(cursor,dx,dy),board.kind != 6 || board.cells[target] != 99 {cursor=target}
        }
        if f.pressed.contains(.click) {
            if board.kind==1 && f.x>609 && f.y>396 && f.y<444 {move(Move(-1));return}
            if let i=layout.pick(f.x,f.y){cursor=i;request(i)}
        } else if f.pressed.contains(.action){request(cursor)}
    }
    var legalHints:Set<Int> {
        if selected>=0 {return Set(options.filter{$0.a==selected}.map{$0.b})}
        if [4,5,10].contains(board.kind) || board.must>=0 {return Set(options.map{$0.a})}
        return []
    }
    func demo(_ tick:Int)->InputFrame {
        guard tick==4 || tick==12,let m=options.first(where:{$0.a>=0}) else{return InputFrame()}
        let i=tick==4 ? m.a:m.b
        guard i>=0 else{return InputFrame()}
        let (x,y)=BoardLayout(t:board).point(i)
        return InputFrame(held:[.click],pressed:[.click],x:x,y:y)
    }
}
public enum Pack11Games {
    public static let all:[Cartridge] = identities.enumerated().map { index,item in
        let model=Table(index,1),layout=BoardLayout(t:model)
        let choices=model.legal()
        let preferred:Move?
        switch index {
        case 0,8:preferred=choices.first{$0.a==model.cells.count/2}
        case 1:preferred=choices.first{$0.a==2*model.w+2}
        case 2:preferred=choices.first{$0.a==52 && $0.b==36}
        case 3:preferred=choices.first{$0.a==64 && $0.b==67}
        case 7:preferred=choices.first{$0.a%model.w==3}
        case 14:preferred=choices.first{model.fleets[1][$0.a]>0}
        default:preferred=nil
        }
        let opening=preferred ?? choices.first(where:{$0.a>=0}) ?? Move(0)
        let first=layout.point(opening.a),second=opening.b<0 ? first:layout.point(opening.b),multi=opening.b>=0
        var arrow:(Double,Double)?
        if index==12 {
            var after=model;after.play(opening)
            if let shot=after.legal().first {arrow=layout.point(shot.a)}
        }
        let third=arrow
        return Cartridge(String(format:"pack11-%02d",index+1),item.name,item.english,"棋盘策略",item.help.joined()+" 鼠标点选，方向键移动光标，主键确认。",
            make:{BoardGame(index,$0)}, demo:{tick in
                if tick==19,let p=third {return InputFrame(held:[.click],pressed:[.click],x:p.0,y:p.1)}
                if tick==4 || (tick==12 && multi){
                    let p=tick==4 ? first:second
                    return InputFrame(held:[.click],pressed:[.click],x:p.0,y:p.1)
                }
                return InputFrame()
            })
    }
}
