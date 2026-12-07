import AVFoundation
import Foundation

final class Synth: @unchecked Sendable {
  private let lock = NSLock()
  private var pending = 0, war = false, renderingBattle = false
  private var sample = 0, noise: UInt32 = 71873, reed = 0.0, harp = 0.0, drone = 0.0
  private var tone = 220.0, pluck = 330.0, beat = 0, step = 0
  private var strength = [Double](repeating: 0, count: 5), last = [Int](repeating: -48000, count: 5)
  private let melody = [
    62, 65, 67, 69, 67, 65, 62, 60, 57, 60, 62, 65, 67, 69, 72, 74, 72, 69, 67, 65, 62, 60, 62, 57,
  ]
  func command(_ bits: Int, war: Bool) {
    lock.lock()
    pending |= bits
    self.war = war
    lock.unlock()
  }
  func render(_ out: UnsafeMutablePointer<Float>, count: Int) {
    var bits = 0
    var battle = renderingBattle
    if lock.try() {
      bits = pending
      pending = 0
      battle = war
      renderingBattle = war
      lock.unlock()
    }
    for i in 0..<5 where bits & (1 << i) != 0 && sample - last[i] > 3500 {
      strength[i] = 1
      last[i] = sample
    }
    let length = battle ? 8200 : 10300
    for i in 0..<count {
      if beat == 0 {
        tone = 440 * pow(2, Double(melody[step % melody.count] - 69) / 12)
        pluck = 440 * pow(2, Double([50, 57, 62, 65, 57, 60][step % 6] - 69) / 12)
      }
      let env = Double(beat) / Double(length)
      let tau = 2 * Double.pi
      reed += tone / 48000
      reed -= floor(reed)
      harp += pluck / 48000
      harp -= floor(harp)
      drone += 73.416 / 48000
      drone -= floor(drone)
      noise = noise &* 1_664_525 &+ 1_013_904_223
      let hiss = Double(noise >> 9) / 4_194_304 - 1
      let pipe =
        (sin(tau * reed) + 0.28 * sin(2 * tau * reed) + 0.12 * sin(3 * tau * reed))
        * min(1, env * 13) * min(1, (1 - env) * 7)
      let lute = (sin(tau * harp) + 0.20 * sin(3 * tau * harp)) * exp(-5 * env)
      let drum =
        (step % 3 == 0 ? 1.0 : 0.34) * exp(-env * 15)
        * sin(2 * Double.pi * (Double(beat) / 48000 * 58 + 0.22 * (1 - exp(-env * 18))))
      let hornEnvelope =
        battle && (step % 12 < 3) ? sin(Double(step % 3) * Double.pi / 3 + env * Double.pi / 3) : 0
      let horn =
        hornEnvelope
        * (sin(tau * drone * 2) + 0.42 * sin(tau * drone * 4) + 0.14 * sin(tau * drone * 6)) * 0.07
      var v =
        horn + pipe * 0.075 + lute * 0.055 + sin(tau * drone) * 0.035 + drum
        * (battle ? 0.18 : 0.09)
      if strength[0] > 0.001 {
        v += strength[0] * (hiss * 0.13 + 0.09 * sin(Double(sample) * 0.75))
        strength[0] *= 0.9989
      }
      if strength[1] > 0.001 {
        v += strength[1] * 0.16 * sin(Double(sample) * 0.011) * max(0, sin(Double(sample) * 0.0009))
        strength[1] *= 0.99983
      }
      if strength[2] > 0.001 {
        v += strength[2] * 0.10 * (hiss + 0.4 * sin(Double(sample) * 0.41))
        strength[2] *= 0.99963
      }
      if strength[3] > 0.001 {
        v += strength[3] * (hiss * 0.12 + 0.27 * sin(Double(sample) * 0.008))
        strength[3] *= 0.99988
      }
      if strength[4] > 0.001 {
        v += strength[4] * 0.10 * (sin(Double(sample) * 0.086) + 0.45 * sin(Double(sample) * 0.13))
        strength[4] *= 0.99986
      }
      out[i] = Float(max(-0.90, min(0.90, v)))
      sample += 1
      beat += 1
      if beat >= length {
        beat = 0
        step = (step + 1) % melody.count
      }
    }
  }
}
final class Score {
  let engine = AVAudioEngine(), synth = Synth(),
    format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!
  let source: AVAudioSourceNode
  private(set) var audible = false
  init() {
    let kernel = synth
    let f = format
    source = AVAudioSourceNode(format: f) { _, _, count, list in
      let buffers = UnsafeMutableAudioBufferListPointer(list)
      guard let ptr = buffers[0].mData?.assumingMemoryBound(to: Float.self) else { return -1 }
      kernel.render(ptr, count: Int(count))
      return noErr
    }
    engine.attach(source)
    engine.connect(source, to: engine.mainMixerNode, format: format)
  }
  func toggle() throws {
    if audible {
      engine.pause()
      audible = false
    } else {
      engine.prepare()
      try engine.start()
      audible = true
    }
  }
  func offlineAudit() throws -> String {
    try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 1024)
    try engine.start()
    defer {
      engine.stop()
      engine.disableManualRenderingMode()
    }
    let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 1024)!
    var energy = 0.0
    var peak: Float = 0
    for k in 0..<52 {
      if k % 9 == 0 { synth.command(1 << ((k / 9) % 5), war: true) }
      guard try engine.renderOffline(1024, to: buffer) == .success,
        let samples = buffer.floatChannelData?[0]
      else { throw GameError.message("离线音频渲染失败") }
      for i in 0..<Int(buffer.frameLength) {
        peak = max(peak, abs(samples[i]))
        energy += Double(samples[i] * samples[i])
      }
    }
    guard energy > 1, peak < 1, engine.isInManualRenderingMode else {
      throw GameError.message("DSP 信号异常")
    }
    return String(
      format: "offline-only 48 kHz · 53248 samples · RMS %.4f · peak %.4f", sqrt(energy / 53248),
      peak)
  }
}
