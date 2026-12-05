import Foundation
import OldGamesArcadeCore

public enum Pack20Games {
    private static let names = [
        ("太鼓达人", "Taiko no Tatsujin", "动作键敲红鼓面，副键敲蓝鼓边。金色鼓可连续敲击。"),
        ("节奏天国", "Rhythm Heaven", "听蓝鸟唱四拍，接着用动作键模仿其节奏。第一句是快速引子。"),
        ("劲舞团", "Audition Online", "方向键输入整组舞步，金色区域按动作键确认。"),
        ("吉他英雄", "Guitar Hero", "方向键按品格，动作键拨弦，拖尾按住。攒满四格后用副键开启双倍得分。"),
        ("跳舞机", "Dance Dance Revolution", "箭头到达顶部时按对应方向，长箭头按住，双箭头同时踩。"),
        ("节奏医生", "Rhythm Doctor", "数七次脉冲，在第七拍按动作键。快速引子过后节拍放慢。"),
        ("押忍应援团", "Osu! Tatakae! Ouendan", "按序点圈。鼠标按住拖过滑条，转盘时按住并绕圆心旋转。"),
        ("啪嗒砰", "Patapon", "四拍一令。←←←→行军，→→←→击鼓突击，↓↓←→挡击。"),
        ("钢琴块", "Piano Tiles", "点击最下方黑键或按对应方向，连续弹奏指定音数。"),
        ("劲爆节拍", "Beatmania", "方向键演奏前四轨，拖转左侧唱盘或按副键刮碟。长音持续按住，命中可恢复能量。"),
        ("打地鼠", "Whac-A-Mole", "点击地鼠或用方向键选洞、动作键挥锤。金色加分，避开白兔。"),
        ("节拍方块", "Bit.Trip Beat", "上下移动挡板或按住鼠标定位，将音符弹回。"),
        ("双刃战士", "Double Edged", "四向移动、动作键连斩、副键盾防。贴敌按副键擒拿，松开或攻击投掷。二号玩家输入即可加入。"),
        ("寻找不同", "Spot the Difference", "点击两枚邮票的差异，也可方向键移动光标、动作键确认。误点扣三秒。"),
        ("记忆序列", "Simon", "观察声光序列，轮到你时依次点击灯光或按其方向。")
    ]
    public static let all:[Cartridge] = names.enumerated().map { n, info in
        Cartridge(String(format:"pack20-%02d",n+1),info.0,info.1,"节奏与休闲",info.2,make:{ level in
            switch n {
            case 0:return Taiko(level)
            case 1:return EchoBirds(level)
            case 2:return Audition(level)
            case 3:return Highway(level,.guitar)
            case 4:return Highway(level,.dance)
            case 5:return PulseDoctor(level)
            case 6:return CircleClub(level)
            case 7:return DrumMarch(level)
            case 8:return PianoTiles20(level)
            case 9:return Highway(level,.turntable)
            case 10:return MoleGarden(level)
            case 11:return BeatPaddle(level)
            case 12:return TwinBlades(level)
            case 13:return Difference(level)
            default:return Simon20(level)
            }
        },demo:{ frame in demonstration(n,frame) })
    }
    private static func demonstration(_ n:Int,_ t:Int)->InputFrame {
        func tap(_ b:Button)->InputFrame {InputFrame(held:[b],pressed:[b])}
        switch n {
        case 0: if t==47 || t==111 {return tap(.action)}
        case 1: if t==101 {return tap(.action)}
        case 2:
            let phrase: [Button] = [.left,.up,.up,.left]
            if t>=12 && t<60 && (t-12)%12==0 {return tap(phrase[(t-12)/12])}
        case 3: if t==49 {return InputFrame(held:[.left,.action],pressed:[.left,.action])}
        case 4,9: if t==49 {return tap(.left)}
        case 5: if t==107 {return tap(.action)}
        case 6: if t==53 {return InputFrame(held:[.click],pressed:[.click],x:240,y:178)}
        case 7: if t==44 || t==108 {return tap(.left)}
        case 8: if t==15 {return tap(.left)};if t==48 {return tap(.right)};if t==84 {return tap(.up)}
        case 10: if t==12 {return tap(.action)};if t==62 {return tap(.left)}
        case 11: if t>20 && t<70 {return InputFrame(held:[.up])}
        case 12: return InputFrame(held:[.right],pressed:t%29==5 ? [.action]:[])
        case 13: if t==20 {return InputFrame(held:[.click],pressed:[.click],x:134,y:187)}
        case 14: if t==92 {return tap(.left)}
        default:break
        }
        return InputFrame()
    }
}
