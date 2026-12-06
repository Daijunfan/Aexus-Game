import AppKit

@MainActor
enum GameControls {
    static let rows: [(String,String,String)] = [
        ("移动","↑ ↓ ← →","十字键 / 左摇杆"),
        ("轻攻击 / 连击","A · 连按 A","X · 连按 X"),
        ("重攻击 / 连击","S · 连按 S","Y / B"),
        ("轻重衔接","A A A S","X X X Y"),
        ("七段连击","A A A A S S S","X X X X Y Y Y"),
        ("升龙拳","同时按 A + S","同时按 X + Y"),
        ("跑动","双击 ← 或 →","双推左摇杆 / 方向键"),
        ("跑动冲撞","跑动中按 A","跑动中按 X"),
        ("抓住目标","步行贴近目标","走近可抓取目标"),
        ("投掷","持物时按 A / S","持物时按 X / Y"),
        ("向上投物","举物时 ↑ + S","举物时 ↑ + Y"),
        ("暂停 / 继续","Esc / Space","Menu"),
        ("重开 / 静音","⌘R / ⌘M","原生工具栏"),
        ("全屏 / 速查","⌃⌘F / ⌘?","原生工具栏")
    ]
    static var plainText: String {
        "Dad 'n Me · 操作与连招\n\n" + rows.map { "\($0.0)：\($0.1)  |  \($0.2)" }.joined(separator:"\n")
        + "\n\n连击需要把握动作衔接；持续按住攻击键不会自动连发。\n怒气、硬直、抓举距离及敌人反击均遵循原作。\n"
    }
    static func panel() -> NSView {
        let root = NSView(frame:NSRect(x:0,y:0,width:490,height:690))
        root.wantsLayer=true;root.layer?.backgroundColor=NSColor(calibratedRed:0.09,green:0.08,blue:0.12,alpha:1).cgColor
        let title=label("出招速查",size:25,weight:.bold,color:.white)
        title.frame=NSRect(x:28,y:630,width:430,height:36);root.addSubview(title)
        let subtitle=label("键盘与手柄 · 原作节奏",size:12,weight:.medium,color:NSColor(white:0.68,alpha:1))
        subtitle.frame=NSRect(x:29,y:606,width:430,height:20);root.addSubview(subtitle)
        for (i,row) in rows.enumerated() {
            let y=567-CGFloat(i)*36
            let name=label(row.0,size:12,weight:.semibold,color:NSColor(white:0.9,alpha:1))
            name.frame=NSRect(x:28,y:y,width:122,height:21);root.addSubview(name)
            let key=label(row.1,size:12,weight:.medium,color:NSColor(calibratedRed:0.81,green:0.68,blue:1,alpha:1))
            key.frame=NSRect(x:153,y:y,width:160,height:21);root.addSubview(key)
            let pad=label(row.2,size:11,weight:.regular,color:NSColor(white:0.65,alpha:1))
            pad.frame=NSRect(x:310,y:y,width:160,height:21);root.addSubview(pad)
        }
        let foot=label("连击需按节奏衔接；抓举需贴近目标。\n无限生命保留受击硬直、怒气变化与全部敌人行为。",size:11,weight:.regular,color:NSColor(white:0.56,alpha:1))
        foot.frame=NSRect(x:28,y:30,width:435,height:48);foot.maximumNumberOfLines=3;root.addSubview(foot)
        return root
    }
    static func label(_ text:String,size:CGFloat,weight:NSFont.Weight,color:NSColor) -> NSTextField {
        let l=NSTextField(labelWithString:text);l.font = .systemFont(ofSize:size,weight:weight);l.textColor=color
        l.lineBreakMode = .byWordWrapping;return l
    }
}
