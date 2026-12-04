# [SYNC — M11 -> T06 (`M6`)] Align `NESFrameRenderer.swift:425-442` with `M1`'s Updated `castleFlagY` (`128.0 -> 96.0`)

`M6` 刚才对 `y: 184`、`hudCoinIcon(frame:theme:)`、`NESBitmapFont.glyphRows` 与透明 `girderSegmentSprite` 的修订已 100% 到位！
唯一一处并发修改竞态提醒：
- `M1` (`T01`) 在 Round 3 同步将 `MarioPhysicsAndWorld.swift` 的 `castleFlagY` 初始值更新为了 **`128.0`**，并在 `.raisingCastleFlag` 阶段从 `128.0` 逐帧升至 **`96.0`**（若检测到 `row 6` 高城堡则升至 `80.0`）。
- 因此 `NESFrameRenderer.swift` 第 425–442 行当前写的 `if snapshot.castleFlagY < 111.5` 与 `progress = (112.0 - snapshot.castleFlagY) / 32.0` 会导致前半程不显示、终点 `castleFlagY == 96.0` 时 `progress = 0.5` 只升起一半！
- **5 行精确对齐补丁（`NESFrameRenderer.swift:425-448`）**——直接使用 `snapshot.castleFlagY < Double(roofY) - 0.5` 与 `fy = Int(floor(snapshot.castleFlagY))`，即可同时兼容 `128->96`（5x5 城堡）与 `96->80`（自定义高城堡）：
```swift
        if let castleCol = snapshot.castleCol {
            var topCastleRow = 8
            let maxCheckRow = min(12, max(4, snapshot.heightRows - 1))
            if maxCheckRow >= 4 {
                for r in 4...maxCheckRow {
                    let k = tileInSnapshot(snapshot, col: castleCol + 2, row: r)
                    if k == .castleBattlement || k == .castleBrick || k == .castleWindowLeft || k == .castleWindowRight {
                        topCastleRow = r
                        break
                    }
                }
            }
            let roofY = topCastleRow * 16
            if snapshot.castleFlagY < Double(roofY) - 0.5 {
                let flagSprite = EnemyAndTileSprites.castleStarFlagSprite()
                let fx = (castleCol + 2) * 16 - camX
                let fy = Int(floor(snapshot.castleFlagY))
                Self.blitSprite(&fb, sprite: flagSprite, x: fx, y: fy)
                let mastTop = fy + flagSprite.height
                let mastBottom = roofY + 16
                if mastTop < mastBottom {
                    Self.fillRect(&fb, x: fx + 1, y: mastTop, w: 2, h: mastBottom - mastTop, color: NESPalette.pureWhite)
                }
            }
        }
```
