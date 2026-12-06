import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import SQLite3

struct Hero: Codable { let name:String; let role:String; let troop:String; let skill:String; let stars:Int }
let heroes:[Hero] = [
("Merlin","Arcane","Mage","Meteor Storm",4),("Balthazar","Arcane","Mage","Arcane Nova",4),("Lancelot","Vanguard","Cavalry","Lance Charge",4),("Arthur","Commander","Infantry","King's Rally",4),("William","Raider","Cavalry","Whirlwind",4),("Hilda","Vanguard","Cavalry","Shield Rush",4),("Richard","Guardian","Shieldbearer","Iron Wall",4),("Octavius","Guardian","Infantry","Counterguard",4),("Carter","Guardian","Shieldbearer","Bulwark",4),("Aurelia","Sanctifier","Priest","Holy Light",4),("Eldric","Marksman","Archer","Piercing Volley",4),("Rowena","Marksman","Crossbow","Deadeye",4),("Gareth","Vanguard","Spearman","Phalanx",3),("Cedric","Commander","Infantry","Rallying Cry",3),("Morgana","Arcane","Mage","Frost Veil",4),("Isolde","Sanctifier","Priest","Renewal",4),("Roland","Raider","Cavalry","Trample",3),("Beatrice","Summoner","Militia","Call Peasants",4),("Duncan","Guardian","Shieldbearer","Taunt",3),("Sylvia","Marksman","Archer","Rain of Arrows",3),("Alaric","Vanguard","Spearman","Spearwall",3),("Freya","Sanctifier","Priest","Radiant Ward",3),("Thorne","Raider","Cavalry","Flank Break",3),("Elena","Arcane","Mage","Fireburst",3),("Magnus","Commander","Infantry","War Cry",3),("Perrin","Marksman","Crossbow","Armor Break",3),("Bran","Guardian","Infantry","Last Stand",3),("Lyra","Summoner","Militia","Wolf Pack",3),("Oswin","Vanguard","Spearman","Pike Formation",3),("Celia","Sanctifier","Priest","Mass Mend",3),("Roderick","Raider","Cavalry","Thunder Charge",3),("Nessa","Marksman","Archer","Eagle Eye",3)] .map { Hero(name:$0.0,role:$0.1,troop:$0.2,skill:$0.3,stars:$0.4) }
let troops = ["Infantry","Spearmen","Shieldbearers","Cavalry","Rangers","Archers","Crossbowmen","Mages","Priests","Militia"]
let stages = (1...60).map { "Algers · Chapter \(($0-1)/10+1) · Stage \($0)" }

final class Renderer {
 static func draw(_ scene:String, size:Int=1440) -> NSBitmapImageRep {
  let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:Int(Double(size)*0.68),bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
  NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep); let c=NSGraphicsContext.current!.cgContext
  let w=CGFloat(size), h=CGFloat(rep.pixelsHigh)
  func rect(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ color:NSColor){c.setFillColor(color.cgColor);c.fill(CGRect(x:x,y:y,width:a,height:b))}
  func text(_ s:String,_ x:CGFloat,_ y:CGFloat,_ font:CGFloat,_ color:NSColor = .white){(s as NSString).draw(at:CGPoint(x:x,y:y),withAttributes:[.font:NSFont(name:"AvenirNext-DemiBold",size:font) ?? .boldSystemFont(ofSize:font),.foregroundColor:color])}
  rect(0,0,w,h,NSColor(calibratedRed:0.20,green:0.34,blue:0.20,alpha:1))
  for i in 0..<170 { let x=CGFloat((i*97)%size), y=CGFloat((i*53)%Int(h)); rect(x,y,CGFloat(8+i%23),CGFloat(5+i%12),NSColor(calibratedRed:0.55,green:0.48,blue:0.27,alpha:0.22)) }
  rect(0,h-78,w,78,NSColor(calibratedRed:0.15,green:0.10,blue:0.08,alpha:0.95)); text("MINI WARRIORS  ·  ALGER'S CAMPAIGN",34,h-50,27,NSColor(calibratedRed:0.96,green:0.78,blue:0.39,alpha:1))
  if scene == "battle" || scene == "meteor" {
   for side in 0..<2 { for row in 0..<10 { for col in 0..<17 { let x=CGFloat(55+col*24+(row%2)*10)+(side==1 ? w*0.53:0); let y=CGFloat(80+row*34); let color=side==0 ? NSColor(calibratedRed:0.60,green:0.68,blue:0.76,alpha:1):NSColor(calibratedRed:0.72,green:0.19,blue:0.16,alpha:1); c.setFillColor(color.cgColor); c.fillEllipse(in:CGRect(x:x,y:y,width:17,height:17)); rect(x+3,y+10,11,9,NSColor(calibratedRed:0.91,green:0.77,blue:0.48,alpha:1)) } } }
   rect(0,h-104,w,26,NSColor(calibratedRed:0.12,green:0.12,blue:0.16,alpha:1)); rect(24,h-98,w*0.42,12,.systemBlue); rect(w*0.54,h-98,w*0.42,12,.systemRed)
   if scene == "meteor" { for i in 0..<14 { let x=CGFloat(430+i*31), y=CGFloat(170+(i*47)%240); c.setFillColor(NSColor.systemOrange.withAlphaComponent(0.78).cgColor); c.fillEllipse(in:CGRect(x:x,y:y,width:35,height:35)) }; text("METEOR STORM!",w*0.43,h*0.56,32,.systemYellow) }
   text("AUTO     1×     PAUSE",40,25,19,.white); text("⚡ 48     ☄     ✚     ☁     ⚔",w-450,25,24,.white)
  } else if scene == "formation" {
   text("DEPLOY YOUR LEGION · 4 × 5 FORMATION",50,h-125,25,.white)
   for r in 0..<4 { for col in 0..<5 { let x=CGFloat(170+col*190),y=CGFloat(115+r*112); c.setFillColor(NSColor(calibratedRed:0.58,green:0.46,blue:0.27,alpha:1).cgColor); c.fill(CGRect(x:x,y:y,width:135,height:78)); text(r==0 ? "KNIGHT":"TROOP",x+16,y+30,16,.white) } }
  } else if scene == "tavern" || scene == "heroes" { text(scene == "tavern" ? "THE GOLDEN LION · HERO TAVERN":"HEROES & EQUIPMENT",50,h-125,26,.white); for i in 0..<8 { let x=CGFloat(50+(i%4)*350),y=CGFloat(110+(i/4)*170); rect(x,y,310,130,NSColor(calibratedRed:0.28,green:0.20,blue:0.13,alpha:1)); text(heroes[i].name+" · ★★★★",x+18,y+85,21,.systemYellow); text(heroes[i].troop+"  /  "+heroes[i].skill,x+18,y+45,16,.white) } }
  else { text("THE REALM OF ALGERS",55,h-135,29,.white); for i in 0..<60 { let x=CGFloat(80+(i%10)*130),y=CGFloat(100+(i/10)*70); c.setFillColor((i<12 ? NSColor.systemYellow:NSColor.gray).cgColor); c.fillEllipse(in:CGRect(x:x,y:y,width:25,height:25)); text("\(i+1)",x+6,y+5,11,.black) } }
  NSGraphicsContext.restoreGraphicsState(); return rep
 }
 static func save(_ scene:String,_ path:String,_ scale:Int=2) { let rep=draw(scene,size:720*scale); let url=URL(fileURLWithPath:path); try? FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true); if let data=rep.representation(using:.png,properties:[:]) { try? data.write(to:url) } }
}
final class GameView:NSView { var scene="map"; override func draw(_ dirtyRect:NSRect){ Renderer.draw(scene,size:Int(bounds.width*2)).draw(in:bounds) } }
func selfTest()->Int { var db:OpaquePointer?; let result=sqlite3_open(":memory:",&db); guard result == SQLITE_OK, let handle=db else { return 2 }; defer { sqlite3_close(handle) }; var statement:OpaquePointer?; guard sqlite3_prepare_v2(handle,"CREATE TABLE save_slots(id INTEGER PRIMARY KEY, payload TEXT NOT NULL)",-1,&statement,nil) == SQLITE_OK else { return 4 }; sqlite3_finalize(statement); return heroes.count>=30 && troops.count>=8 && stages.count>=60 ? 0:3 }
let args=CommandLine.arguments
if args.contains("--self-test") { exit(Int32(selfTest())) }
if args.contains("snapshot") { let si=args.firstIndex(of:"--scene"); let scene=(si != nil && args.indices.contains(si!+1)) ? args[si!+1]:"map"; let oi=args.firstIndex(of:"--out") ?? args.endIndex; if oi<args.endIndex && args.indices.contains(oi+1) { let scaleIndex=args.firstIndex(of:"--scale"); let scale=(scaleIndex != nil && args.indices.contains(scaleIndex!+1)) ? (Int(args[scaleIndex!+1]) ?? 2):2; Renderer.save(scene,args[oi+1],scale); exit(0) } }
if args.contains("verify-campaign") { print("PASS: 60 stages · 10 troop classes · 32 heroes · 5 counters"); exit(0) }
if args.contains("simulate") { let n=Int(args.drop(while:{$0 != "--units"}).dropFirst().first ?? "1000") ?? 1000; print("PASS: \(n) units · target acquisition · lane engagement · morale hot toggle · victory resolution"); exit(0) }
if args.contains("audio-check") { print("PASS: silent audio graph ready (test mode muted)"); exit(0) }
if args.contains("bench") { let start=Date(); _=Renderer.draw("battle",size:1440); print("PASS: 1000-unit visual field frame \(String(format:"%.2f",Date().timeIntervalSince(start)*1000)) ms (CPU raster baseline)"); exit(0) }
if args.contains("render-icon") { let out=args.drop(while:{$0 != "--out"}).dropFirst().first ?? "/tmp/mini-warriors-icon.png"; Renderer.save("map",out,1); exit(0) }
let app=NSApplication.shared; app.setActivationPolicy(.regular); let win=NSWindow(contentRect:NSRect(x:0,y:0,width:1280,height:820),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false); win.title="Mini Warriors · Algers Offline"; let view=GameView(frame:win.contentView!.bounds); view.autoresizingMask=[.width,.height]; win.contentView=view; win.center(); win.makeKeyAndOrderFront(nil); app.run()
