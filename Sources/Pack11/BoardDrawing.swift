import Foundation
import OldGamesArcadeCore

extension BoardGame {
    func centered(_ c:Canvas,_ str:String,_ x:Double,_ y:Double,_ size:Double,_ col:UInt32) {
        c.text(str,x-size*(str.count==1 ? 0.47:0.53),y-size*0.62,size,col)
    }
    func token(_ c:Canvas,_ x:Double,_ y:Double,_ r:Double,_ col:UInt32) {
        c.circle(x+1.2,y+2.4,r+0.5,0x0A1012,0.58)
        c.circle(x,y,r,col)
        c.circle(x-r*0.26,y-r*0.3,r*0.49,0xFFFFFF,0.13)
    }
    func draw(_ c:Canvas) {
        let t=board,g=BoardLayout(t:t),u=g.unit, k=t.kind
        let pale:UInt32=0xF5E9CE, dark:UInt32=0x172A31
        c.rect(0,0,960,540,0x131E25)
        for j in 0..<10 {c.line(-80,Double(j)*75,420,Double(j)*75-220,1,id.accent,0.05)}
        c.rect(32,35,561,466,0x08151D,0.75)
        c.rect(38,40,549,456,id.ground)
        c.rect(46,48,533,440,0x102228,0.15)
        if k==10 {
            c.rect(56,164,517,208,0x4B3529);c.rect(62,170,505,196,0x9F7046)
        }
        if k==9 {
            for line in Table.mills {
                let a=g.point(line[0]),b=g.point(line[2]);c.line(a.0,a.1,b.0,b.1,3,0xE9C08A)
            }
        }
        if [0,1,3].contains(k) {
            let f=g.point(0),l=g.point(t.cells.count-1)
            for y in 0..<t.h {let p=g.point(y*t.w);c.line(f.0,p.1,l.0,p.1,1.5,0x46382B)}
            for x in 0..<t.w {
                let p=g.point(x)
                if k==3 && x>0 && x<8 {
                    c.line(p.0,f.1,p.0,g.point(t.w*4).1,1.4,0x533A2D)
                    c.line(p.0,g.point(t.w*5).1,p.0,l.1,1.4,0x533A2D)
                } else {c.line(p.0,f.1,p.0,l.1,1.4,0x46382B)}
            }
            if k==3 {
                for a in [3,5,66,68] {
                    let b=a%t.w==3 ? a+20:a+16,p=g.point(a),q=g.point(b);c.line(p.0,p.1,q.0,q.1,1.5,0x583C29)
                }
                c.text("楚 河",194,253,19,0x593C28);c.text("汉 界",385,253,19,0x593C28)
            } else {
                let star=k==1 ? [2,4,6]:[3,7,11]
                for x in star {for y in star {let p=g.point(y*t.w+x);c.circle(p.0,p.1,3.3,0x4F3A2A)}}
            }
        }
        let hints=legalHints
        for i in t.cells.indices {
            let v=t.cells[i],(x,y)=g.point(i),light=(i%t.w+i/t.w)%2==0
            if k==6 && v==99 {continue}
            switch k {
            case 2,4,5,11,12,13,14:
                let pair:(UInt32,UInt32)
                switch k {
                case 2:pair=(0xDBCAA9,0x76695C)
                case 4:pair=(0x306C59,0x296650)
                case 5:pair=(0xBC8D77,0x604347)
                case 11:pair=(0x476848,0x3A5E42)
                case 12:pair=(0x856A81,0x69546D)
                case 13:pair=t.river(i) ? (0x549CA4,0x438793):(0x82905B,0x708051)
                default:pair=(0x316078,0x2F5B73)
                }
                c.rect(x-u*0.49,y-u*0.49,u*0.98,u*0.98,light ? pair.0:pair.1)
                if k==13 {
                    if i==t.ownDen(1) || i==t.ownDen(-1){centered(c,"穴",x,y,u*0.46,pale)}
                    else if t.trapped(i,by:1) || t.trapped(i,by:-1){c.circle(x,y,u*0.26,0xCE975D);centered(c,"陷",x,y,u*0.31,dark)}
                    else if t.river(i){c.line(x-u*0.24,y+1,x+u*0.24,y-1,2,0x8EC6C5)}
                }
            case 6:c.circle(x,y,u*0.36,i/t.w<4 ? 0x80675D:(i/t.w>12 ? 0x55827D:0x405D65));c.circle(x,y,u*0.23,0x213B43)
            case 7:c.circle(x,y,u*0.39,0x143448)
            case 8:
                let vertices=(0..<6).map { n -> (Double,Double) in
                    let a=Double(n)*Double.pi/3-Double.pi/2
                    return (x+cos(a)*u*0.56,y+sin(a)*u*0.56)
                }
                let row=i/t.w,col=i%t.w
                let fill:UInt32 = v>0 ? 0x5AAEBF:v<0 ? 0xE68A62:0x44646C
                c.context.beginPath();c.context.move(to:CGPoint(x:vertices[0].0,y:vertices[0].1))
                for p in vertices.dropFirst(){c.context.addLine(to:CGPoint(x:p.0,y:p.1))}
                c.context.closePath();c.context.setFillColor(c.color(fill));c.context.fillPath()
                if row==0 || row==t.h-1 {c.circle(x,y+(row==0 ? -1:1)*u*0.36,2.1,0x8DE3E7)}
                if col==0 || col==t.w-1 {c.circle(x+(col==0 ? -1:1)*u*0.36,y,2.1,0xFFC494)}
            case 9:c.circle(x,y,6,0x392D28)
            case 10:
                c.circle(x,y,u*0.43,0x513727);c.circle(x,y,u*0.36,0x62452F)
                if v>0 {
                    for n in 0..<min(v,14) {
                        let a=Double(n)*2.40,dist=sqrt(Double(n))*u*0.09
                        c.circle(x+cos(a)*dist,y+sin(a)*dist,4.3,n%2==0 ? 0xDFC7A1:0x91BEC1)
                    }
                }
                c.text(String(v),x-6,y+u*0.42,14,pale)
            default:break
            }
            if ![8,10,14].contains(k) && v != 0 {
                let own=v>0
                let stone:UInt32 = [0,1,4].contains(k) ? (own ? 0x213039:0xF1EAD7):(own ? 0xA7D7CE:0xBD6F5D)
                if k==2 {
                    let labels=["","♟","♞","♝","♜","♛","♚"]
                    centered(c,labels[abs(v)],x+1,y+1,u*0.78,own ? 0x3D352E:0xB6A283)
                    centered(c,labels[abs(v)],x,y,u*0.78,own ? 0xFFF0CC:0x20282C)
                } else if k==3 {
                    token(c,x,y,u*0.41,0xEFCA92);c.circle(x,y,u*0.352,own ? 0xB95947:0x48585A);c.circle(x,y,u*0.31,0xEBC68F)
                    let a=own ? ["","兵","馬","相","俥","仕","帥","炮"]:["","卒","傌","象","車","士","將","砲"]
                    centered(c,a[abs(v)],x,y,u*0.48,own ? 0x9B3A2A:0x263838)
                } else if k==12 && v==99 {
                    c.line(x-u*0.22,y+u*0.33,x+u*0.2,y-u*0.3,4,0xE6BE92);c.circle(x+u*0.2,y-u*0.3,4.2,pale)
                } else {
                    let r=u*(k==9 ? 0.26:(k==6 ? 0.35:0.385))
                    token(c,x,y,r,k==7 ? (own ? 0xF3C66B:0xEC7763):stone)
                    if k==5 {c.circle(x,y,r*0.69,own ? 0x7AAEA8:0x9C564A);if abs(v)==2 {centered(c,"♛",x,y,r*1.35,pale)}}
                    if k==9 || k==7 {c.circle(x,y,r*0.65,dark,0.13)}
                    if k==11 {for j in 0..<3 {let a=Double(j)*2.1;c.circle(x+cos(a)*r*0.44,y+sin(a)*r*0.44,r*0.23,dark,0.55)}}
                    if k==12 {centered(c,"♕",x,y,r*1.55,dark)}
                    if k==13 {centered(c,["","鼠","猫","犬","狼","豹","虎","狮","象"][abs(v)],x,y,r*1.15,dark)}
                }
            }
            if k==14 {let shot=t.hits[0][i];if shot==1 {c.circle(x,y,3.5,0xC4D7C8)};if shot==2 {c.circle(x,y,u*0.29,0xEE865F);centered(c,"×",x,y,u*0.42,dark)}}
            if hints.contains(i) {c.circle(x+u*0.23,y-u*0.24,max(2.5,u*0.08),0xFBDB7F)}
            if i==selected || (i==cursor && t.side==1) {
                let r=min(u*0.46,23)
                for (dx,dy) in [(-1.0,-1.0),(1,-1),(1,1),(-1,1)] {
                    c.line(x+dx*r,y+dy*r,x+dx*r*0.54,y+dy*r,2.4,id.accent)
                    c.line(x+dx*r,y+dy*r,x+dx*r,y+dy*r*0.54,2.4,id.accent)
                }
            } else if i==t.last && ![10,14].contains(k) {c.circle(x,y+u*0.32,2.6,0xF9DA78)}
        }
        if motionTicks>0 {
            let remaining=Double(motionTicks)/18, progress=1-remaining
            let points=Set(changedCells + (motionTo>=0 ? [motionTo]:[]))
            for i in points {
                let p=g.point(i),radius=u*(0.20+progress*0.27)
                c.context.setStrokeColor(c.color(id.accent,remaining*0.85))
                c.context.setLineWidth(1.5+remaining)
                c.context.strokeEllipse(in:CGRect(x:p.0-radius,y:p.1-radius,width:radius*2,height:radius*2))
            }
            if motionFrom>=0 && motionTo>=0 {
                let a=g.point(motionFrom),b=g.point(motionTo)
                let ease=1-remaining*remaining
                let x=a.0+(b.0-a.0)*ease,y=a.1+(b.1-a.1)*ease
                c.line(a.0,a.1,x,y,2.0,id.accent,remaining*0.55)
                c.circle(x,y,2.5+remaining*2,id.accent,remaining)
            }
        }
        c.text(id.english.uppercased(),620,65,14,id.accent)
        c.text(id.name,618,92,43,pale)
        c.text(id.tag,622,155,19,0xAEC0BE)
        c.line(622,206,899,206,1,0x587078)
        let status=t.result==2 ? "和局":t.result==1 ? "你赢得了对局":t.result == -1 ? "对手胜出":t.side == -1 ? "对手思考中":k==12 && t.must>=0 ? "选择射箭位置":k==9 && t.must>=0 ? "选择要提的敌子":selected>=0 ? "选择落点":"轮到你了"
        c.text(status,621,224,25,id.accent)
        c.text("第 \(t.ply+1) 手    ·    挑战 \(t.stage)",623,267,15,pale)
        for (j,s) in id.help.enumerated(){c.text(s,622,315+Double(j)*26,15,0xC7D6D2)}
        if k==14 {
            for n in 0..<100 {
                let x=626+Double(n%10)*9,y=376+Double(n/10)*9
                c.rect(x,y,8,8,t.hits[1][n]==2 ? 0xF0916F:t.hits[1][n]==1 ? 0xA3C3C3:t.fleets[0][n]>0 ? 0x6496A2:0x294654)
            }
            c.text("己方舰队",737,408,15,pale)
        } else if k==1 {
            c.rect(619,397,163,40,0x35464B);c.text("停着  ·  PASS",634,405,17,pale)
        } else if k==2 {
            c.text("副键选择升变  ·  "+(["","","马","象","车","后"][promotion]),622,413,16,id.accent)
        } else {c.text("点选棋位  /  方向键 + 主键",623,416,15,0xA1B8B7)}
    }
}
