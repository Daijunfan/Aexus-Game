import Foundation
import OldGamesArcadeCore

struct StreetLook {
    let name:String
    let sign:String
    let sky:UInt32
    let back:UInt32
    let floor:UInt32
    let light:UInt32
    let ink:UInt32
    let places:[String]
    func district(_ n:Int)->String { places[min(places.count-1,max(0,n-1))] }
}

private let streetLooks:[StreetLook] = [
    .init(name:"狂扁小朋友",sign:"PLAY YARD",sky:0xf3b670,back:0x877c83,floor:0x79798c,light:0xffcb63,ink:0x9855ba,places:["放学时刻","滑板公园","篮球场"]),
    .init(name:"闪客快打",sign:"NIGHT JOBS",sky:0x525674,back:0x484953,floor:0x58565c,light:0xffb956,ink:0x384853,places:["霓虹街","车库","拳场"]),
    .init(name:"双截龙",sign:"TWIN DRAGON",sky:0xcd8a89,back:0x805857,floor:0x686575,light:0xffb77f,ink:0x427fc5,places:["车库前街","货运码头","石墙要塞"]),
    .init(name:"吞食天地II",sign:"虎 牢 關",sky:0xf0c68e,back:0x79765c,floor:0xb49063,light:0xffd47d,ink:0x3d9a72,places:["古道","渡口","关城"]),
    .init(name:"快打旋风",sign:"METRO CITY",sky:0xdb9379,back:0x8c6766,floor:0x686272,light:0xffbb56,ink:0x669857,places:["后街","地铁站","工业区"]),
    .init(name:"怒之铁拳",sign:"BARE KNUCKLE",sky:0x35354d,back:0x493d61,floor:0x484563,light:0x79e2ec,ink:0x458dcc,places:["雨夜霓虹","港湾","摩天楼顶"]),
    .init(name:"圆桌骑士",sign:"CAMELOT",sky:0xa7aab3,back:0x6b6975,floor:0x8c806e,light:0xffdb91,ink:0x9aa9ca,places:["城外营地","垛口","王庭"]),
    .init(name:"名将",sign:"METRO 2026",sky:0x607d95,back:0x494e68,floor:0x69788a,light:0x84f3dc,ink:0x3c86c9,places:["未来警署","装配线","控制中心"]),
    .init(name:"恐龙快打",sign:"XENO GARAGE",sky:0xb8c697,back:0x5c7b65,floor:0x898774,light:0xffda65,ink:0x5b9865,places:["荒原车场","雨林","实验基地"]),
    .init(name:"惩罚者",sign:"PIER 07",sky:0x6b7885,back:0x535d70,floor:0x656671,light:0xf2ad74,ink:0x394956,places:["货运码头","仓储区","装甲库"]),
    .init(name:"忍者棒球",sign:"HOME FIELD",sky:0x72a9b9,back:0x527b88,floor:0xad8765,light:0xffdf66,ink:0xcf4948,places:["球场外野","练习区","冠军看台"]),
    .init(name:"战斧",sign:"DEATH ADDER",sky:0xd69481,back:0x766572,floor:0x98806a,light:0xf5cf82,ink:0xb56648,places:["蛮族荒野","巨龟背","魔王城"]),
    .init(name:"热血物语",sign:"商 店 街",sky:0xf3b978,back:0x94736b,floor:0x9c8580,light:0xffdf82,ink:0xdbe1df,places:["花园商店街","河岸食堂","冷峰校门"]),
    .init(name:"异形对铁血战士",sign:"COLONY  /  17",sky:0x243d48,back:0x2d5254,floor:0x405756,light:0x9df282,ink:0x7b9c79,places:["殖民地舱门","冷凝室","巢穴母体"]),
    .init(name:"城堡破坏者",sign:"KING'S ROAD",sky:0x9ccacf,back:0x657e75,floor:0x9c9b6e,light:0xffcf75,ink:0xec9145,places:["苹果林","黑石桥","壁炉王座"])
]
func streetLook(_ style:Int)->StreetLook { streetLooks[min(14,max(0,style-1))] }

func streetScene(_ c:Canvas,_ style:Int,_ wave:Int,_ level:Int,_ s:StreetLook) {
    c.rect(0,64,960,415,s.sky)
    let stone:UInt32 = 0x263241
    let offset = Double(wave*28+level*11)
    if [4,7,9,12,15].contains(style) {
        c.circle(797,119,32,0xffdfa3,0.87)
        for k in 0..<11 {
            let px = Double(k)*100-offset
            let h = Double((k*37+style*21)%69)
            c.line(px-61,218,px+44,145-h/2,48,s.back,0.48)
            c.line(px+44,145-h/2,px+133,219,48,s.back,0.48)
        }
        if [4,7,12,15].contains(style) {
            for k in 0..<11 {
                let px = Double(k)*101-16
                c.rect(px,188,102,77,s.back)
                c.rect(px,169,29,22,s.back)
                c.rect(px+49,169,27,22,s.back)
                for j in 0..<3 {
                    c.line(px,204+Double(j)*18,px+99,204+Double(j)*18,2,stone,0.22)
                    c.line(px+Double((j%2)*46),189+Double(j)*18,px+Double((j%2)*46),204+Double(j)*18,2,stone,0.22)
                }
                if k%3 == 1 {
                    c.rect(px+26,172,30,63,style==4 ? 0xb33d3d : 0x913f4e)
                    c.line(px+39,183,px+39,215,3,s.light)
                    c.line(px+31,193,px+48,193,3,s.light)
                }
            }
        } else {
            for k in 0..<9 {
                let px = Double(k)*120
                c.line(px+14,267,px+37,154,13,stone)
                for j in 0..<5 {
                    let a=Double(j)*0.68
                    c.line(px+37,154,px+37+cos(a)*51,161-sin(a)*34,10,s.back)
                }
            }
        }
    } else if [8,14].contains(style) {
        for k in 0..<8 {
            let px = Double(k)*134-10
            c.rect(px,80,128,188,s.back)
            c.rect(px+9,103,110,112,stone)
            for j in 0..<5 { c.line(px+17,118+Double(j)*18,px+109,116+Double(j)*18,3,s.sky) }
            c.line(px+5,240,px+115,240,8,s.light,0.57)
            if style==14 {
                c.line(px+10,87,px+77,132,15,0x1a3738)
                c.line(px+77,132,px+102,226,12,0x1a3738)
                for j in 0..<5 { c.line(px+17+Double(j*11),93+Double(j*8),px+22+Double(j*11),86+Double(j*8),3,0x7c9d87) }
            }
        }
    } else if [1,11].contains(style) {
        for k in 0..<3 {
            let py=140.0+Double(k)*22
            c.rect(0,py,960,20,s.back)
            for j in 0..<40 {
                let px=Double(j)*26+Double(k%2)*11
                c.rect(px,py+3,17,9,(j+k)%3==0 ? s.light : stone,0.56)
            }
        }
        for k in 0..<42 {
            let px=Double(k)*26-50
            c.line(px,212,px+52,266,1,stone,0.58)
            c.line(px,266,px+52,212,1,stone,0.58)
        }
        c.line(0,212,960,212,4,stone)
        if style==1 {
            c.rect(692,120,79,45,0xf2d9a8)
            c.rect(714,140,35,20,s.back)
            c.line(712,162,748,162,4,0xd46a4a)
            c.rect(766,122,5,136,stone)
        } else { c.rect(812,80,6,170,0xfade54) }
    } else {
        for k in 0..<12 {
            let px=Double(k)*92-offset
            let py=93+Double((k*17+level*13+style*9)%64)
            c.rect(px,py,89,190,s.back)
            for j in 0..<3 {
                for h in 0..<3 {
                    c.rect(px+9+Double(j*24),py+13+Double(h*27),13,10,(k+j+h)%4==0 ? s.light : stone,0.66)
                }
            }
        }
        for k in 0..<5 {
            let px=Double(k)*205-offset*0.5
            c.rect(px,208,187,58,stone)
            if style==13 {
                for j in 0..<11 { c.rect(px+Double(j)*17,198,17,14,j%2==0 ? s.light : 0xc85b50) }
                c.rect(px+13,221,60,42,0xb4c7af)
                c.rect(px+92,221,72,26,0xe0c38e)
            } else {
                for j in 0..<5 { c.line(px+8,215+Double(j*9),px+176,215+Double(j*9),2,s.back) }
            }
        }
    }
    c.rect(370,105,220,31,stone,0.92)
    c.rect(370,135,220,2,s.light)
    c.text(s.sign,390,111,16,s.light)
    c.rect(0,266,960,213,s.floor)
    c.rect(0,267,960,7,s.back)
    for k in 0..<8 {
        let px=Double(k)*175-150
        c.line(480+(px-480)*0.67,274,px,477,1,stone,0.19)
    }
    for yy in [298.0,347,414,467] { c.line(0,yy,960,yy,1,stone,0.18) }
    for k in 0..<17 {
        let px=Double((k*107+style*13+wave*47)%960)
        let py=Double(281+(k*53)%183)
        c.line(px,py,px+7+Double(k%6),py,2,s.back,0.6)
    }
    if style==11 { c.line(99,479,700,274,3,0xffe5bd); c.line(700,274,938,405,3,0xffe5bd) }
}

func streetActor(_ c:Canvas,_ x:Double,_ y:Double,_ d:Double,_ style:Int,_ coat:UInt32,_ gait:Int,_ attacking:Bool,_ foe:Bool,_ boss:Bool, shadow:Bool = true) {
    let scale = boss ? 1.22 : 1.0
    let edge:UInt32 = 0x222534, skin:UInt32 = (style==1 && !foe) ? 0xbaa3ce : 0xf0ba8d
    let phase = sin(Double(gait)*0.115)
    func r(_ dx:Double,_ dy:Double,_ w:Double,_ h:Double,_ col:UInt32) {
        c.rect(x+(d>0 ? dx : -dx-w)*scale,y+dy*scale,w*scale,h*scale,col)
    }
    func l(_ a:Double,_ b:Double,_ e:Double,_ f:Double,_ w:Double,_ col:UInt32) {
        c.line(x+a*d*scale,y+b*scale,x+e*d*scale,y+f*scale,w*scale,col)
    }
    if shadow { c.line(x-18*scale,y+2,x+15*scale,y+2,8,edge,0.30) }
    l(-7,-28,-10-phase*5,-4,11,edge)
    l(5,-28,9+phase*5,-4,11,edge)
    r(-15-phase*5,-6,16,6,0x3c3a40)
    r(5+phase*5,-6,16,6,0x45414a)
    r(-13,-51,27,25,edge)
    r(-12,-51,24,21,coat)
    r(-12,-30,25,4,style%3==0 ? 0xdc9c64 : 0x393a46)
    r(-9,-62,20,13,edge)
    r(-7,-61,18,10,skin)
    r(-11,-67,20,7,edge)
    r(5,-58,5,2,edge)
    l(-10,-48,-16,-36,9,coat)
    l(-16,-36,-10,-31,7,skin)
    if attacking {
        l(9,-47,23,-47,10,coat); l(23,-47,38,-46,8,skin)
        r(34,-51,9,9,skin)
    } else {
        l(8,-47,16,-40,10,coat); l(16,-40,21,-47,7,skin)
    }
    switch style {
    case 1:
        r(-12,-66,25,13,0x714581); r(-7,-60,6,4,0xffdc93); r(5,-60,6,4,0xffdc93)
        r(-14,-50,7,20,0xa469c0)
    case 2,3,6,13:
        r(-11,-65,22,5,style==3 ? 0xba3e44 : edge)
        l(-7,-50,0,-41,3,style==13 ? edge : 0xffe6b0)
        if style==3 || style==6 { r(-19,-63,10,3,0xc94751) }
    case 4,7,12:
        r(-11,-68,21,8,coat); r(1,-74,6,8,0xe5a652)
        l(-9,-49,8,-31,4,0xe6c58f)
        l(attacking ? 38 : 20,-46,attacking ? 77 : 29,attacking ? -54 : -77,4,0xd7e3de)
    case 5: r(-9,-61,18,4,0x3c393b); r(-8,-47,15,7,skin)
    case 8,11,15:
        r(-12,-69,24,16,coat); r(-3,-63,16,5,edge); r(4,-62,8,2,0xa5f1ee)
        if style==11 { l(21,-44,attacking ? 67 : -2,attacking ? -53 : -78,6,0xf2c166) }
    case 9: r(-12,-67,23,5,0xf5c34d); r(-16,-63,9,4,0xd79e32)
    case 10:
        r(-4,-48,11,9,0xece7d7); r(-2,-39,7,3,0xece7d7); r(-2,-45,3,3,edge); r(3,-45,3,3,edge)
    case 14:
        r(-12,-70,26,18,0x919f89); r(4,-63,10,3,0xd46a55)
        for k in 0..<3 { l(-9-Double(k*2),-62,-8-Double(k*4),-44+Double(k*3),3,edge) }
        l(19,-45,attacking ? 59 : 31,-58,2,0xcdd9c2)
    default:
        if boss { r(-13,-68,24,5,0xe4b65d); r(-8,-49,18,5,0xbd9159) }
        else if style==17 { r(-11,-63,23,4,0x934654) }
        else { r(-10,-64,21,4,edge) }
    }
}
