import AppKit
import Foundation

// Deterministic native artwork: a combat cap, expressive face and a forward glove.
// Uses no image service or external assets.
_ = NSApplication.shared.setActivationPolicy(.prohibited)
let args = CommandLine.arguments
let out = args.count > 1 ? args[1] : "assets/AppIcon-1024.png"
let size = args.count > 2 ? Int(args[2]) ?? 1024 : 1024
guard size > 0, size <= 4096,
      let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,
           bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,
           bytesPerRow:0,bitsPerPixel:0),
      let context=NSGraphicsContext(bitmapImageRep:bitmap) else { fatalError("Unable to create image") }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current=context
let cg=context.cgContext
cg.scaleBy(x:CGFloat(size)/1024,y:CGFloat(size)/1024)
cg.translateBy(x:0,y:1024)
cg.scaleBy(x:1,y:-1)
func color(_ hex:UInt32,_ alpha:CGFloat=1)->NSColor { NSColor(srgbRed:CGFloat((hex>>16)&255)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:alpha) }
func shape(_ points:[(CGFloat,CGFloat)],_ fill:UInt32,stroke:UInt32?=nil,width:CGFloat=7){
 let p=NSBezierPath();for(i,pt)in points.enumerated(){if i==0{p.move(to:NSPoint(x:pt.0,y:pt.1))}else{p.line(to:NSPoint(x:pt.0,y:pt.1))}};p.close()
 color(fill).setFill();p.fill();if let stroke{color(stroke).setStroke();p.lineWidth=width;p.lineJoinStyle = .round;p.stroke()}
}
func ellipse(_ r:NSRect,_ fill:UInt32,stroke:UInt32?=nil,width:CGFloat=7){let p=NSBezierPath(ovalIn:r);color(fill).setFill();p.fill();if let stroke{color(stroke).setStroke();p.lineWidth=width;p.stroke()}}
func grad(_ p:NSBezierPath,_ top:UInt32,_ bottom:UInt32){NSGradient(starting:color(top),ending:color(bottom))!.draw(in:p,angle:90)}
func path(_ f:(NSBezierPath)->Void)->NSBezierPath{let p=NSBezierPath();f(p);return p}
func paint(_ p:NSBezierPath,_ top:UInt32,_ bottom:UInt32,stroke:UInt32=0x201b23,width:CGFloat=9){
 grad(p,top,bottom);color(stroke).setStroke();p.lineWidth=width;p.lineJoinStyle = .round;p.stroke()
}
func line(_ pts:[(CGFloat,CGFloat)],_ hex:UInt32,_ width:CGFloat){let p=NSBezierPath();for(i,pt)in pts.enumerated(){if i==0{p.move(to:NSPoint(x:pt.0,y:pt.1))}else{p.line(to:NSPoint(x:pt.0,y:pt.1))}};color(hex).setStroke();p.lineWidth=width;p.lineCapStyle = .round;p.stroke()}
let tile=NSBezierPath(roundedRect:NSRect(x:64,y:64,width:896,height:896),xRadius:198,yRadius:198)
NSGraphicsContext.saveGraphicsState()
let shadow=NSShadow();shadow.shadowColor=color(0x000000,0.45);shadow.shadowOffset=NSSize(width:0,height:18);shadow.shadowBlurRadius=24;shadow.set()
color(0x171823).setFill();tile.fill()
NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.saveGraphicsState();tile.addClip()
grad(tile,0x262936,0x0c0e18)
let glow=NSGradient(colors:[color(0xff3f36,0.65),color(0xbf132e,0.05)])!
glow.draw(in:NSBezierPath(ovalIn:NSRect(x:125,y:155,width:800,height:800)),relativeCenterPosition:NSPoint(x:0.1,y:0.05))
let ring=NSBezierPath();ring.appendArc(withCenter:NSPoint(x:515,y:530),radius:330,startAngle:215,endAngle:545,clockwise:false)
color(0xff7446,0.85).setStroke();ring.lineWidth=17;ring.stroke()
let ring2=NSBezierPath();ring2.appendArc(withCenter:NSPoint(x:515,y:530),radius:355,startAngle:223,endAngle:292)
color(0xffcf70,0.8).setStroke();ring2.lineWidth=5;ring2.stroke()
for(x,y,s)in [(CGFloat(792),CGFloat(277),CGFloat(23)),(241,651,15),(775,827,12),(253,262,10)]{
 shape([(x-s,y),(x-5,y-5),(x,y-s),(x+5,y-5),(x+s,y),(x+5,y+5),(x,y+s),(x-5,y+5)],0xffdb93)
}
// Back shoulder and red sleeve.
let torso=path{p in p.move(to:NSPoint(x:286,y:733));p.curve(to:NSPoint(x:396,y:619),controlPoint1:NSPoint(x:306,y:643),controlPoint2:NSPoint(x:352,y:621));p.curve(to:NSPoint(x:645,y:661),controlPoint1:NSPoint(x:481,y:591),controlPoint2:NSPoint(x:608,y:619));p.curve(to:NSPoint(x:775,y:925),controlPoint1:NSPoint(x:722,y:711),controlPoint2:NSPoint(x:773,y:812));p.line(to:NSPoint(x:266,y:940));p.close()}
paint(torso,0xff493d,0xb9142a)
let body=path{p in p.move(to:NSPoint(x:372,y:694));p.line(to:NSPoint(x:401,y:663));p.line(to:NSPoint(x:445,y:739));p.line(to:NSPoint(x:561,y:735));p.line(to:NSPoint(x:585,y:647));p.line(to:NSPoint(x:635,y:667));p.line(to:NSPoint(x:618,y:759));p.curve(to:NSPoint(x:721,y:944),controlPoint1:NSPoint(x:693,y:782),controlPoint2:NSPoint(x:717,y:866));p.line(to:NSPoint(x:307,y:944));p.line(to:NSPoint(x:326,y:798));p.line(to:NSPoint(x:400,y:760));p.close()}
paint(body,0x3689ff,0x123278)
ellipse(NSRect(x:405,y:746,width:40,height:42),0xffd577,stroke:0x9b632d,width:5)
ellipse(NSRect(x:583,y:739,width:40,height:42),0xffd577,stroke:0x9b632d,width:5)
line([(472,856),(565,853)],0x113365,5)
// Hair silhouette and ear.
ellipse(NSRect(x:274,y:351,width:295,height:301),0x3b2021,stroke:0x1d1420,width:10)
ellipse(NSRect(x:279,y:447,width:95,height:129),0xf7ab77,stroke:0x4b262c,width:8)
ellipse(NSRect(x:310,y:477,width:46,height:61),0xd68155)
// Head turned right.
let head=path{p in p.move(to:NSPoint(x:354,y:344));p.curve(to:NSPoint(x:624,y:350),controlPoint1:NSPoint(x:429,y:301),controlPoint2:NSPoint(x:571,y:296));p.curve(to:NSPoint(x:662,y:489),controlPoint1:NSPoint(x:661,y:381),controlPoint2:NSPoint(x:646,y:442));p.curve(to:NSPoint(x:621,y:633),controlPoint1:NSPoint(x:671,y:557),controlPoint2:NSPoint(x:654,y:606));p.curve(to:NSPoint(x:435,y:676),controlPoint1:NSPoint(x:582,y:674),controlPoint2:NSPoint(x:487,y:692));p.curve(to:NSPoint(x:346,y:534),controlPoint1:NSPoint(x:370,y:655),controlPoint2:NSPoint(x:362,y:597));p.curve(to:NSPoint(x:354,y:344),controlPoint1:NSPoint(x:329,y:476),controlPoint2:NSPoint(x:327,y:406));p.close()}
paint(head,0xffdb9b,0xef9f68,stroke:0x4c2927,width:9)
// Hair sideburn, cheek.
shape([(342,410),(382,399),(389,458),(365,470),(362,520),(340,506),(329,451)],0x4a2725)
ellipse(NSRect(x:390,y:536,width:91,height:71),0xf4ae74)
// Eyes.
ellipse(NSRect(x:419,y:386,width:66,height:116),0xfffaf0,stroke:0x432a29,width:5)
ellipse(NSRect(x:535,y:389,width:62,height:111),0xfffaf0,stroke:0x432a29,width:5)
ellipse(NSRect(x:453,y:416,width:29,height:67),0x438fd0)
ellipse(NSRect(x:563,y:417,width:28,height:64),0x438fd0)
ellipse(NSRect(x:463,y:425,width:17,height:51),0x192737)
ellipse(NSRect(x:573,y:425,width:16,height:47),0x192737)
ellipse(NSRect(x:462,y:426,width:10,height:16),0xffffff)
ellipse(NSRect(x:572,y:427,width:10,height:15),0xffffff)
line([(411,384),(449,368),(482,380)],0x442528,15)
line([(538,378),(568,371),(597,388)],0x442528,14)
// Smile and broad moustache.
ellipse(NSRect(x:466,y:564,width:135,height:58),0x7e342e,stroke:0x4b2528,width:4)
let teeth=path{p in p.move(to:NSPoint(x:476,y:574));p.curve(to:NSPoint(x:585,y:574),controlPoint1:NSPoint(x:511,y:586),controlPoint2:NSPoint(x:550,y:585));p.line(to:NSPoint(x:578,y:593));p.curve(to:NSPoint(x:486,y:592),controlPoint1:NSPoint(x:551,y:604),controlPoint2:NSPoint(x:513,y:603));p.close()};color(0xfff6de).setFill();teeth.fill()
for r in [NSRect(x:407,y:514,width:83,height:65),NSRect(x:451,y:524,width:78,height:64),NSRect(x:492,y:531,width:82,height:61),NSRect(x:538,y:525,width:72,height:61),NSRect(x:574,y:512,width:69,height:60)]{ellipse(r,0x302328)}
// Nose in foreground.
let nose=NSBezierPath(ovalIn:NSRect(x:501,y:449,width:166,height:109));paint(nose,0xffe1a4,0xed9c65,stroke:0x9c4e39,width:6)
ellipse(NSRect(x:529,y:459,width:68,height:22),0xffeabc)
// Cap dome.
let cap=path{p in p.move(to:NSPoint(x:279,y:372));p.curve(to:NSPoint(x:309,y:248),controlPoint1:NSPoint(x:263,y:321),controlPoint2:NSPoint(x:274,y:287));p.curve(to:NSPoint(x:568,y:192),controlPoint1:NSPoint(x:371,y:173),controlPoint2:NSPoint(x:491,y:171));p.curve(to:NSPoint(x:665,y:314),controlPoint1:NSPoint(x:630,y:210),controlPoint2:NSPoint(x:666,y:255));p.curve(to:NSPoint(x:527,y:368),controlPoint1:NSPoint(x:640,y:343),controlPoint2:NSPoint(x:572,y:355));p.curve(to:NSPoint(x:279,y:372),controlPoint1:NSPoint(x:450,y:387),controlPoint2:NSPoint(x:349,y:386));p.close()}
paint(cap,0xff5550,0xb81b32,stroke:0x4e1826,width:10)
let capshine=path{p in p.move(to:NSPoint(x:308,y:283));p.curve(to:NSPoint(x:540,y:218),controlPoint1:NSPoint(x:360,y:204),controlPoint2:NSPoint(x:479,y:192));p.curve(to:NSPoint(x:325,y:306),controlPoint1:NSPoint(x:429,y:205),controlPoint2:NSPoint(x:350,y:263))};color(0xff9890,0.8).setStroke();capshine.lineWidth=8;capshine.lineCapStyle = .round;capshine.stroke()
ellipse(NSRect(x:413,y:241,width:122,height:109),0xfff4dc,stroke:0xffc6af,width:4)
shape([(434,322),(442,265),(461,266),(474,293),(487,265),(507,266),(518,322),(497,322),(492,290),(479,314),(467,314),(453,289),(451,322)],0xda2739)
// Cap bill.
let bill=path{p in p.move(to:NSPoint(x:377,y:356));p.curve(to:NSPoint(x:661,y:314),controlPoint1:NSPoint(x:480,y:308),controlPoint2:NSPoint(x:598,y:302));p.curve(to:NSPoint(x:723,y:346),controlPoint1:NSPoint(x:699,y:319),controlPoint2:NSPoint(x:720,y:332));p.curve(to:NSPoint(x:578,y:393),controlPoint1:NSPoint(x:721,y:378),controlPoint2:NSPoint(x:660,y:395));p.curve(to:NSPoint(x:377,y:356),controlPoint1:NSPoint(x:500,y:384),controlPoint2:NSPoint(x:419,y:365));p.close()}
paint(bill,0xf63d40,0xb71b2e,stroke:0x591f2a,width:8)
// Rear glove and sleeve accent.
ellipse(NSRect(x:242,y:677,width:125,height:145),0xe8edf7,stroke:0x29334c,width:8)
line([(268,713),(305,710)],0x9eabc5,5)
line([(260,741),(300,737)],0x9eabc5,5)
// Forward red forearm.
let arm=path{p in p.move(to:NSPoint(x:615,y:697));p.curve(to:NSPoint(x:719,y:625),controlPoint1:NSPoint(x:640,y:647),controlPoint2:NSPoint(x:680,y:623));p.line(to:NSPoint(x:831,y:705));p.line(to:NSPoint(x:726,y:810));p.line(to:NSPoint(x:649,y:793));p.close()};paint(arm,0xff654a,0xc12330,width:9)
// Cuff then large foreshortened white fist.
let cuff=NSBezierPath(roundedRect:NSRect(x:682,y:688,width:127,height:113),xRadius:30,yRadius:30);paint(cuff,0xffffff,0xbacbe3,stroke:0x29334c,width:8)
let glove=path{p in p.move(to:NSPoint(x:692,y:702));p.curve(to:NSPoint(x:673,y:626),controlPoint1:NSPoint(x:661,y:680),controlPoint2:NSPoint(x:657,y:649));p.curve(to:NSPoint(x:686,y:557),controlPoint1:NSPoint(x:665,y:598),controlPoint2:NSPoint(x:672,y:570));p.curve(to:NSPoint(x:747,y:532),controlPoint1:NSPoint(x:700,y:535),controlPoint2:NSPoint(x:720,y:530));p.curve(to:NSPoint(x:806,y:536),controlPoint1:NSPoint(x:764,y:520),controlPoint2:NSPoint(x:791,y:523));p.curve(to:NSPoint(x:859,y:558),controlPoint1:NSPoint(x:826,y:530),controlPoint2:NSPoint(x:849,y:540));p.curve(to:NSPoint(x:885,y:624),controlPoint1:NSPoint(x:888,y:565),controlPoint2:NSPoint(x:899,y:595));p.curve(to:NSPoint(x:854,y:721),controlPoint1:NSPoint(x:885,y:672),controlPoint2:NSPoint(x:879,y:701));p.curve(to:NSPoint(x:763,y:751),controlPoint1:NSPoint(x:830,y:751),controlPoint2:NSPoint(x:791,y:759));p.curve(to:NSPoint(x:692,y:702),controlPoint1:NSPoint(x:730,y:744),controlPoint2:NSPoint(x:708,y:723));p.close()}
paint(glove,0xffffff,0xc1d2e8,stroke:0x283049,width:10)
let thumb=path{p in p.move(to:NSPoint(x:696,y:630));p.curve(to:NSPoint(x:759,y:612),controlPoint1:NSPoint(x:716,y:610),controlPoint2:NSPoint(x:741,y:609));p.curve(to:NSPoint(x:778,y:657),controlPoint1:NSPoint(x:783,y:615),controlPoint2:NSPoint(x:790,y:646));p.line(to:NSPoint(x:731,y:698));p.curve(to:NSPoint(x:696,y:630),controlPoint1:NSPoint(x:694,y:698),controlPoint2:NSPoint(x:680,y:655));p.close()};paint(thumb,0xffffff,0xc5d4e5,stroke:0x687e9b,width:6)
line([(747,548),(741,585)],0x91a4bf,5)
line([(802,549),(796,586)],0x91a4bf,5)
line([(851,572),(845,601)],0x91a4bf,5)
line([(789,706),(833,689)],0x96a9c3,5)
NSGraphicsContext.restoreGraphicsState()
color(0xffffff,0.16).setStroke();tile.lineWidth=2;tile.stroke()
NSGraphicsContext.restoreGraphicsState()
guard let png=bitmap.representation(using:.png,properties:[:])else{fatalError("PNG encoding")}
try FileManager.default.createDirectory(at:URL(fileURLWithPath:out).deletingLastPathComponent(),withIntermediateDirectories:true)
try png.write(to:URL(fileURLWithPath:out),options:.atomic)
print("ICON_OK \(size)x\(size) \(out)")
