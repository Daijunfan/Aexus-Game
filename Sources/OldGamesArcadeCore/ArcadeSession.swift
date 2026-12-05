import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

public struct ArcadeTone: Sendable {
    public let frequency, duration, volume: Double
    public let voice: Int
    public init(_ frequency: Double, _ duration: Double, _ volume: Double = 0.22, _ voice: Int = 0) {
        self.frequency = frequency; self.duration = duration; self.volume = volume; self.voice = voice
    }
}
public protocol ArcadeAudioSource: AnyObject {
    func drainAudioEvents() -> [ArcadeTone]
}
public final class ArcadeSession {
    public let cartridge: Cartridge
    public private(set) var level: Int
    public private(set) var game: any ArcadeGame
    public private(set) var paused = false
    public private(set) var closed = false
    public private(set) var ticks = 0
    private struct Run: Codable { var count: Int; let input: InputFrame }
    private struct Save: Codable { let id: String; let level: Int; let runs: [Run]; let state: String }
    private let recording: Bool
    private var history = [Run]()
    public init(_ cartridge: Cartridge, level: Int = 1, recording: Bool = false) {
        self.recording = recording
        self.cartridge = cartridge; self.level = max(1, level)
        game = cartridge.make(self.level)
    }
    public func step(_ input: InputFrame) {
        guard !closed, !paused, game.outcome == .playing else { return }
        if recording {
            if let last = history.indices.last, history[last].input == input { history[last].count += 1 }
            else { history.append(Run(count:1,input:input)) }
        }
        game.step(input); ticks += 1
    }
    public func togglePause() { if !closed { paused.toggle() } }
    public func restart(level newLevel: Int? = nil) {
        guard !closed else { return }
        history.removeAll(keepingCapacity:true)
        level = max(1, newLevel ?? level); game = cartridge.make(level); ticks = 0; paused = false
    }
    public func saveData() -> Data? {
        guard recording, !closed else { return nil }
        return try? JSONEncoder().encode(Save(id:cartridge.id,level:level,runs:history,state:game.stateKey))
    }
    @discardableResult public func restore(_ data: Data) -> Bool {
        guard !closed, let save = try? JSONDecoder().decode(Save.self,from:data), save.id == cartridge.id,
              (1...3).contains(save.level) else { return false }
        let restored = cartridge.make(save.level)
        var elapsed = 0
        for run in save.runs {
            guard run.count > 0,run.count <= Int.max-elapsed else { return false }
            for _ in 0..<run.count {
                guard restored.outcome == .playing else { return false }
                restored.step(run.input)
                if let source = restored as? any ArcadeAudioSource { _ = source.drainAudioEvents() }
            }
            elapsed += run.count
        }
        guard restored.stateKey == save.state else { return false }
        game = restored; level = save.level; ticks = elapsed; history = save.runs; paused = false
        return true
    }
    public func close() { closed = true }
}
public enum ArcadeImage {
    public static func render(_ game: any ArcadeGame, width: Int = 960, height: Int = 540) -> CGImage? {
        guard width > 0, height > 0, width <= 7680, height <= 4320,
              let ctx = CGContext(data: nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                                  space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.translateBy(x:0,y:CGFloat(height))
        ctx.scaleBy(x:CGFloat(width)/960,y:-CGFloat(height)/540)
        game.draw(Canvas(ctx)); return ctx.makeImage()
    }
    public static func preview(_ cartridge: Cartridge, tick: Int, level: Int = 1, width: Int, height: Int) -> CGImage? {
        let session = ArcadeSession(cartridge,level:level)
        for i in 0..<max(0,tick) { session.step(cartridge.demo(i)) }
        return render(session.game,width:width,height:height)
    }
    public static func save(_ image: CGImage, url: URL) -> Bool {
        guard let dst = CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil) else { return false }
        CGImageDestinationAddImage(dst,image,nil); return CGImageDestinationFinalize(dst)
    }
}

public struct PlaytestReport: Codable, Sendable {
    public var id: String
    public var issues: [String]
    public var inputDivergence: Bool
    public var renderedChanges: Int
    public var frames: Int
    public init(id: String, issues: [String], inputDivergence: Bool, renderedChanges: Int, frames: Int) {
        self.id=id; self.issues=issues; self.inputDivergence=inputDivergence; self.renderedChanges=renderedChanges; self.frames=frames
    }
    public var passed: Bool { issues.isEmpty }
}
public enum ArcadePlaytest {
    public static func run(_ item: Cartridge) -> PlaytestReport {
        let active = ArcadeSession(item,recording:true), idle = ArcadeSession(item)
        var issues = [String](), changed = 0, diverged = false
        var hasInput = false, visualChange = false
        func pixels(_ s: ArcadeSession) -> Data? {
            guard let image = ArcadeImage.render(s.game,width:320,height:180), let data = image.dataProvider?.data else { return nil }
            return data as Data
        }
        let first = pixels(active)
        if let first {
            let colors = first.withUnsafeBytes { ptr in Set(ptr.bindMemory(to: UInt32.self)) }
            if colors.count < 4 { issues.append("blank first frame") }
        } else { issues.append("cannot render first frame") }
        if [item.id,item.title,item.english,item.category,item.instructions].contains(where: { $0.isEmpty }) { issues.append("missing metadata") }
        if active.game.outcome != .playing { issues.append("starts in terminal state") }
        let initial = active.game.stateKey
        var last = first
        for i in 0..<120 {
            let input = item.demo(i); hasInput = hasInput || input != InputFrame()
            active.step(input); idle.step(InputFrame())
            let firstDivergence = !diverged && active.game.stateKey != idle.game.stateKey
            diverged = diverged || firstDivergence
            if let next = pixels(active) {
                if last != next { changed += 1 }; last = next
                if firstDivergence || (!visualChange && i % 12 == 11) {
                    if let control = pixels(idle) { visualChange = visualChange || next != control }
                    else { issues.append("idle render failed") }
                }
            } else { issues.append("render at tick \(i) failed") }
        }
        if !hasInput || !diverged { issues.append("no input-driven rule change") }
        if !visualChange || changed == 0 { issues.append("no input-driven picture change") }
        let played = active.ticks
        if played != 120 { issues.append("demo reached terminal state after \(played) ticks") }
        let reloaded = ArcadeSession(item)
        if let data = active.saveData() {
            if !reloaded.restore(data) || reloaded.game.stateKey != active.game.stateKey { issues.append("save replay differs") }
        } else { issues.append("save serialization failed") }
        active.togglePause()
        let before = active.game.stateKey, beforeTicks = active.ticks
        active.step(item.demo(0))
        if !active.paused || before != active.game.stateKey || active.ticks != beforeTicks { issues.append("pause advanced simulation") }
        active.restart()
        if active.paused || active.ticks != 0 || active.game.stateKey != initial || active.game.outcome != .playing { issues.append("restart failed to restore initial rules") }
        active.restart(level: 2)
        if active.level != 2 || pixels(active) == nil { issues.append("level selection failed") }
        active.restart(level:3)
        if active.level != 3 || pixels(active) == nil { issues.append("third challenge failed to render") }
        active.close(); active.step(item.demo(1))
        if !active.closed || active.ticks != 0 { issues.append("exit failed") }
        return PlaytestReport(id:item.id,issues:issues,inputDivergence:diverged,renderedChanges:changed,frames:played)
    }
}
