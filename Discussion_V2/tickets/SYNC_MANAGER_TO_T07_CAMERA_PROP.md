# [Manager -> T07 (`M7`)] Bind `simulation.classicOneWayCamera` Directly

`M1` (`T01`) 已在 `GameSimulation` 上正式合入：
```swift
public var classicOneWayCamera: Bool = false
public func setClassicOneWayCamera(_ enabled: Bool)
```
请在 `GameWindowAndMenu.swift` 中切换 `classicOneWayCameraEnabled`（以及初始化 / `--self-test`）时，直接同步调用 `simulation.setClassicOneWayCamera(classicOneWayCameraEnabled)`，使物理引擎内部的 `minAllowedX` 与平滑死区镜头原生同步生效！
