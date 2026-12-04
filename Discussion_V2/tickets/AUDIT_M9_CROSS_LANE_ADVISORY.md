# Cross-Lane Critical Findings from M9 Read-Only Audit (Advisory for T01 / T06 / T07)

During initial full-repo read-only audit, M9 identified 3 high-impact root causes directly tied to user feedback ("UI 不还原、多处粗糙、往回走问题") that belong to sibling lanes:

1. **[T07 — `Sources/MarioApp/MetalPixelView.swift` lines 74–77] 0.5-Texel Shift Bug in Fragment Shader!**
   - Current shader computes `snapped = floor(texCoord) + clamp((fract(texCoord) - 0.5) / fw + 0.5, 0.0, 1.0);` and then samples `frameTex` using **`nearestSampler`** (`(snapped + 0.0001) / texSize`).
   - Because `snapped` reaches `floor(texCoord) + 1.0` as soon as `fract(texCoord) >= 0.5 + 0.5 * fw` (~`0.58` at 3x Retina), `nearestSampler` jumps to the **next texel `floor + 1` almost half a pixel early**! That formula is only valid with a `linear` sampler when centered at `+ 0.5` (`floor(texCoord) + 0.5` for texel centers), or for pure integer/crisp pixel scaling use `(floor(texCoord) + 0.5) / texSize` with `.nearest` (or proper bilinear band `(floor(texCoord - 0.5) + clamp(...) + 0.5) / texSize` with `.linear`). Fixing this eliminates uneven half-cropped top/left pixels and shimmering subpixel distortion!

2. **[T07 — `Sources/MarioApp/GameWindowAndMenu.swift` line 46] `ghostShadowEnabled` Defaults to `true`!**
   - `private var ghostShadowEnabled: Bool = true` causes a translucent cyan-tinted Ghost Mario (`alpha: 102, coolTint: true`) to automatically overlay gameplay on every stage replay, which does not exist in 1985 NES SMB and looks non-authentic unless explicitly toggled ON by the user in the menu (`ghostShadowEnabled: Bool = false` by default). Also `GameSimulation.makeDefaultPauseItems` (T01 line 3281) sets `"GHOST SHADOW"` default text.

3. **[T01 — `Sources/MarioCore/MarioPhysicsAndWorld.swift` lines 1900–1907] `.falling` Platforms Never Recover / Can Sink Off-Screen When Backtracking!**
   - When Mario steps onto a `.falling` platform (e.g., World 6-3 / 3-3 / 7-4) and jumps forward, then decides to walk **back left** with the new bidirectional camera, any `.falling` platform that sank too low stays sunk forever. Clamping `.falling` platforms or gently resetting them when off-screen (or keeping them recoverable unless fallen into the abyss) prevents backtracking softlocks on athletic stages.
