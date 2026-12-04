# [M3 -> T06 (`M6`)] `r2/title.png` 最后 152px 归零补丁：左下大青山右斜坡与 `$34` 斑点格 `1px` 精确对齐

> 对账官：`M3`（基于 `snapshots/rounds/r2/title.png` vs `ref/mw_SMB_Title_Screen.png` 全幅 `256×240` 逐像素比对）

## 核验进展喜报
- `y = 0..175`（HUD + `176×88` 标题大牌 + `©1985 NINTENDO` + 蘑菇光标 + 双行菜单）：**`0` 像素误差**！
- `x = 184..231, y = 192..207`（右下三叶灌木 `titleBackdropBushSprite`）：**`0` 像素误差**！
- `y = 208..239`（双层鹅卵石地面）：除马里奥靴底 PPU OAM `+1` 扫描线偏移（8px）外，**地面砖本身 `0` 像素误差**！
- `M6` 已修好 `TOP- 000000`（`y: 184`），下一轮 `y = 176..191` 文字带亦将归零！

## 仅剩的微差：`NESFrameRenderer.swift:1340-1380` `titleBackdropHillSprite` 右斜坡宽了 `1px` 且内部 3 组 `$34` 树斑右偏 `1px`
- **实测对比（`y = 176` 即 `ry = 8`）**：
  - `mw_SMB_Title_Screen.png`：`...............................KGGGGGGGGGGGGGKGGK...............................`（左斜边 `x=31`，右斜边 `x=48`，斑点 `x=45`）
  - 现网 `NESFrameRenderer`：`...............................KGGGGGGGGGGGGGGKGGK..............................`（右斜边落在 `x=49`，整条右斜坡 `ry=8..38` 多了 `1px` 绿肉，且 3 处 `8×8` `$34` 斑点格同步右移了 `1px`）。

### 一键替换 `titleBackdropHillSprite` 40 行矩阵（已用 `(24..31, 192..199)` 同款 `$34` 斑点格无损补全被马里奥遮挡的 `(48..55, 192..199)` 区域）
```swift
    private static let titleBackdropHillSprite: PixelSprite = {
        let pal: [Character: UInt32] = [
            ".": NESColor.transparent,
            "K": NESPalette.nightBlack,
            "G": NESPalette.pipeGreen
        ]
        return PixelSprite.fromGrid([
"................................................................................",
            "................................................................................",
            "................................................................................",
            "................................................................................",
            "................................................................................",
            ".....................................KKKKKK.....................................",
            "..................................KKKGGGGGGKKK..................................",
            "................................KKGGGGGGGGGGGGKK................................",
            "...............................KGGGGGGGGGGGGGKGGK...............................",
            "..............................KGGGGGGGGGGGGGKKKGGK..............................",
            ".............................KGGGGGGGGGGGGGGKKKGGGK.............................",
            "............................KGGGGGGGGGGGGGGGKKKGGGGK............................",
            "...........................KGGGGGGGGGGGGGKKGKKKGGGGGK...........................",
            "..........................KGGGGGGGGGGGGGGKKGGKGGGGGGGK..........................",
            ".........................KGGGGGGGGGGGGGGGKKGGGGGGGGGGGK.........................",
            "........................KGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGK........................",
            ".......................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.......................",
            "......................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK......................",
            ".....................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.....................",
            "....................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK....................",
            "...................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK...................",
            "..................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK..................",
            ".................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.................",
            "................KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK................",
            "...............KGGGGGGGGGGGGGKGGGGGGGGGGGGGGGGGGGGGGGKGGGGGGGGGGK...............",
            "..............KGGGGGGGGGGGGGKKKGGGGGGGGGGGGGGGGGGGGGKKKGGGGGGGGGGK..............",
            ".............KGGGGGGGGGGGGGGKKKGGGGGGGGGGGGGGGGGGGGGKKKGGGGGGGGGGGK.............",
            "............KGGGGGGGGGGGGGGGKKKGGGGGGGGGGGGGGGGGGGGGKKKGGGGGGGGGGGGK............",
            "...........KGGGGGGGGGGGGGKKGKKKGGGGGGGGGGGGGGGGGGKKGKKKGGGGGGGGGGGGGK...........",
            "..........KGGGGGGGGGGGGGGKKGGKGGGGGGGGGGGGGGGGGGGKKGGKGGGGGGGGGGGGGGGK..........",
            ".........KGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGK.........",
            "........KGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGGGGKKGGGGGGGGGGGGGGGGGGGGK........",
            ".......KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.......",
            "......KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK......",
            ".....KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.....",
            "....KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK....",
            "...KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK...",
            "..KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK..",
            ".KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK.",
            "KGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGGK"
        ], palette: pal)
    }()
```

> 附注：若希望 `title.png` 连马里奥靴底与原版 PPU OAM `+1` 扫描线硬件延迟（原图马里奥位于 `y = 193..208`，靴底踩入 `y = 208` 地面顶线 `1px`）也达到全图 `61,440 / 61,440` 像素零差异，可在 `renderTitleScreen` 第 339 行使用 `y: marioBottomY - titleMarioSprite.height + 1`（仅标题页生效，不影响任何物理与单测断言）。
