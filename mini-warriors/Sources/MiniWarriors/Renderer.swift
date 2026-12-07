import AppKit
import MetalKit
import simd

struct Stamp {
  var rect: SIMD4<Float>, uv: SIMD4<Float>, tint: SIMD4<Float>, transform: SIMD4<Float>
  init(
    _ x: Float, _ y: Float, _ w: Float, _ h: Float, _ tile: Int = -1, angle: Float = 0,
    alpha: Float = 1, mirror: Bool = false, tint: SIMD3<Float> = SIMD3(repeating: 1)
  ) {
    rect = SIMD4(x, y, w, h)
    if tile < 0 {
      uv = SIMD4(0, 0, 1, 1)
    } else {
      let pad: Float = 0.00025
      let sz: Float = 1 / 16
      uv = SIMD4(
        Float(tile % 16) * sz + pad, Float(tile / 16) * sz + pad, sz - 2 * pad, sz - 2 * pad)
    }
    self.tint = SIMD4(tint.x, tint.y, tint.z, alpha)
    transform = SIMD4(cos(angle), sin(angle), mirror ? 1 : 0, 0)
  }
}
final class LegionRenderer {
  let device: MTLDevice, queue: MTLCommandQueue, pipe: MTLRenderPipelineState,
    loader: MTKTextureLoader, atlas: MTLTexture, field: MTLTexture
  let scenes: Scenes
  var hits = [(Box, String)](), cache: MTLTexture?, lastRevision = -1, lastPage: Page?,
    hadSpell = false
  var sprites = [Stamp](), numbers = [Stamp](), order = [Int](), buffers = [MTLBuffer](),
    bufferIndex = 0
  private let slots = DispatchSemaphore(value: 3)
  static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct Stamp {float4 rect;float4 uv;float4 tint;float4 transform;};
    struct Out {float4 pos [[position]];float2 uv;float4 tint;};
    vertex Out legionVertex(uint v [[vertex_id]],uint id [[instance_id]],const device Stamp* list [[buffer(0)]]) {
        float2 corners[6]={float2(0,0),float2(1,0),float2(0,1),float2(0,1),float2(1,0),float2(1,1)};
        Stamp s=list[id];float2 t=corners[v];float2 p=(t-0.5)*s.rect.zw;
        float2 xy=s.rect.xy+float2(p.x*s.transform.x-p.y*s.transform.y,p.x*s.transform.y+p.y*s.transform.x);
        Out o;o.pos=float4(xy.x/600.-1.,1.-xy.y/380.,0,1);
        if(s.transform.z>0.5)t.x=1.-t.x;
        o.uv=s.uv.xy+t*s.uv.zw;o.tint=s.tint;return o;
    }
    fragment float4 paint(Out i [[stage_in]],texture2d<float> image [[texture(0)]]) {
        constexpr sampler sample(coord::normalized,filter::linear,address::clamp_to_edge);
        float4 c=image.sample(sample,i.uv);return float4(c.rgb*i.tint.rgb*i.tint.a,c.a*i.tint.a);
    }
    """
  init(_ scenes: Scenes) throws {
    guard let d = MTLCreateSystemDefaultDevice(), let q = d.makeCommandQueue() else {
      throw GameError.message("无法建立 Metal 指令队列")
    }
    device = d
    queue = q
    self.scenes = scenes
    loader = MTKTextureLoader(device: d)
    let options: [MTKTextureLoader.Option: Any] = [
      .SRGB: false, .origin: MTKTextureLoader.Origin.topLeft.rawValue,
    ]
    atlas = try loader.newTexture(cgImage: Images.atlas, options: options)
    field = try loader.newTexture(cgImage: Images.field, options: options)
    let lib = try d.makeLibrary(source: Self.shader, options: nil)
    let desc = MTLRenderPipelineDescriptor()
    desc.vertexFunction = lib.makeFunction(name: "legionVertex")
    desc.fragmentFunction = lib.makeFunction(name: "paint")
    let a = desc.colorAttachments[0]!
    a.pixelFormat = .bgra8Unorm
    a.isBlendingEnabled = true
    a.sourceRGBBlendFactor = .one
    a.destinationRGBBlendFactor = .oneMinusSourceAlpha
    a.sourceAlphaBlendFactor = .one
    a.destinationAlphaBlendFactor = .oneMinusSourceAlpha
    pipe = try d.makeRenderPipelineState(descriptor: desc)
    for _ in 0..<3 {
      guard
        let buffer = d.makeBuffer(
          length: 16384 * MemoryLayout<Stamp>.stride, options: .storageModeShared)
      else { throw GameError.message("Metal 缓冲区不足") }
      buffers.append(buffer)
    }
    sprites.reserveCapacity(9000)
  }
  func digits(
    _ value: Int, _ x: Float, _ y: Float, size: Float, tint: SIMD3<Float> = SIMD3(repeating: 1),
    alpha: Float = 1, into dest: inout [Stamp]
  ) {
    var value = max(0, value)
    var place = 0
    repeat {
      dest.append(
        Stamp(
          x - Float(place) * size * 0.54, y, size, size, 185 + value % 10, alpha: alpha, tint: tint)
      )
      place += 1
      value /= 10
    } while value > 0
  }
  func layers(_ b: Battle) {
    sprites.removeAll(keepingCapacity: true)
    numbers.removeAll(keepingCapacity: true)
    if order.count != b.fighters.count { order = Array(b.fighters.indices) }
    if b.tick % 5 == 0 || b.tick <= 2 { order.sort { b.fighters[$0].pos.y < b.fighters[$1].pos.y } }
    for i in order {
      let u = b.fighters[i]
      guard u.hp > 0 else { continue }
      let phase = (Int(b.time * (u.swing > 0 ? 13 : 6)) + i) % 4
      let front = u.team == 1
      let tile =
        u.leader ? 80 + 48 * u.team + u.champion : u.team * 40 + u.corps.rawValue * 4 + phase
      let s: Float = u.leader ? 40 : u.corps.mounted ? 26 : 23
      let bob: Float = u.leader ? sin(b.time * 7 + Float(i)) * 1.1 : 0
      if u.leader {
        sprites.append(
          Stamp(
            u.pos.x - 8, u.pos.y - 13, 28, 36, 183, mirror: front,
            tint: front ? SIMD3(1, 0.55, 0.42) : SIMD3(0.6, 0.92, 1)))
      }
      sprites.append(
        Stamp(
          u.pos.x, u.pos.y + bob - s * 0.21, s, s, tile,
          angle: u.swing > 0 ? (front ? -0.09 : 0.09) : 0, mirror: front))
      if u.leader && u.hp < u.maxHP {
        sprites.append(Stamp(u.pos.x, u.pos.y - 29, 21, 2.5, 195, tint: SIMD3(0.25, 0.2, 0.15)))
        sprites.append(
          Stamp(
            u.pos.x - 10 * (1 - u.hp / u.maxHP), u.pos.y - 29, 21 * u.hp / u.maxHP, 2.5, 195,
            tint: SIMD3(0.62, 0.92, 0.42)))
      }
    }
    for e in b.effects {
      let t = e.age / e.life
      let alpha = min(1, (1 - t) * 3)
      let d = e.to - e.from
      var pos = e.from + d * t
      switch e.kind {
      case .arrow:
        let arch: Float = min(68, simd_length(d) * 0.26 + 9)
        pos.y -= 4 * arch * t * (1 - t)
        sprites.append(
          Stamp(
            pos.x, pos.y, 28, 16, 176, angle: atan2(d.y - 4 * arch * (1 - 2 * t), d.x), alpha: alpha
          ))
      case .meteor:
        if t < 0.72 {
          pos = e.from + d * t / 0.72
          let flare: Float = 44 + abs(sin(e.to.x)) * 18
          sprites.append(Stamp(pos.x - 9, pos.y + 9, flare, flare, 198, alpha: 0.72))
          sprites.append(
            Stamp(
              pos.x, pos.y, flare * 1.23, flare * 1.23, 178, angle: sin(e.to.x) * 0.17, alpha: alpha
            ))
          for k in 1...3 {
            let drift = Float(k) * 7
            sprites.append(
              Stamp(pos.x + drift + sin(e.to.y + drift) * 4, pos.y - drift, 5, 7, 199, alpha: 0.62))
          }
        } else {
          let k = (t - 0.72) / 0.28
          sprites.append(Stamp(e.to.x, e.to.y, 38 + 91 * k, 24 + 51 * k, 198, alpha: alpha))
          sprites.append(
            Stamp(e.to.x, e.to.y, 24 + 66 * k, 24 + 66 * k, 199, angle: k * 0.4, alpha: alpha))
          sprites.append(
            Stamp(
              e.to.x, e.to.y, 28 + 80 * k, 19 + 48 * k, 181, alpha: alpha,
              tint: SIMD3(1, 0.65, 0.31)))
        }
      case .shot, .magic:
        sprites.append(
          Stamp(
            pos.x, pos.y, e.kind == .shot ? 28 : 15, e.kind == .shot ? 9 : 15,
            e.kind == .shot ? 177 : 196, angle: atan2(d.y, d.x), alpha: alpha))
      case .number:
        digits(e.value, e.to.x, e.to.y - 18 - t * 22, size: 16, alpha: alpha, into: &sprites)
      case .ring, .ward, .ice, .banner:
        let size: Float = (e.kind == .ring ? 48 : 92) * (0.3 + t)
        sprites.append(
          Stamp(
            e.to.x, e.to.y, size, size, e.kind == .ice ? 180 : e.kind == .ring ? 179 : 181,
            alpha: alpha))
      case .charge, .cut:
        sprites.append(
          Stamp(
            pos.x, pos.y, 30, 23, e.kind == .cut ? 182 : 197, angle: atan2(d.y, d.x), alpha: alpha))
      }
    }
    func bar(_ x: Float, _ y: Float, _ w: Float, _ amount: Float, _ tint: SIMD3<Float>) {
      numbers.append(Stamp(x + w * 0.5, y, w, 7, 195, tint: SIMD3(0.24, 0.27, 0.25)))
      numbers.append(Stamp(x + w * amount * 0.5, y, w * amount, 7, 195, tint: tint))
    }
    bar(22, 73, 421, Float(b.living[0]) / Float(max(1, b.initial[0])), SIMD3(0.36, 0.77, 0.88))
    bar(757, 73, 421, Float(b.living[1]) / Float(max(1, b.initial[1])), SIMD3(0.90, 0.42, 0.32))
    bar(20, 731, 126, b.morale / 100, SIMD3(0.91, 0.73, 0.45))
    digits(b.living[0], 421, 45, size: 25, into: &numbers)
    digits(b.living[1], 810, 45, size: 25, into: &numbers)
    digits(Int(b.time), 612, 56, size: 29, into: &numbers)
    digits(Int(b.morale), 140, 702, size: 20, into: &numbers)
  }
  func target(width: Int, height: Int) throws -> MTLTexture {
    let d = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
    d.usage = [.renderTarget, .shaderRead]
    d.storageMode = .shared
    guard let t = device.makeTexture(descriptor: d) else { throw GameError.message("离屏纹理分配失败") }
    return t
  }
  @discardableResult func render(
    to tex: MTLTexture, drawable: CAMetalDrawable? = nil, wait: Bool = false
  ) throws -> MTLCommandBuffer {
    let g = scenes.game
    let page = g.page
    let battle = page == .battle ? g.battle : nil
    let spell = (battle?.spellUntil ?? 0) > (battle?.time ?? 0)
    if cache == nil || lastRevision != g.revision || lastPage != page || spell != hadSpell {
      let art = scenes.frame(page)
      hits = art.hits
      cache = try loader.newTexture(
        cgImage: art.image,
        options: [.SRGB: false, .origin: MTKTextureLoader.Origin.topLeft.rawValue])
      lastRevision = g.revision
      lastPage = page
      hadSpell = spell
    }
    if let battle { layers(battle) }
    slots.wait()
    let buf = buffers[bufferIndex]
    bufferIndex = (bufferIndex + 1) % 3
    guard let cmd = queue.makeCommandBuffer() else {
      slots.signal()
      throw GameError.message("无法提交画面")
    }
    let rp = MTLRenderPassDescriptor()
    let a = rp.colorAttachments[0]!
    a.texture = tex
    a.loadAction = .clear
    a.storeAction = .store
    a.clearColor = MTLClearColorMake(0.05, 0.09, 0.10, 1)
    guard let enc = cmd.makeRenderCommandEncoder(descriptor: rp) else {
      slots.signal()
      throw GameError.message("无法编码画面")
    }
    let ratio = min(Double(tex.width) / 1200, Double(tex.height) / 760)
    let w = 1200 * ratio
    let h = 760 * ratio
    enc.setViewport(
      MTLViewport(
        originX: (Double(tex.width) - w) / 2, originY: (Double(tex.height) - h) / 2, width: w,
        height: h, znear: 0, zfar: 1))
    enc.setRenderPipelineState(pipe)
    var offset = 0
    func draw(_ texture: MTLTexture, _ batch: [Stamp]) {
      guard !batch.isEmpty else { return }
      let size = batch.count * MemoryLayout<Stamp>.stride
      precondition(offset + size <= buf.length)
      batch.withUnsafeBytes {
        if let p = $0.baseAddress {
          buf.contents().advanced(by: offset).copyMemory(from: p, byteCount: size)
        }
      }
      enc.setVertexBuffer(buf, offset: offset, index: 0)
      enc.setFragmentTexture(texture, index: 0)
      enc.drawPrimitives(
        type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: batch.count)
      offset += size
    }
    if let battle {
      let tones: [SIMD3<Float>] = [
        SIMD3(1, 1, 1), SIMD3(0.85, 0.98, 0.88), SIMD3(0.89, 0.85, 0.99), SIMD3(1, 0.82, 0.70),
        SIMD3(0.80, 0.94, 1), SIMD3(0.92, 0.73, 0.72),
      ]
      draw(
        field,
        [Stamp(600, 380, 1200, 760, tint: battle.region.map { tones[$0] } ?? SIMD3(repeating: 1))])
      draw(atlas, sprites)
    }
    draw(cache!, [Stamp(600, 380, 1200, 760)])
    if battle != nil { draw(atlas, numbers) }
    enc.endEncoding()
    if let drawable { cmd.present(drawable) }
    let semaphore = slots
    cmd.addCompletedHandler { _ in semaphore.signal() }
    cmd.commit()
    if wait {
      cmd.waitUntilCompleted()
      if let err = cmd.error { throw err }
    }
    return cmd
  }
  func capture(scale: Int) throws -> CGImage {
    let w = 1200 * scale
    let h = 760 * scale
    let t = try target(width: w, height: h)
    try render(to: t, wait: true)
    var data = Data(count: w * h * 4)
    data.withUnsafeMutableBytes {
      t.getBytes(
        $0.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
    }
    let info = CGBitmapInfo(
      rawValue: CGBitmapInfo.byteOrder32Little.rawValue
        | CGImageAlphaInfo.premultipliedFirst.rawValue)
    guard let provider = CGDataProvider(data: data as CFData),
      let img = CGImage(
        width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info, provider: provider,
        decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    else { throw GameError.message("读回画面失败") }
    return img
  }
}
