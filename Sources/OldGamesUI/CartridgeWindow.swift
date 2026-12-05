import AppKit
import Metal
import QuartzCore
import AVFoundation
import GameController
import OldGamesArcade
import OldGamesStorage

@MainActor
private final class ChipAudio {
    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players = [AVAudioPlayerNode]()
    private var next = 0
    private var cache = [String: AVAudioPCMBuffer]()
    init() {
        guard NSApp.activationPolicy() != .prohibited else { return }
        for _ in 0..<8 {
            let player = AVAudioPlayerNode()
            engine.attach(player); engine.connect(player,to:engine.mainMixerNode,format:format)
            players.append(player)
        }
        do { try engine.start(); players.forEach { $0.play() } } catch { players = [] }
    }
    func play(_ tone: ArcadeTone) {
        guard !players.isEmpty, tone.frequency.isFinite, tone.duration.isFinite, tone.volume.isFinite else { return }
        let f = Int(min(12000,max(30,tone.frequency))), n = Int(min(1.5,max(0.008,tone.duration))*44100)
        let key = "\(f)-\(n)-\(tone.voice)"
        let buffer: AVAudioPCMBuffer
        if let found = cache[key] { buffer = found }
        else {
            guard let b = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(n)),
                  let dst = b.floatChannelData?[0] else { return }
            b.frameLength = AVAudioFrameCount(n)
            for i in 0..<n {
                let t = Double(i)/44100, phase = (t*Double(f)).truncatingRemainder(dividingBy:1)
                let w: Double
                switch tone.voice % 4 {
                case 1: w = 1-4*abs(phase-0.5)
                case 2: w = phase < 0.23 ? 0.7 : -0.22
                case 3: w = sin(t*Double(f)*6.283 + 2.2*sin(t*Double(f)*12.566))
                default: w = sin(phase*6.283)
                }
                dst[i] = Float(w * min(1,Double(i)/100) * pow(1-Double(i)/Double(n),1.5))
            }
            if cache.count < 160 { cache[key] = b }; buffer = b
        }
        let p = players[next]; next = (next+1)%players.count
        p.volume = Float(min(0.5,max(0,tone.volume)))
        p.scheduleBuffer(buffer,at:nil,options:.interrupts)
    }
    func stop() { engine.stop(); players.removeAll() }
}

@MainActor
public final class CartridgeWindows: NSObject, NSWindowDelegate {
    public static let shared = CartridgeWindows()
    private var rooms = [ObjectIdentifier: ArcadeView]()
    public func show(_ item: Cartridge, database: HubDatabase?) {
        let surface = ArcadeView(item, database:database)
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:960,height:604),
                              styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title = item.title + "  ·  " + item.english
        window.minSize = NSSize(width:600,height:410); window.isReleasedWhenClosed = false
        window.contentView = surface; window.delegate = self
        rooms[ObjectIdentifier(window)] = surface
        surface.retainWindow(window)
        guard NSApp.activationPolicy() != .prohibited else { return }
        window.center(); window.makeKeyAndOrderFront(nil); window.makeFirstResponder(surface)
        surface.start(window)
    }
    /// Follows the native launch factory while the headless application keeps every window offscreen.
    public func verifyBackgroundLaunch(_ item: Cartridge, database: HubDatabase?) -> Bool {
        guard NSApp.activationPolicy() == .prohibited else { return false }
        let prior = Set(rooms.keys)
        show(item,database:database)
        guard let id = rooms.keys.first(where:{ !prior.contains($0) }),let surface = rooms[id],
              let window = surface.window else { return false }
        let healthy = !window.isVisible && surface.session.cartridge.id == item.id && surface.session.game.outcome == .playing
        window.close()
        return healthy && rooms[id] == nil && surface.session.closed
    }
    public func verifyOffscreenMetal() -> Bool { ArcadeMetalSurface.probe() }
    public func closeAll() {
        let active = Array(rooms.values)
        for surface in active { surface.window?.close() }
    }
    public var hasKeyGame: Bool { NSApp.keyWindow.map { rooms[ObjectIdentifier($0)] != nil } ?? false }
    public func windowWillClose(_ notification: Notification) {
        if let win = notification.object as? NSWindow { rooms.removeValue(forKey:ObjectIdentifier(win))?.finish() }
    }
    public func windowDidResignKey(_ notification: Notification) {
        if let win = notification.object as? NSWindow { rooms[ObjectIdentifier(win)]?.blur() }
    }
}
@MainActor
private final class ArcadeView: NSView {
    let session: ArcadeSession
    private let db: HubDatabase?
    private let sessionID: Int64?
    private var best: Int
    private var display: CADisplayLink?
    private var metal: ArcadeMetalSurface?
    private var audio: ChipAudio?
    private var lastTime = 0.0, carry = 0.0
    private var keyCodes = Set<UInt16>()
    private var held = Set<Button>(), edges = Set<Button>(), padHeld = Set<Button>()
    private var mouse = CGPoint(x:480,y:270)
    private var titleScreen = true
    private var feedback = ""
    private var savedScore = 0
    private let pack: Int
    private var previousOutcome = Outcome.playing
    private var trackedWindow: NSWindow?
    private var mouseTracking: NSTrackingArea?
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    init(_ item: Cartridge,database: HubDatabase?) {
        db = database
        sessionID = database?.beginPlaySession(gameID:item.id,launchMode:"cartridge")
        best = Int(database?.setting(forKey:"arcade.best."+item.id) ?? "") ?? 0
        let level = Int(database?.setting(forKey:"arcade.level."+item.id) ?? "") ?? 1
        session = ArcadeSession(item,level:min(3,max(1,level)),recording:true)
        pack = Int(item.id.dropFirst(4).prefix(2)) ?? 1
        super.init(frame:NSRect(x:0,y:0,width:960,height:604))
        wantsLayer = true
    }
    required init?(coder: NSCoder) { nil }
    func retainWindow(_ window:NSWindow) { trackedWindow = window }
    func start(_ window: NSWindow) {
        trackedWindow = window
        if NSApp.activationPolicy() != .prohibited, let device = MTLCreateSystemDefaultDevice(), let surface = ArcadeMetalSurface(device:device) {
            metal = surface; addSubview(surface); surface.frame = playRect
        }
        let link = displayLink(target:self,selector:#selector(tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum:30,maximum:120,preferred:120)
        link.add(to:.main,forMode:.common); display = link
    }
    func finish() {
        display?.invalidate(); display = nil
        persist(); session.close(); if let sessionID { db?.endPlaySession(sessionID:sessionID) }
        audio?.stop(); audio = nil; trackedWindow = nil
    }
    func blur() {
        keyCodes.removeAll(); held.removeAll(); edges.removeAll(); padHeld.removeAll()
        if !titleScreen && !session.paused && session.game.outcome == .playing { session.togglePause() }
        needsDisplay = true
    }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let mouseTracking { removeTrackingArea(mouseTracking) }
        let track = NSTrackingArea(rect:.zero,options:[.activeInKeyWindow,.inVisibleRect,.mouseMoved],owner:self,userInfo:nil)
        addTrackingArea(track); mouseTracking = track
    }
    private func persist() {
        if session.game.score > best {
            best = db?.recordArcadeHighScore(session.game.score,gameID:session.cartridge.id) ?? session.game.score
        }
        db?.setSetting(String(session.level),forKey:"arcade.level."+session.cartridge.id)
    }
    private var playRect: CGRect {
        let scale = min(bounds.width/960,max(1,bounds.height-66)/540)
        return CGRect(x:(bounds.width-960*scale)/2,y:(bounds.height-66-540*scale)/2,width:960*scale,height:540*scale)
    }
    private func begin() {
        titleScreen = false; previousOutcome = .playing; savedScore = 0
        if audio == nil { audio = ChipAudio() }
        needsDisplay = true
    }
    private func restart(_ level: Int? = nil) {
        persist(); session.restart(level:level); edges.removeAll(); begin(); persist()
    }
    private func readPads() -> Set<Button> {
        var result = Set<Button>()
        for (index,c) in GCController.controllers().prefix(2).enumerated() {
            guard let p = c.extendedGamepad else { continue }
            let keys: [Button] = index == 0 ? [.left,.right,.up,.down,.action,.alt] : [.p2Left,.p2Right,.p2Up,.p2Down,.p2Action,.p2Alt]
            for (i,hit) in [p.dpad.left.isPressed || p.leftThumbstick.xAxis.value < -0.35,
                            p.dpad.right.isPressed || p.leftThumbstick.xAxis.value > 0.35,
                            p.dpad.up.isPressed || p.leftThumbstick.yAxis.value > 0.35,
                            p.dpad.down.isPressed || p.leftThumbstick.yAxis.value < -0.35,
                            p.buttonA.isPressed,p.buttonB.isPressed].enumerated() where hit { result.insert(keys[i]) }
        }
        return result
    }
    @objc private func tick(_ link: CADisplayLink) {
        let now = link.timestamp, delta = lastTime == 0 ? 0 : min(0.1,max(0,now-lastTime)); lastTime = now
        guard window?.isKeyWindow == true else { carry = 0; return }
        let current = readPads(), fresh = current.subtracting(padHeld); padHeld = current; edges.formUnion(fresh)
        if fresh.contains(.action) && !titleScreen && (session.game.outcome != .playing || session.paused) { confirm() }
        else if titleScreen, fresh.contains(.action) { begin() }
        guard !titleScreen, !session.paused, session.game.outcome == .playing else { carry = 0; return }
        carry += delta
        while carry >= 1.0/120 {
            let input = InputFrame(held:held.union(padHeld),pressed:edges,x:mouse.x,y:mouse.y)
            edges.removeAll(); session.step(input); carry -= 1.0/120
            if let source = session.game as? any ArcadeAudioSource {
                for tone in source.drainAudioEvents() { audio?.play(tone) }
            } else {
                let interval = 24 + (pack % 5)*3
                if session.ticks % interval == 0 {
                    let notes = [0,7,3,10,7,5,3,2]
                    let degree = notes[(session.ticks/interval)%notes.count]
                    audio?.play(ArcadeTone(110*pow(2,Double(degree + pack%7)/12),0.16,0.07,pack%4))
                }
                if session.game.score != savedScore || input.pressed.contains(.action) {
                    audio?.play(ArcadeTone(300+Double(pack*12),0.08,0.16,2))
                }
            }
            savedScore = session.game.score
            if previousOutcome != session.game.outcome {
                previousOutcome = session.game.outcome; persist()
                audio?.play(ArcadeTone(previousOutcome == .won ? 660:160,0.42,0.24,1)); break
            }
        }
        needsDisplay = true
    }
    override func layout() { super.layout(); metal?.frame = playRect }
    private func confirm() {
        if session.paused { session.togglePause() }
        else if session.game.outcome == .won { restart(min(3,session.level+1)) }
        else if session.game.outcome == .lost || session.game.outcome == .draw { restart() }
        needsDisplay = true
    }
    private func hit(_ key: Button) { if held.insert(key).inserted { edges.insert(key) } }
    private static let keys: [UInt16:Button] = [123:.left,124:.right,126:.up,125:.down,49:.action,6:.action,7:.alt,0:.p2Left,2:.p2Right,13:.p2Up,1:.p2Down,3:.p2Action,5:.p2Alt]
    override func keyDown(with event:NSEvent) {
        guard !event.isARepeat else { return }
        switch event.keyCode {
        case 53,35: if !titleScreen { session.togglePause(); needsDisplay = true }; return
        case 96:
            if let data = session.saveData() { db?.setSetting(data.base64EncodedString(),forKey:"arcade.save."+session.cartridge.id); feedback = "已存档" }
            needsDisplay = true; return
        case 101:
            if let value = db?.setting(forKey:"arcade.save."+session.cartridge.id), let data = Data(base64Encoded:value), session.restore(data) { begin(); feedback = "已读档" }
            else { feedback = "暂无可恢复的存档" }
            needsDisplay = true; return
        case 15: restart(); return
        case 18,19,20: restart([18:1,19:2,20:3][Int(event.keyCode)]); return
        case 36: if titleScreen { begin() } else if session.game.outcome == .won { restart(min(3,session.level+1)) } else if session.game.outcome == .lost || session.game.outcome == .draw { restart() } else if session.paused { session.togglePause() }; needsDisplay = true; return
        default: break
        }
        if let key = Self.keys[event.keyCode] { if titleScreen { begin() } else if key == .action && (session.paused || session.game.outcome != .playing) { confirm(); return }; keyCodes.insert(event.keyCode); hit(key) } else { super.keyDown(with:event) }
    }
    override func keyUp(with event:NSEvent) {
        keyCodes.remove(event.keyCode)
        if let key = Self.keys[event.keyCode], !keyCodes.contains(where:{ Self.keys[$0] == key }) { held.remove(key) }
    }
    private func locate(_ event:NSEvent) {
        let p = convert(event.locationInWindow,from:nil), rect = playRect
        mouse = CGPoint(x:(p.x-rect.minX)*960/rect.width,y:(p.y-rect.minY)*540/rect.height)
    }
    override func mouseMoved(with event:NSEvent) { locate(event) }
    override func mouseDragged(with event:NSEvent) { locate(event) }
    override func rightMouseDragged(with event:NSEvent) { locate(event) }
    override func mouseDown(with event:NSEvent) { locate(event); if titleScreen { begin() }; hit(.click) }
    override func mouseUp(with event:NSEvent) { locate(event); held.remove(.click) }
    override func rightMouseDown(with event:NSEvent) { locate(event); hit(.secondary) }
    override func rightMouseUp(with event:NSEvent) { locate(event); held.remove(.secondary) }
    override func draw(_ dirtyRect:NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        NSColor(calibratedWhite:0.055,alpha:1).setFill(); bounds.fill()
        let rect = playRect
        ctx.saveGState(); ctx.translateBy(x:rect.minX,y:rect.minY); ctx.scaleBy(x:rect.width/960,y:rect.height/540)
        ctx.clip(to:CGRect(x:0,y:0,width:960,height:540))
        let c = Canvas(ctx)
        let playing = !titleScreen && !session.paused && session.game.outcome == .playing
        var presented = false
        if let metal {
            metal.isHidden = !playing
            if playing { presented = metal.present(game:session.game); metal.isHidden = !presented }
        }
        if !presented { session.game.draw(c) }
        if titleScreen || session.paused || session.game.outcome != .playing {
            let headline = titleScreen ? session.cartridge.title : session.paused ? "已暂停" : session.game.outcome == .won ? "过关！" : session.game.outcome == .draw ? "和局 · 重新对弈" : "挑战结束"
            c.rect(0,0,960,540,0x071323,0.75)
            c.text(headline,70,164,46,0xFFF3D6)
            c.text(titleScreen ? session.cartridge.english : "得分  \(session.game.score)     本机最高  \(best)",72,228,21,0x8FE1CF)
            c.text(titleScreen ? "回车开始   ·   1 / 2 / 3 选关" : "回车继续   ·   R 重开   ·   1 / 2 / 3 选关",72,309,19,0xFFFFFF)
        }
        ctx.restoreGState()
        let p = NSMutableParagraphStyle(); p.lineBreakMode = .byTruncatingTail
        let y = bounds.height - 64
        let attributes: [NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:13,weight:.medium),.foregroundColor:NSColor.white,.paragraphStyle:p]
        ("关卡 \(session.level)     得分 \(session.game.score)     最高 \(best)      ·      "+session.cartridge.instructions as NSString)
            .draw(in:CGRect(x:15,y:y+5,width:bounds.width-30,height:29),withAttributes:attributes)
        ("方向键 · Z / 空格 · X     双人 WASD · F / G      P 暂停     R 重开     1–3 选关     F5 存档 / F9 读档    \(feedback)" as NSString)
            .draw(in:CGRect(x:15,y:y+35,width:bounds.width-30,height:23),withAttributes:[.font:NSFont.systemFont(ofSize:12),.foregroundColor:NSColor.lightGray])
    }
}
