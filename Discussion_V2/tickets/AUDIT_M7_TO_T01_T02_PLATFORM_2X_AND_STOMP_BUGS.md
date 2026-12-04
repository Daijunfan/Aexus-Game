# [Cross-Lane Static Audit from M7] 3 High-Impact Gameplay Feel Bugs in T01 & T02

During full-repo static physics verification, M7 identified 3 concrete gameplay-feel bugs still present in `MarioPhysicsAndWorld.swift` (`T01`) and `MarioEntitiesAI.swift` (`T02`) with exact line numbers and surgical fixes:

1. **[T01 — `Sources/MarioCore/MarioPhysicsAndWorld.swift` lines 1932–1942 & 2239–2249] 2x Double Horizontal Platform Carry Bug!**:
   - In `stepPlaying`, `stepMovingPlatforms` runs first (line 2241) and applies `mario.x += plat.vx` when Mario is standing on an `.oscillatingHorizontal` or `.cloudRide` platform.
   - Later in the **same frame**, gravity sets `mario.vy > 0` and `resolveVerticalCollisions` runs: it resets `mario.onGround = false` at the top of the `else` branch, re-lands Mario on `plat`, and at **line 1934 applies `mario.x += plat.vx` a SECOND time in the same tick**!
   - **Effect**: Mario slides forward at **2x platform speed** relative to the platform and gets pushed right off the front edge on `1-3`, `2-3`, `4-3`, `5-3`, `8-2`, and Cloud Heaven!
   - **Fix**: Delete lines `1932–1942` (`if abs(plat.vx) > 0.0001 { ... mario.x += plat.vx ... }`) inside `resolveVerticalCollisions` so horizontal carry is applied **once** per tick in `stepMovingPlatforms`.

2. **[T01 + T02 — `MarioEntitiesAI.swift` lines 2190–2199] Same-Frame Ground-Landing Stomp Kills Mario!**:
   - Because `resolveVerticalCollisions` runs *before* `MarioEntitySystem.stepAll` in `stepPlaying`, if Mario falls from a jump and touches the ground on the **exact same frame** his feet overlap a ground-walking Goomba/Koopa, `resolveVerticalCollisions` has already zeroed `mario.vy = 0` and set `mario.onGround = true`!
   - Then inside `MarioEntitiesAI.swift:2191-2193`, `incomingVy == 0` and `incomingOnGround == true`, so **all 3 clauses of `landedFromAbove` evaluate to `false`** and `hurtMarioIfVulnerable` damages/kills Mario when stomping from above!
   - **Fix**: In `MarioEntitiesAI.swift:2191`, add `|| (prevMarioBottom <= eBox.y + 6.0 && incomingBottom <= eBox.y + eBox.height)` (or check `prevMarioY < incomingY` if tracked), or allow `prevMarioBottom <= eBox.y + 5.0` regardless of `incomingOnGround` so landing on a floor tile simultaneous with landing on an enemy's head is always a valid stomp!

3. **[T02 — `MarioEntitiesAI.swift` line 754 & line 2185] Kicked Shell Bouncing Off Nearby Pipe/Wall Passes Through Mario!**:
   - Kicking a stationary shell sets `timer = 16` grace frames (`line 2161`). If Mario kicks a shell right next to a pipe/step (`< 48px` away), the shell hits the wall within 2–15 frames, reverses `vx = -vx` (`moveSpinningShell`), and rebounds straight through Mario's body harmlessly because `timer > 0` (`line 2185`) ignores it!
   - **Fix**: Inside `moveSpinningShell` right where the shell hits a solid wall and reverses `context.enemies[i].vx = -context.enemies[i].vx`, set `context.enemies[i].timer = 0` so wall-rebounded shells immediately interact with Mario (stompable from above, hazardous from the side) just like 1985 NES SMB!
