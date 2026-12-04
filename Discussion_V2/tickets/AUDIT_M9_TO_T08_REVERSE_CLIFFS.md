# Cross-Lane Bidirectional Backtrack Advisory from M9 (T09) -> T08 (World 1–5 Levels)

在为 `LevelVerifier` 增加“双向回走单向断崖检测”时，静态扫描 `World1And2Levels.swift` 与 `World3To5Levels.swift` 发现以下两处开启默认双向镜头后的左向回走卡点，供 `T08` 顺手一并精修：

1. **`World 3-1` (`World3To5Levels.swift:323-324`)**：
   - `b.addAscendingStairs(startCol: 136, height: 6)` 紧跟 `b.cutPit(cols: 142...143)`；
   - 第 141 列台阶顶位于 `row 7`，玩家跳到第 144 列（`row 13`）后若往左回跳，需跨越 2 格坑并跃升 6 格（`96px > 最大冲刺跳 80.3px`），往左被 100% 封死！建议在第 144–145 列补 2 格高回跳垫脚或改为原版对称阶梯。

2. **`World 5-1` (`World3To5Levels.swift:1372-1373`)**：
   - `b.fillRect(.hardBlock, colRange: 189...190, rowRange: 6...12)` 位于终点旗杆（`col 199`）前，高度达 7 格（`112px`）；从左往右可借第 186 列（`row 8`）跳越，但一旦落到第 191..198 列未摸旗杆想往左回走，右侧无垫脚块无法翻回。
