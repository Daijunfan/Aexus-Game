import Foundation
import CoreGraphics
import OldGamesArcadeCore

// Local coordinates are measured from the fighter's feet, facing right.
private struct InkFigure {
    let c:Canvas
    let x,y,side,size,lean:Double
    func px(_ u:Double,_ v:Double)->Double { x + (u-v*lean)*side*size }
    func py(_ v:Double)->Double { y+v*size }
    func shape(_ points:[(Double,Double)],_ color:UInt32) {
        guard let first=points.first else { return }
        let g=c.context
        g.setFillColor(c.color(color)); g.beginPath()
        g.move(to:CGPoint(x:px(first.0,first.1),y:py(first.1)))
        for (a,b) in points.dropFirst() { g.addLine(to:CGPoint(x:px(a,b),y:py(b))) }
        g.closePath(); g.fillPath()
    }
    func stroke(_ a:Double,_ b:Double,_ d:Double,_ e:Double,_ w:Double,_ color:UInt32) {
        c.line(px(a,b),py(b),px(d,e),py(e),w*size,color)
    }
    func dot(_ a:Double,_ b:Double,_ radius:Double,_ color:UInt32) {
        c.circle(px(a,b),py(b),radius*size,color)
    }
    func limb(_ a:Double,_ b:Double,_ d:Double,_ e:Double,_ f:Double,_ h:Double,_ width:Double,_ color:UInt32) {
        stroke(a,b,d,e,width+3,0x242636); stroke(d,e,f,h,width+2,0x242636)
        stroke(a,b,d,e,width,color); stroke(d,e,f,h,width-1,color)
    }
}

func streetOpponent(_ c:Canvas,_ foe:StreetFoe,_ style:Int,_ direction:Double,_ tick:Int) {
    let edge:UInt32=0x282535
    let gear:UInt32=0xe8be86
    let role=foe.role, heavy=foe.boss
    let stunned=foe.stun>0 || foe.altitude>0
    let attack=foe.windup>0 && foe.windup<9, load=foe.windup>=9
    let stride=stunned || load ? 0.0 : sin(Double((tick+foe.number*13)%96)*0.115)*5
    let school=style==1, medieval=[4,7,12,15].contains(style)
    let size:Double=heavy ? 1.20 : (school ? 0.86 : (role==1 ? 1.03 : 0.94))
    let lean:Double=stunned ? -0.26 : (attack ? 0.32 : (load ? -0.18 : 0.035))
    let f=InkFigure(c:c,x:foe.x,y:foe.y-foe.altitude,side:direction,size:size,lean:lean)
    let fx=foe.x, fy=foe.y
    c.line(fx-20*size,fy+2,fx+17*size,fy+2,8,edge,0.26)
    if style==14 {
        let shell:UInt32=heavy ? 0x4f4d5d : 0x274347
        let rib:UInt32=0x8ca798
        f.limb(-13,-32,-28,-20,-23-stride,-3,7,shell)
        f.limb(1,-28,18,-15,11+stride,-2,8,shell)
        f.shape([(-19,-51),(-3,-56),(12,-46),(10,-32),(-8,-23),(-18,-29)],shell)
        f.stroke(-10,-59,17,-60,15,shell); f.stroke(1,-55,24,-54,5,rib)
        f.stroke(-21,-64,9,-64,4,rib)
        for k in 0..<4 { let d=Double(k)*4; f.stroke(-15,-47+d,2,-42+d,2,rib) }
        f.limb(-12,-31,-35,-20,-49,-25,5,shell); f.stroke(-49,-25,-61,-45,3,rib)
        f.limb(8,-44,attack ? 36 : 24,-41,attack ? 63 : 26,-51,5,shell)
        for k in 0..<3 {
            let dx=attack ? 63.0 : 26.0
            f.stroke(dx,-51,dx+8+Double(k)*2,-57+Double(k)*3,2,rib)
        }
        return
    }
    let skin:UInt32 = heavy ? 0xbb7755 : (role==2 ? 0xaf7053 : 0xdfa37c)
    let coat:UInt32 = heavy ? 0x893c46 : (school ? [UInt32(0xd36d41),0x428e86,0xbd9149][role] : [UInt32(0x9d4755),0x544568,0xad744b][role])
    let leg:UInt32 = role==1 ? 0x454959 : 0x364253
    let foot1 = -13-stride, foot2 = 15+stride+(attack ? 7 : 0)
    f.limb(-7,-31,-13,-17,foot1,-4,heavy ? 13 : 8,leg)
    f.limb(5,-31,11,-17,foot2,-4,heavy ? 14 : 9,leg)
    f.stroke(foot1-2,-3,foot1+8,-3,6,edge); f.stroke(foot2-1,-3,foot2+11,-3,7,edge)
    let shoulder=heavy ? 25.0 : (role==1 ? 18.0 : 14.0)
    if school { f.shape([(-21,-53),(-13,-55),(-10,-28),(-22,-29),(-24,-44)],0x6b5549) }
    f.shape([(-shoulder,-51),(-7,-59),(6,-57),(shoulder,-50),(12,-28),(1,-23),(-13,-28)],edge)
    f.shape([(-shoulder+3,-49),(-6,-56),(5,-54),(shoulder-2,-48),(9,-31),(0,-28),(-11,-30)],coat)
    if heavy { f.shape([(-11,-53),(11,-53),(14,-37),(-1,-40),(-12,-36)],skin) }
    else if medieval { f.shape([(-shoulder,-51),(-7,-57),(0,-51),(-4,-44),(-shoulder-2,-45)],gear) }
    else { f.stroke(-7,-51,-1,-35,3,school ? 0xe6b473 : 0xcebd9f) }
    let headY = heavy ? -67.0 : -64.0
    f.shape([(-10,headY-8),(5,headY-9),(11,headY-4),(14,headY+4),(10,headY+6),(5,headY+13),(-4,headY+11),(-10,headY+4)],skin)
    if medieval {
        f.shape([(-14,headY+2),(-12,headY-10),(-2,headY-16),(9,headY-10),(15,headY-1),(3,headY-2),(-5,headY+6)],0x77848c)
        f.stroke(-4,headY-12,-10,headY-25,5,coat)
    } else if school {
        f.shape([(-14,headY-3),(-11,headY-13),(1,headY-15),(11,headY-10),(12,headY-5),(21,headY-3)],role==0 ? 0x54809f : edge)
    } else if heavy {
        f.stroke(-7,headY+7,6,headY+8,4,edge)
        f.stroke(7,headY-5,12,headY+1,2,0xfad3a9)
    } else if role==0 {
        f.shape([(-11,headY-3),(-10,headY-15),(-5,headY-11),(-4,headY-23),(1,headY-15),(7,headY-18),(8,headY-7)],0xc55259)
    } else if role==1 {
        f.shape([(-13,headY+7),(-12,headY-11),(-2,headY-16),(10,headY-8),(8,headY-3),(-7,headY-1),(-9,headY+9)],edge)
    } else { f.stroke(-9,headY-7,8,headY-7,7,0x795143) }
    f.stroke(4,headY-1,10,headY,3,edge)
    let lead:Double=attack ? (heavy ? 47 : 39) : (stunned ? 3 : 19)
    let height:Double=attack ? -52 : (stunned ? -66 : (load ? -60 : -47))
    f.limb(-shoulder+3,-47,-shoulder-7,-34,stunned ? -32 : -11,stunned ? -49 : -31,heavy ? 11 : 7,coat)
    f.limb(shoulder-2,-47,attack ? 31 : 20,attack ? -51 : -36,lead,height,heavy ? 12 : 8,skin)
    f.dot(lead,height,heavy ? 8 : 6,role==1 && !school ? 0x392e3b : skin)
    if medieval {
        f.stroke(lead-3,height+4,lead+7,height-9,4,0xa68c5f)
        f.stroke(lead+6,height-8,attack ? lead+30 : lead+12,attack ? height-15 : height-32,4,0xb4c2bc)
    }
}

func streetLead(_ c:Canvas,_ style:Int,_ x:Double,_ y:Double,_ side:Double,_ feet:Double,_ gait:Int,_ hitting:Bool,_ hurt:Bool) {
    let f=InkFigure(c:c,x:x,y:feet,side:side,size:1.07,lean:hurt ? -0.18 : (hitting ? 0.19 : 0.05))
    let edge:UInt32=0x252737
    let cloth:UInt32=hurt ? 0xffe3b5 : streetLook(style).ink
    let swing=sin(Double(gait)*0.115)*6
    if y==feet { c.line(x-21,y+2,x+19,y+2,8,edge,0.3) }
    let legColor:UInt32=style==13 ? 0x384459 : (style==14 ? 0x68746a : 0x634c4a)
    f.limb(-8,-35,-13,-18,-14-swing,-4,9,legColor)
    f.limb(7,-34,11,-18,13+swing,-4,10,legColor)
    f.stroke(-15-swing,-4,-7-swing,-4,7,edge); f.stroke(11+swing,-3,23+swing,-3,7,edge)
    if style==15 {
        f.shape([(-14,-56),(-22,-49),(-27,-26),(-36,-18),(-10,-22),(2,-32)],0xb3583f)
    }
    f.shape([(-19,-54),(-9,-62),(5,-61),(20,-52),(13,-31),(0,-26),(-12,-32)],edge)
    f.shape([(-16,-52),(-8,-58),(5,-57),(16,-51),(10,-34),(0,-30),(-10,-33)],cloth)
    switch style {
    case 13:
        f.stroke(-9,-54,0,-44,4,0xb16054); f.stroke(1,-45,8,-56,4,0xb16054)
        f.shape([(-10,-72),(7,-73),(14,-66),(12,-56),(4,-52),(-8,-56)],0xf2bc8c)
        f.shape([(-15,-65),(-15,-75),(-20,-80),(-3,-79),(10,-84),(17,-79),(22,-81),(18,-71),(3,-67),(-6,-61)],0x3d303b)
        f.stroke(5,-66,11,-65,2,edge)
    case 14:
        for k in 0..<4 {
            let u=Double(k)*4
            f.stroke(-11-u,-68,-14-u,-45+u,4,edge)
            f.dot(-14-u,-45+u,2,0xb6a77c)
        }
        f.shape([(-16,-71),(-8,-80),(4,-79),(15,-72),(17,-62),(8,-55),(-1,-54),(-12,-64)],0xabb4a6)
        f.stroke(2,-66,14,-68,3,0x363b3f); f.dot(12,-68,2,0xff7758)
        f.stroke(-17,-60,-22,-68,9,0x526461); f.stroke(-22,-68,-4,-72,6,0xa5b2a2)
        for k in 0..<3 { let h=Double(k)*6; f.stroke(-11,-51+h,5,-46+h,2,0x455352) }
    default:
        f.shape([(-16,-77),(-10,-83),(9,-83),(17,-75),(16,-59),(4,-53),(-13,-58)],edge)
        f.shape([(-13,-75),(-8,-80),(8,-80),(13,-74),(12,-61),(4,-57),(-10,-60)],cloth)
        f.stroke(-9,-70,12,-70,5,0xf7e3b8); f.stroke(3,-78,3,-59,5,0xf7e3b8)
        f.stroke(0,-69,11,-69,3,edge)
    }
    let reach=hitting ? 40.0 : 20.0
    f.limb(-12,-50,-22,-39,-15,-32,9,cloth)
    f.limb(11,-49,hitting ? 27 : 23,hitting ? -49 : -41,reach,hitting ? -51 : -48,9,cloth)
    f.dot(reach,hitting ? -51 : -48,6,style==13 ? 0xecaf7d : 0xa8aba0)
    if style==15 {
        f.stroke(reach,-47,reach+4,-55,5,0xc28d57)
        f.stroke(reach+3,-53,reach+(hitting ? 39 : 12),hitting ? -63 : -83,5,0xe6e1c8)
    } else if style==14 {
        f.stroke(reach,-51,reach+23,-62,3,0xcad4bd); f.stroke(reach,-47,reach+21,-55,3,0xcad4bd)
    }
}
