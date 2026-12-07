import AVFoundation
import Foundation

enum Cue: Int, CaseIterable {
  case hammer, thunder, arrow, undead, level, frost, fire, heal, horn, shot
}
private struct Voice {
  var kind = Cue.hammer, age = 1.0, pan = 0.0
  var active = false
}
// Game commands cross into the audio callback at buffer boundaries.
private final class Synth: @unchecked Sendable {
  let sampleRate = 44100.0
  private let lock = NSLock()
  private var inbox = Array(repeating: Cue.hammer, count: 32), read = 0, write = 0
  private var pendingRealm = 0, realm = 0
  private var voices = Array(repeating: Voice(), count: 14), voice = 0
  private var sample = 0, random: UInt32 = 41, rumble = 0.0
  var music = true  // Set before starting the graph in offline checks.
  func send(_ cue: Cue) {
    lock.lock()
    defer { lock.unlock() }
    if (write + 1) % 32 != read {
      inbox[write] = cue
      write = (write + 1) % 32
    }
  }
  func theme(_ index: Int) {
    lock.lock()
    pendingRealm = index
    lock.unlock()
  }
  func render(_ n: Int, _ list: UnsafeMutablePointer<AudioBufferList>) {
    if lock.try() {
      while read != write {
        voices[voice] = Voice(
          kind: inbox[read], age: 0, pan: Double(voice % 5 - 2) * 0.15, active: true)
        voice = (voice + 1) % voices.count
        read = (read + 1) % 32
      }
      realm = pendingRealm
      lock.unlock()
    }
    let buffers = UnsafeMutableAudioBufferListPointer(list)
    let left = buffers[0].mData!.assumingMemoryBound(to: Float.self)
    let right = buffers.count > 1 ? buffers[1].mData!.assumingMemoryBound(to: Float.self) : left
    let roots = [73.416, 65.406, 82.407, 69.296, 61.735, 77.782]
    let notes = [0, 7, 12, 10, 7, 3, 5, 0, 0, 3, 7, 12, 10, 7, 5, 3]
    let beatSamples = Int(sampleRate * (0.44 + Double(realm) * 0.012))
    for frame in 0..<n {
      random = 1_664_525 &* random &+ 1_013_904_223
      let noise = Double(random) / Double(UInt32.max) * 2 - 1
      rumble = rumble * 0.94 + noise * 0.06
      let t = Double(sample) / sampleRate
      let beat = sample / beatSamples
      let b = Double(sample % beatSamples) / sampleRate
      let tau = Double.pi * 2
      let root = roots[realm]
      var a = 0.0
      if music {
        // Frame drum with falling pitch, skin slap, a sustained fifth and antiphonal lyre.
        let accent = beat % 4 == 0 ? 1.0 : (beat % 2 == 0 ? 0.69 : 0.36)
        let drum =
          sin(tau * (49 * b + 2.7 * (1 - exp(-19 * b)))) * exp(-12 * b) * 0.26 + noise
          * exp(-48 * b) * 0.10
        let hz = root * pow(2, Double(notes[(beat / 2) % 16]) / 12)
        let p = Double(sample % (beatSamples * 2)) / sampleRate
        let pluck =
          (sin(tau * hz * 2 * p) + 0.27 * sin(tau * hz * 4 * p)) * min(1, p * 75) * exp(-3.4 * p)
        a =
          accent * drum + 0.10 * pluck + (sin(tau * root * t) + 0.47 * sin(tau * root * 1.5 * t))
          * 0.033
        a *= min(1, t * 2)
      }
      var l = a
      var r = a
      for j in voices.indices where voices[j].active {
        let s = voices[j].age
        var v: Double
        switch voices[j].kind {
        case .hammer:
          v = (sin(tau * (62 * s + 1.7 * (1 - exp(-45 * s)))) * 0.5 + noise * 0.24) * exp(-13 * s)
        case .thunder:
          v =
            (rumble * 1.8 + sin(tau * 42 * s) * 0.19) * (0.72 + 0.28 * cos(s * 38)) * exp(-3.8 * s)
        case .arrow: v = (noise * 0.21 + sin(tau * (1950 * s - 920 * s * s)) * 0.07) * exp(-21 * s)
        case .undead: v = (sin(tau * 72 * s + 3 * sin(tau * 27 * s)) + rumble) * 0.21 * exp(-7 * s)
        case .level, .heal, .horn:
          let k = min(3, Int(s * 8))
          let hz =
            voices[j].kind == .heal
            ? 392.0 * [1.5, 1.25, 1.125, 1][k]
            : (voices[j].kind == .horn ? 130.81 : 261.63) * [1, 1.25, 1.5, 2][k]
          v = (sin(tau * hz * s) + 0.2 * sin(tau * hz * 2 * s)) * 0.21 * exp(-4 * s)
        case .frost: v = (sin(tau * 1792 * s) + sin(tau * 2239 * s)) * 0.13 * exp(-8 * s)
        case .fire: v = (noise * 0.26 + rumble * 1.6) * exp(-7 * s)
        case .shot: v = (noise * 0.6 + sin(tau * 86 * s) * 0.18) * exp(-24 * s)
        }
        v *= min(1, s * 700)
        l += v * (1 - voices[j].pan)
        r += v * (1 + voices[j].pan)
        voices[j].age += 1 / sampleRate
        if voices[j].age > 1.2 { voices[j].active = false }
      }
      left[frame] = Float(tanh(l) * 0.54)
      right[frame] = Float(tanh(r) * 0.54)
      sample += 1
    }
  }
}
final class Sound {
  private let synth = Synth(), engine = AVAudioEngine()
  private let source: AVAudioSourceNode, format: AVAudioFormat
  init() {
    format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!
    let stream = synth
    source = AVAudioSourceNode(format: format) { _, _, frames, buffers in
      stream.render(Int(frames), buffers)
      return noErr
    }
    engine.attach(source)
    engine.connect(source, to: engine.mainMixerNode, format: format)
  }
  func play() throws { if !engine.isRunning { try engine.start() } }
  func stop() { engine.stop() }
  func cue(_ cue: Cue) { synth.send(cue) }
  func theme(_ realm: Int) { synth.theme(realm) }
  static func check() throws -> String {
    // Manual rendering is enabled before start; the engine never connects to hardware output.
    var peaks: [Float] = []
    for mode in -1..<Cue.allCases.count {
      let sound = Sound()
      sound.synth.music = mode < 0
      try sound.engine.enableManualRenderingMode(
        .offline, format: sound.format, maximumFrameCount: 512)
      try sound.play()
      if mode >= 0 { sound.cue(Cue(rawValue: mode)!) }
      let buf = AVAudioPCMBuffer(pcmFormat: sound.format, frameCapacity: 512)!
      var peak: Float = 0
      var energy = 0.0
      for _ in 0..<48 {
        guard try sound.engine.renderOffline(512, to: buf) == .success else {
          throw Failure("离线渲染失败")
        }
        let samples = buf.floatChannelData![0]
        for i in 0..<Int(buf.frameLength) {
          let v = samples[i]
          guard v.isFinite else { throw Failure("无效音频采样") }
          peak = max(peak, abs(v))
          energy += Double(v * v)
        }
      }
      sound.stop()
      guard peak > 0.015 && peak < 0.99 && energy > 0.1 else {
        throw Failure("音频峰值或能量不符 \(mode) \(peak)")
      }
      peaks.append(peak)
    }
    return
      "AVAudioEngine offline · music + \(peaks.count-1) cues · 270336 stereo frames · peak \(String(format:"%.3f",peaks.max()!))"
  }
}
struct Failure: Error, CustomStringConvertible {
  let description: String
  init(_ message: String) { description = message }
}
