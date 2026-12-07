import AppKit

@MainActor
enum Art {
    static var colors=[String:NSColor]()
    static func color(_ hex:String,_ alpha:Double=1)->NSColor {
        if let c=colors[hex] {return alpha==1 ? c:c.withAlphaComponent(alpha)}
        let n=Int(hex,radix:16) ?? 0
        let c=NSColor(srgbRed:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255,alpha:1)
        colors[hex]=c;return alpha==1 ? c:c.withAlphaComponent(alpha)
    }
    static func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:String,_ r:Double=0,_ a:Double=1){
        color(c,a).setFill();NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h),xRadius:r,yRadius:r).fill()
    }
    static func ellipse(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:String,_ a:Double=1){
        color(c,a).setFill();NSBezierPath(ovalIn:NSRect(x:x,y:y,width:w,height:h)).fill()
    }
    static func poly(_ v:[V],_ c:String,_ a:Double=1){
        guard let f=v.first else{return};let p=NSBezierPath();p.move(to:NSPoint(x:f.x,y:f.y))
        for n in v.dropFirst(){p.line(to:NSPoint(x:n.x,y:n.y))};p.close();color(c,a).setFill();p.fill()
    }
    static func line(_ x:Double,_ y:Double,_ xx:Double,_ yy:Double,_ c:String,_ w:Double=1,_ a:Double=1){
        let p=NSBezierPath();p.move(to:NSPoint(x:x,y:y));p.line(to:NSPoint(x:xx,y:yy));p.lineWidth=w;color(c,a).setStroke();p.stroke()
    }
    static func gradient(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ top:String,_ bottom:String){
        NSGradient(starting:color(top),ending:color(bottom))?.draw(in:NSRect(x:x,y:y,width:w,height:h),angle:90)
    }
    static func text(_ s:String,_ x:Double,_ y:Double,_ size:Double,_ c:String="EDF2E9",_ weight:NSFont.Weight = .regular,mono:Bool=false) {
        let font=mono ? NSFont.monospacedSystemFont(ofSize:size,weight:weight):NSFont.systemFont(ofSize:size,weight:weight)
        (s as NSString).draw(at:NSPoint(x:x,y:y),withAttributes:[.font:font,.foregroundColor:color(c)])
    }
    static func scoped(_ x:Double=0,_ y:Double=0,_ sx:Double=1,_ sy:Double=1,_ f:()->Void){
        NSGraphicsContext.saveGraphicsState();let t=NSAffineTransform();t.translateX(by:x,yBy:y);t.scaleX(by:sx,yBy:sy);t.concat();f();NSGraphicsContext.restoreGraphicsState()
    }
    static let ink="132129", cream="F2E6C8", ember="FF9B58", mint="8AE0C7"
    static func scene(_ stage:Int){
        let s=Stage.all[stage], shift=Double(stage*39)
        gradient(0,0,1120,248,"192D42",s.horizon)
        let moon=Double(792-stage*43)
        for i in (1...4).reversed(){let d=Double(i)*17;ellipse(moon-d/2,60-d/2,77+d,77+d,s.light,0.032)}
        ellipse(moon,60,77,77,s.light)
        for i in 0..<11{let y=Double(64+i*6);box(moon-8,y,95,Double(i%3+1),s.horizon,0,0.2)}
        for i in 0..<76 {
            let x=Double((i*139+stage*27)%1120),y=Double((i*97+11)%150)
            box(x,y,Double(i%3+1),1,"D5DDC9",0,0.42)
        }
        for layer in 0..<2 {
            for i in 0..<35 {
                let x=Double(i*41-50+layer*23)-shift.truncatingRemainder(dividingBy:39)
                let h=Double((i*47+layer*57+stage*25)%82+18)
                let y=205-h+Double(layer*18)
                let tone=layer==0 ? "415563":"2D444F"
                box(x,y,Double(20+(i*19)%29),225-y,tone)
                box(x+4,y-5,12,5,tone)
                if i%5==1{line(x+10,y-16,x+10,y,tone,2)}
                for j in 0..<6 where (i+j*13)%3 != 1{box(x+3+Double(j%3)*6,y+9+Double(j/3)*8,3,2,s.light,0,0.35)}
            }
        }
        // Port cranes, suspended cables and the distant ferry.
        for i in 0..<2 {
            let x=Double(i*419+115)+shift.truncatingRemainder(dividingBy:87),y=Double(76+i*19)
            line(x,y,x-16,221,"263D47",5);line(x,y,x+22,221,"263D47",4)
            line(x-33,y+15,x+122,y-25,"283A44",6);line(x-32,y+12,x+5,y-10,"283A44",3)
            line(x+5,y-10,x+116,y-27,"283A44",2);line(x+90,y-18,x+90,y+31,"34454C");line(x+93,y-18,x+93,y+31,"34454C")
            box(x+86,y+30,11,4,"273B42");box(x-20,y+5,30,14,"263D47")
        }
        switch stage {
        case 1:
            for i in 0..<3 {let x=Double(206+i*132);box(x,129,126,86,"324653");poly([V(x-4,129),V(x+61,94),V(x+130,129)],"253944")
                box(x+17,153,89,60,"263943");for k in 0..<9{box(x+18,155+Double(k*6),87,2,"586369")};box(x+15,146,90,3,"99BBC6")}
        case 2:
            for i in 0..<6{let x=Double(i*201);poly([V(x,141),V(x+34,142),V(x+20,216),V(x+10,216)],"34434C")}
            poly([V(0,101),V(1120,145),V(1120,163),V(0,119)],"263945");line(0,99,1120,143,"B29C93",3)
            for i in 0..<22{let x=Double(i*56);line(x,101+x*0.04,x,93+x*0.04,"334552",2)}
        case 3:
            for i in 0..<4{let x=Double(250+i*131);ellipse(x,122,94,36,"496261");box(x,139,94,73,"40595B");ellipse(x,197,94,22,"334B50");line(x+13,144,x+13,204,"778880",3)}
            box(199,169,644,8,"314850");box(199,169,644,2,"879189")
        case 4:
            poly([V(166,155),V(642,155),V(594,216),V(233,216)],"2C3D4A")
            for i in 0..<8{let x=Double(247+i*42);box(x,132,40,23,i%2==0 ? "805D58":"557071");box(x+5,135,2,16,"34474D")}
            box(507,107,57,26,"C0AE9F");box(515,94,41,15,"455962")
        case 5:
            let x=625.0;poly([V(x,216),V(x+16,82),V(x+45,82),V(x+61,216)],"D2BAA4")
            poly([V(x+8,157),V(x+53,145),V(x+55,167),V(x+5,180)],"995D56");box(x+13,68,35,16,"4A5559")
            box(x+18,69,25,12,"FFE9A8");poly([V(x+7,68),V(x+30,51),V(x+54,68)],"354752")
            poly([V(x+32,70),V(1080,35),V(1080,105),V(x+32,80)],"FFDC9E",0.10)
        default:break
        }
        box(0,215,1120,34,"344C56")
        for i in 0..<84{let x=Double((i*113+stage*19)%1120),y=216+Double((i*17)%28);box(x,y,Double(3+(i*7)%38),1,i%3==0 ? s.light:"87A6AA",0,0.3)}
        let ship=Double(520+stage*13)
        poly([V(ship,207),V(ship+134,207),V(ship+119,219),V(ship+18,219)],"203741")
        box(ship+27,196,67,12,"2E414A");box(ship+40,188,30,9,"2E414A")
        for j in 0..<8{box(ship+31+Double(j*7),199,4,3,s.light,0,0.72)}
        gradient(0,248,1120,306,"50606A","26353F")
        for i in 0..<16{let x=Double(i*88-110);line(557+(x-557)*0.4,249,x,554,"1D303B",1,0.6)}
        for y in [262,286,321,375,449,543]{line(0,Double(y),1120,Double(y),"203540",1.4,0.8);line(0,Double(y+1),1120,Double(y+1),"A1AFAC",0.8,0.25)}
        for i in 0..<84 {
            let x=Double((i*97+stage*143)%1110),y=Double(255+(i*57)%290)
            line(x,y,x+Double(3+i%28),y-Double(i%3),"A1B2B4",Double(i%2+1),0.19)
        }
        box(0,242,1120,7,"152B32");line(0,222,1120,222,"192E36",3);line(0,235,1120,235,"223941",2)
        for i in 0...24 {box(Double(i*49),216,4,29,"192E36");box(Double(i*49),216,4,2,"AABABD")}
        for x in [65.0,709.0,1063.0] {
            line(x,245,x,133,"1B2D36",4);line(x,134,x+14,122,"1B2D36",4);box(x+10,120,21,5,"172B35")
            box(x+12,125,17,3,s.light)
            poly([V(x+13,128),V(x+27,128),V(x+99,284),V(x-50,284)],s.light,0.055)
        }
        for i in 0..<3 {
            let x=Double([8,850,940][i]),y=Double([209,212,205][i])
            box(x,y,Double(i==0 ? 83:90),32,i%2==0 ? "384F51":"805A4C",2)
            for j in 0..<11 {line(x+5+Double(j*7),y+4,x+5+Double(j*7),y+26,"172E38",2,0.7)}
            line(x+1,y,x+82,y,"A6A591",2,0.6)
        }
        for side in [0.0,1030.0]{for i in 0..<5{poly([V(side+Double(i*20),548),V(side+Double(i*20+10),548),V(side+Double(i*20+16),543),V(side+Double(i*20+6),543)],"C19764",0.75)}}
    }
    static func figure(_ pos:V,_ team:Int,_ facing:Double,_ size:Double,_ stride:Double=0,_ armed:Int=0,_ flash:Bool=false,_ hurt:Bool=false){
        let z=team>=2,heavy=team==4,accent=z ? (heavy ? "CA826D":(team==3 ? "BAABA0":"9EBA94")):(team==0 ? ember:mint)
        let jacket=z ? (heavy ? "794D48":(team==3 ? "6F5B67":"536760")):(team==0 ? "B46843":"458E88")
        let skin=z ? "ADBC92":"D8AE88", bob=sin(stride)*1.3
        ellipse(pos.x-17*size,pos.y-3*size,34*size,7*size,"0E1C25",0.48)
        scoped(pos.x,pos.y+bob*size,facing*size*(heavy ? 1.2:1),size*(heavy ? 1.17:1)){
            let leg=sin(stride)*3.7
            poly([V(-9,-15),V(0,-15),V(-3+leg,-2),V(-12+leg,-2)],"202F38");box(-13+leg,-4,12,5,ink,1)
            poly([V(1,-15),V(10,-15),V(9-leg,-3),V(0-leg,-2)],"35434B");box(-leg,-4,13,5,ink,1)
            poly([V(-9,-37),V(6,-40),V(12,-33),V(10,-12),V(-11,-13),V(-14,-27)],ink)
            poly([V(-8,-35),V(4,-37),V(9,-32),V(8,-16),V(-9,-17),V(-11,-27)],hurt ? "F6C7A5":jacket)
            box(-9,-17,18,3,"28363B");box(-2,-18,5,3,"BBAE85")
            if !z {box(-9,-31,14,9,"35484B",1);for j in 0..<3{box(-8+Double(j*4),-29,3,7,"69746A",1)}}
            poly([V(-7,-52),V(4,-54),V(10,-49),V(10,-41),V(5,-36),V(-3,-36),V(-8,-42)],ink)
            poly([V(-6,-50),V(4,-52),V(9,-47),V(10,-42),V(6,-38),V(-2,-38),V(-6,-44)],skin)
            if z {
                poly([V(-8,-48),V(-6,-55),V(0,-53),V(4,-55),V(9,-50),V(5,-48)],"4A5550")
                box(3,-46,6,2,"DB765D");box(5,-41,5,2,ink)
                line(1,-29,12,-24,jacket,6);line(12,-24,22,-29,skin,5);line(21,-28,25,-28,skin,2)
                line(-8,-27,2,-22,jacket,5)
            } else {
                poly([V(-10,-48),V(-6,-55),V(3,-56),V(9,-52),V(11,-48),V(2,-48),V(-5,-44)],ink)
                poly([V(-8,-49),V(-5,-54),V(3,-54),V(8,-51),V(8,-49)],accent)
                box(-3,-47,12,4,"26383F",1);box(3,-46,5,2,team==0 ? "FCCA80":"A7F3E2")
                poly([V(-7,-38),V(4,-38),V(7,-34),V(-2,-33),V(-9,-28)],accent)
                let len=Double([12,20,15,23][armed])
                box(10,-28,len,5,ink,1);box(12,-28,len-2,2,"B7C0B1");box(11,-25,4,7,ink,1)
                line(-4,-29,3,-22,jacket,7);line(3,-22,13,-25,skin,5)
                if flash{poly([V(10+len,-28),V(18+len,-32),V(17+len,-28),V(27+len,-26),V(17+len,-24),V(19+len,-21),V(10+len,-24)],"FFE6A2")}
            }
        }
    }
}
