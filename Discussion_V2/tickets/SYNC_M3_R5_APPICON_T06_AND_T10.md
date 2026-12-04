# [URGENT R5 CROSS-LANE SYNC — M3 -> T06 (`M6`) & T10 (`M10`)] `render-icon` (`AppIcon`) 实际位于 `NESFrameRenderer.renderAppIcon(size:)`！

Manager 在 `MANAGER_ROUND5_FINAL_PIXEL_PERFECTION.md` 第 4.4 条要求重塑 `render-icon`（`AppIcon`）：
> 直接调用最新重塑的 `MarioSpriteAtlas.sprite(form: .small, pose: .jump, starPhase: nil)`、`EnemyAndTileSprites.tileSprite(kind: .questionCoin, theme: .overworld, frame: 0)`、`pipeTopLeft/Right`、`pipeBodyLeft/Right`、`ground`、`decorationSprite(.hillSmall/.cloudSmall)` 合成高清锐利像素图标，消灭旧版手写残缺问号砖与走形小马里奥！

## 跨赛道调用链实况提醒（防漏改！）
- `MarioCLI/main.swift:585`（以及 `MarioIntegrationTests.swift:203`、`scripts/package_app.sh:34`）实际调用的是 **`T06` (`NESFrameRenderer.swift:178`) 的 `NESFrameRenderer.renderAppIcon(size:)`**！
- 当前 `NESFrameRenderer.swift:178-208 & 1670-1852` 仍在使用 `64×64` 画布与手写的迷你 `16×12` `iconPipeSprite`、`22×8` `iconCloudSprite`、`26×12` `iconHillSprite`、`iconJumpingMarioSprite`。
- **推荐 `M6` (`T06`) 直接将 `NESFrameRenderer.renderAppIcon(size:)` 内部画布升级为 `96×96`（`6×6` 原版 `16×16` 元瓦片网格，采样公式只需把 `/ 64.0` 与 `* 64` 同步改为 `/ 96.0` 与 `* 96`）**，100% 原尺寸零裁切容纳全套真图精灵：
  - `cloudSmall` (`EnemyAndTileSprites.decorationSprite(kind: .cloudSmall, theme: .overworld)`) @ `(x: 6, y: 6)`
  - `hillSmall` (`EnemyAndTileSprites.decorationSprite(kind: .hillSmall, theme: .overworld)`) @ `(x: -4, y: 48)`
  - `pipeTopLeft` / `pipeTopRight` @ `(56, 48)` & `(72, 48)` + `pipeBodyLeft` / `pipeBodyRight` @ `(56, 64)` & `(72, 64)`（完整 `32×32` 双格原版绿管！）
  - `ground` (`0, 16, 32, 48, 64, 80` @ `y: 80`)（完整 `16px` 高原版鹅卵石地面！）
  - `questionCoin` @ `(x: 38, y: 20)` + 跃起金币
  - `MarioSpriteAtlas.sprite(form: .small, pose: .jump, starPhase: nil)` @ `(x: 20, y: 40)`
- `M10` (`T10`) 保持 `MarioCLI/main.swift:585` 调用 `NESFrameRenderer.renderAppIcon(size: size)` 即可（`M3` 亦已在 `SMBTitleAndEndingArt.flagshipAppIconPixels(size:)` 同步完成相同重塑）。
