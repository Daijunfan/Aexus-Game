import Foundation
import OldGamesArcadeCore

final class MoleGarden: Session20 {
    override func drawFooter(_ c:Canvas,_ accent:UInt32) {
        counters(c,[("本轮出洞","\(wave) / \(spawns)",ivory),("击中地鼠","\(hits)",mint),("洞口选择","\(cursor/3+1) 行  \(cursor%3+1) 列",gold),("失误","\(misses)",red)])
    }
    var wall=[Int](repeating:0,count:9), expiry=[Int](repeating:0,count:9), cursor=4, wave=0
    var spawns:Int { 22+level*5 }
    override var stateKey:String { super.stateKey+"|\(cursor)|\(wall)|\(wave)" }
    override func step(_ i:InputFrame) {
        guard outcome == .playing else { return }; tick+=1
        accentTrack([0,7,12,7,5,9,4,7],31,130.81,1)
        let gap=44-level*5
        if tick%gap==1 && wave<spawns {
            var pos=(wave*7+wave/4+4)%9
            for _ in 0..<9 where wall[pos] != 0 { pos=(pos+1)%9 }
            wall[pos] = wave%6==4 ? 2 : (wave%8==7 ? 3 : 1); expiry[pos]=tick+115-level*13; wave+=1
        }
        if i.pressed.contains(.left) { cursor=max(cursor/3*3,cursor-1) }
        if i.pressed.contains(.right) { cursor=min(cursor/3*3+2,cursor+1) }
        if i.pressed.contains(.up) { cursor=max(0,cursor-3) }; if i.pressed.contains(.down) { cursor=min(8,cursor+3) }
        if i.pressed.contains(.click) {
            if let n=(0..<9).first(where:{ let p=center($0); return hypot(i.x-p.x,i.y-(p.y-20))<55 }) { cursor=n; strike() }
        } else if i.pressed.contains(.action) { strike() }
        for j in wall.indices where wall[j] != 0 && tick>expiry[j] { if wall[j] != 2 { miss() }; wall[j]=0 }
        if wave==spawns && wall.allSatisfy({$0==0}) { finish(0.5) }
    }
    func strike() {
        let v=wall[cursor]
        if v==1 || v==3 { point(v==3 ? "GOLD MOLE" : "WHACK",v==3 ? 220 : 90); tone(v==3 ? 783 : 196,0.12,2); progress+=1 }
        else { miss(v==2 ? "BUNNY!" : "EMPTY"); tone(82,0.08,1) }
        wall[cursor]=0
    }
    func center(_ n:Int)->CGPoint { CGPoint(x:294+(n%3)*185,y:191+(n/3)*101) }
    override func draw(_ c:Canvas) {
        backdrop(c,mint,"春日菜圃  ·  打地鼠","点击地鼠，或方向选洞加动作键挥锤。请保护长耳兔。")
        c.panel(110,110,740,329,27,0x4B8066)
        for k in 0..<42 { let x=129.0+Double(k*91%699), y=126.0+Double(k*77%285); c.line(x,y,x+4,y-8,2,mint,0.46) }
        for n in 0..<9 {
            let p=center(n),x=p.x,y=p.y
            c.panel(x-55,y-12,110,31,15,0x2E4D46); c.panel(x-46,y-8,92,17,8,0x192F31)
            let v=wall[n]
            if v != 0 {
                let scale=min(1.0,Double(expiry[n]-tick)/14), h=33.0+max(0,scale)*17, ink=v==1 ? 0xBA875D as UInt32 : v==2 ? ivory : gold
                c.panel(x-27,y-h,54,h+4,22,ink)
                if v==2 { c.panel(x-20,y-h-21,13,28,7,ivory); c.panel(x+5,y-h-25,13,30,7,ivory) }
                c.circle(x-9,y-h+17,3,night); c.circle(x+9,y-h+17,3,night); c.circle(x,y-h+26,5,v==2 ? red : night)
            }
            if cursor==n { c.line(x-41,y+23,x+41,y+23,3,gold) }
        }
    }
}

final class BeatPaddle: Session20 {
    override func drawFooter(_ c:Canvas,_ accent:UInt32) {
        counters(c,[("音符发射","\(wave) / \(18+level*6)",blue),("成功反弹","\(hits)",mint),("当前连击","× \(combo)",ivory),("漏接","\(misses)",red)])
    }
    struct Dot { var x:Double,y:Double,dy:Double,pattern:Int,returning=false,phase:Double }
    var dots=[Dot](), paddle=265.0, wave=0
    override var stateKey:String { super.stateKey+"|\(Int(paddle))|\(dots.filter{$0.returning}.count)" }
    override func step(_ i:InputFrame) {
        guard outcome == .playing else { return }; tick+=1
        accentTrack([0,0,3,7,0,10,5,3],period/2,98.0,2)
        if i.held.contains(.up) { paddle-=3.4 }; if i.held.contains(.down) { paddle+=3.4 }
        if i.held.contains(.click) || i.pressed.contains(.click) { paddle=i.y }
        paddle=max(140,min(394,paddle))
        if tick%period==1 && wave<18+level*6 {
            let pattern=(wave/3+level-1)%3, y=Double(185+(wave*71)%140)
            dots.append(Dot(x:860,y:y,dy:wave.isMultiple(of:2) ? 0.62 : -0.59,pattern:pattern,phase:Double(wave))); wave+=1
        }
        for n in dots.indices {
            var d=dots[n]
            if d.returning { d.x+=4.4; d.y+=d.dy }
            else {
                d.x-=2.9+Double(level)*0.37
                if d.pattern==1 { d.y+=d.dy } else if d.pattern==2 { d.y+=sin(d.phase)*1.18; d.phase+=0.045 }
                if d.y<130 || d.y>400 { d.dy *= -1; d.y=max(130,min(400,d.y)) }
                if d.x<=126 && d.x>=115 && abs(d.y-paddle)<=35 { d.returning=true; d.dy=(d.y-paddle)/44; point("RETURN"); tone(261.63+Double(hits%7)*62,0.13,1) }
                else if d.x<92 { miss(); d.x = -50 }
            }
            dots[n]=d
        }
        dots.removeAll{$0.x < 0 || $0.x>900}
        progress=hits
        if wave==18+level*6 && dots.isEmpty { finish(0.62) }
    }
    override func draw(_ c:Canvas) {
        backdrop(c,blue,"脉冲反射  ·  节拍方块","上下移动或按住鼠标定位挡板，反弹直线、折线和波浪音符")
        c.panel(45,106,870,330,18,0x142642)
        for j in 0..<20 { let x=76+Double(j)*43; c.line(x,119,x,424,1,blue,0.16) }
        for j in 0..<8 { let y=127+Double(j)*41; c.line(59,y,902,y,1,blue,0.14) }
        c.line(101,123,101,419,2,red,0.55); c.panel(108,paddle-33,15,66,7,ivory)
        for d in dots {
            let ink=d.returning ? mint : inks[d.pattern]; c.line(d.x,d.y,d.x+(d.returning ? -20 : 20),d.y,5,ink,0.24)
            c.rect(d.x-5,d.y-5,10,10,ink)
        }
        if dots.isEmpty { c.text("♪",821,231,55,blue) }
    }
}

final class Difference: Session20 {
    override func drawFooter(_ c:Canvas,_ accent:UInt32) {
        counters(c,[("邮票组","0\(level)",gold),("找到差异","\(found.count) / \(changed.count)",mint),("误点","\(misses)",red),("剩余时间","\(max(0,remaining/120)) 秒",ivory)])
    }
    var found=Set<Int>(),cursor=CGPoint(x:267,y:252),remaining=0
    let locations=[CGPoint(x:85,y:59),CGPoint(x:196,y:129),CGPoint(x:302,y:85),CGPoint(x:73,y:207),CGPoint(x:262,y:204),CGPoint(x:176,y:224),CGPoint(x:287,y:43)]
    var changed:[Int] { [[0,2,3],[1,3,4,6],[0,1,2,4,5]][level-1] }
    override init(_ level:Int) { super.init(level); remaining=(75-self.level*8)*120 }
    override var stateKey:String { super.stateKey+"|\(found.sorted())|\(Int(cursor.x))|\(Int(cursor.y))" }
    override func step(_ i:InputFrame) {
        guard outcome == .playing else { return }; tick+=1; remaining-=1
        accentTrack([0,7,11,14,5,9,12,16],61,130.81,0,0.032)
        if i.held.contains(.left) { cursor.x-=2.6 };if i.held.contains(.right) {cursor.x+=2.6}
        if i.held.contains(.up) {cursor.y-=2.6};if i.held.contains(.down) {cursor.y+=2.6}
        cursor.x=min(909,max(50,cursor.x));cursor.y=min(407,max(121,cursor.y))
        if i.pressed.contains(.click) {cursor=CGPoint(x:i.x,y:i.y)}
        if ready(i) {
            let x=cursor.x-(cursor.x>480 ? 505 : 49), y=cursor.y-128
            if let id=changed.first(where:{ !found.contains($0) && hypot(locations[$0].x-x,locations[$0].y-y)<27 }) {
                found.insert(id);point("FOUND");tone(580+Double(found.count)*52,0.14);progress=found.count
                if found.count==changed.count {outcome = .won}
            } else {miss("−3 SEC");remaining-=360}
        }
        if remaining<=0 && outcome == .playing {outcome = .lost}
    }
    func scene(_ c:Canvas,_ ox:Double,_ mirror:Bool) {
        func variant(_ n:Int)->Bool {mirror && changed.contains(n)}
        let oy=128.0
        c.panel(ox,oy,404,273,15,0x9ACCD3);c.rect(ox,oy+171,404,102,0x6DAD86)
        c.circle(ox+85,oy+59,variant(0) ? 13 : 24,gold)
        for k in 0..<3 {let x=ox+80+Double(k)*112;c.poly([CGPoint(x:x-104,y:oy+169),CGPoint(x:x-20,y:oy+83-Double(k%2)*25),CGPoint(x:x+117,y:oy+169)],k==1 ? 0x679390 : 0x74A5A0)}
        c.rect(ox+153,oy+129,95,63,0xFFF1CC);c.poly([CGPoint(x:ox+143,y:oy+132),CGPoint(x:ox+198,y:oy+94),CGPoint(x:ox+257,y:oy+132)],0x9C5349)
        c.panel(ox+185,oy+119,24,22,4,variant(1) ? red : 0x325666);c.rect(ox+165,oy+149,16,16,0x477178);c.rect(ox+206,oy+153,20,39,0x805B4F)
        c.rect(ox+298,oy+102,9,74,0x755C4B);c.circle(ox+301,oy+101,36,0x4D8770);c.circle(ox+300,oy+81,variant(2) ? 10 : 25,0x659B71)
        for k in 0..<5 {let x=ox+53+Double(k)*43;c.rect(x,oy+202,6,30,ivory);c.rect(x,oy+211,45,4,ivory)}
        if !variant(3) {c.circle(ox+73,oy+203,8,red);c.circle(ox+73,oy+203,3,gold)}
        c.panel(ox+230,oy+215,80,24,12,0x689CA4);c.circle(ox+262,oy+204,8,variant(4) ? ivory : gold);c.panel(ox+246,oy+209,25,9,4,variant(4) ? ivory : gold)
        if !variant(5) {c.circle(ox+176,oy+224,8,0xAC8170)}
        c.line(ox+276,oy+43,ox+287,oy+49,3,night);if !variant(6) {c.line(ox+287,oy+49,ox+298,oy+40,3,night)}
        for id in found {c.ring(ox+locations[id].x,oy+locations[id].y,24,3,gold)}
    }
    override func draw(_ c:Canvas) {
        backdrop(c,gold,"午后邮票  ·  寻找不同","比较两幅乡间景象，点击任意一幅的差异")
        scene(c,49,false);scene(c,505,true)
        c.ring(cursor.x,cursor.y,14,2,night,0.7);c.ring(cursor.x,cursor.y,12,1,ivory)
        c.text("左幅  ·  原景",53,419,16,ivory); c.text("右幅  ·  对照",510,419,16,ivory)
    }
}

final class Simon20: Session20 {
    override func drawFooter(_ c:Canvas,_ accent:UInt32) {
        let phrase = showing ? "仔细观察" : "轮到你"
        counters(c,[("记忆回合","\(min(3+level,progress+1)) / \(3+level)",lilac),("当前状态",phrase,ivory),("输入进度","\(index) / \(sequence.count)",mint),("完成序列","\(progress)",gold)])
    }
    var sequence=[Int](),index=0,patternStart=0,showing=true,highlight = -1,lightEnd=0
    let pitch=[329.63,261.63,392.0,523.25]
    override var stateKey:String {super.stateKey+"|\(index)|\(sequence.count)|\(showing)"}
    override init(_ level:Int){super.init(level);for n in 0..<self.level {sequence.append((n*7+self.level-1)%4)}}
    func center(_ n:Int)->CGPoint {CGPoint(x:389+(n%2)*183,y:194+(n/2)*134)}
    override func step(_ i:InputFrame) {
        guard outcome == .playing else{return};tick+=1
        if showing {
            let t=tick-patternStart-18
            if t>=0 && t%period==0 && t/period<sequence.count {highlight=sequence[t/period];lightEnd=tick+period/2;tone(pitch[highlight],0.19)}
            if t>=period*sequence.count {showing=false;flash("YOUR TURN");patternStart=tick}
        } else {
            var k=lanes.firstIndex(where:{i.pressed.contains($0)})
            if i.pressed.contains(.click) {k=(0..<4).first(where:{ abs(i.x-center($0).x)<77 && abs(i.y-center($0).y)<57 })}
            if let n=k {
                highlight=n;lightEnd=tick+18;tone(pitch[n],0.17)
                if n != sequence[index] {miss();outcome = .lost;return}
                index+=1;point("MATCH",55)
                if index==sequence.count {
                    progress+=1
                    if progress>=3+level {outcome = .won}
                    else {sequence.append((progress*5+n+level)%4);index=0;showing=true;patternStart=tick+26}
                }
            }
            if tick-patternStart>period*(sequence.count+5) {miss();outcome = .lost}
        }
    }
    override func draw(_ c:Canvas) {
        backdrop(c,lilac,"四色记忆  ·  Simon","观察灯光的先后次序，再点击灯或按对应方向键")
        c.panel(263,105,434,326,43,0x252940)
        for k in 0..<4 {let p=center(k);let lit=highlight==k && lightEnd>tick;c.panel(p.x-81,p.y-57,162,114,29,inks[k],lit ? 1 : 0.47);c.arrow(p.x,p.y,k,19,lit ? ivory : night)}
        c.text(showing ? "观察" : "重复",95,228,23,ivory);c.text("长度  \(sequence.count)",731,249,19,lilac)
    }
}
