# T05 (`Sources/MarioSprites/EnemyAndTileSprites.swift`) 1985 CHR-ROM 逐像素差距审计报告

- **认领席位**：`M5`（独占锁 `.locks/T05`）
- **审计基准**：对照 `Discussion_V2/ref/` 下全部 1985 NES《Super Mario Bros.》原版 CHR-ROM 导出精灵与实机截图（`ref_nes_w1_1_wikimedia.png`、`ref_nes_w1_1_fullmap.png`、`mw_SMB_World_1-1_Bonus_Area.png`、`mw_SMB_Brick_Block_Sprite.png`、`mw_SMB1_Empty_Block.png`、`mw_SMB_Castle_Brick_Block.png`、`mw_SMB_Castle_Question_Block.png`、`mw_SMB_Bowser_Bridge.png`、`mw_SMB_Bridge.png`、`mw_SMBWarpPipeForked.png`、`mw_Bill_Blaster_Sprite_SMB.png`、`mw_Bullet_Bill_Super_Mario_Bros.png`、`mw_Goomba_SMB.png`、`mw_SMB_Dead_Goomba.png`、`mw_Buzzy_Beetle_SMB.png`、`mw_SMB_Buzzy_Shell.png`、`mw_Podoboo_Sprite_SMB.png`、`mw_SMB_Supermushroom.png`、`mw_SMB_1-up_Mushroom_Sprite.png`、`mw_SMB_Sprite_Cheep_Cheep_(Gray).png`、`mw_SMB_Bowser_Sprite.png`、`mw_SMB_NES_World_2-2_Screenshot.png`、`mw_Lakitu_throwing_Spiny_SMB1.png`、`mw_SMB_W1-4_Fake_Bowser_Screenshot.png`、`mw_Mushroom_Retainer_SMB1_W1-4_rescued.png`、`mw_SMB_World_8-1_Screenshot.png`）。

---

## 一、核心场景配色与 2C02 子调色板硬伤

1. **地下场景（Underground 1-2 / Bonus Vault）配色严重失真（第 51–55 行）**：
   - 现状：`themedPalette` 将 `.underground` 的砖块/地面主色设为刺眼的荧光宝蓝 `NESPalette.royalBlue (#0058F8)`，高光设为 `#3CBCFC`，不仅严重偏离 1985 原版青蓝地下调色板（`$1C` `#008088` / `#007C8D` + `$3C` `#BCFCFC` / `#B5EBF2`），而且与碎砖粒子颜色（`#008888`）直接撞车穿帮。
   - 修复：将 `.underground` 地面与砖块严格校准为 2C02 地下青蓝 `undergroundTeal` + `undergroundCyan` + 纯黑灰缝；地下碎砖块内部去除多余顶白横条（按原版 `mw_SMB_World_1-1_Bonus_Area.png` 实机表现，仅保留青蓝四层错缝砖体与黑灰浆），彻底消除地下墙面刺眼横纹。
2. **顶空铁块（`usedBlock`）配色与铆钉孔失真（第 246–263、899–906 行）**：
   - 现状：地上场景使用了暗黄铜色 `questionBronze (#AC7C00)`，而原版 `mw_SMB1_Empty_Block.png` 在地上为经典砖红棕 `#C84C0C` 底色 + 外圈 1px 圆角黑框 + 四角 `(2,2)/(13,2)/(2,13)/(13,13)` 单像素黑铆钉（地下为青蓝 `#008888`，城堡为石灰 `#747474`）。
3. **双色立体水管（Vertical & Forked Side Pipes）条纹与阴影穿帮（第 265–380、907–946 行）**：
   - 现状：`pipeTopLeft` 未映射 `D -> nightBlack` 而 `pipeTopRight` 映射了 `D -> nightBlack`，导致管口右半边出现生硬纯黑粗竖条；完全缺失原版 `mw_SMBWarpPipeForked.png` 标志性的 2-bit 翠绿/浅绿交错抖动圆柱暗部条纹（`121211` / `212111`），横管与竖管交界结构也不还原。
   - 修复：1:1 逐像素导入 `mw_SMBWarpPipeForked.png` 的 32x16 管口、管身及横向分叉管口像素矩阵，同时支持地下/水下/雪地对应主题色盘。

---

## 二、核心地形图块（16x16 CHR-ROM）逐像素差距

1. **地面鹅卵石砖（`groundGrid`，第 73–90 行）与水下海岩地面（`underwaterGroundGrid`，第 576–593 行）**：
   - 现状：`groundGrid` 画成了死板的上下两层方框，缺少原版左大（10×10）右小（5×5 + 6×9）四块圆润裂纹鹅卵石的非对称倒角；`underwaterGroundGrid` 直接拿地上鹅卵石换色充数，完全丢失原版 `2-2` 独特的斜向层理海岩图块！
   - 修复：分别逐像素植入 `ref_nes_w1_1_wikimedia.png` 原版地上鹅卵石矩阵与 `mw_SMB_NES_World_2-2_Screenshot.png` 原版水下海岩矩阵。
2. **碎砖块（`brickGrid`）与城堡石砖（`castleBrickGrid`，第 92–128 行）**：
   - 现状：`brickGrid` 第一行全白边下仅有 2px 砖高（第 2–4 层却是 3px），比例失调；`castleBrickGrid` 顶部带整条亮银白横线 `EEEEEEEEEEEEEEEE`，导致城堡大面积墙体每 16px 出现一道刺眼白横杠（原版 `mw_SMB_Castle_Brick_Block.png` 为无顶白线的四层均匀错缝灰石砖 `0000000100000001`）。
   - 修复：1:1 对齐 `mw_SMB_Brick_Block_Sprite.png` 与 `mw_SMB_Castle_Brick_Block.png`。
3. **闪烁问号砖（`questionGrid`，第 227–244 行）与阶梯斜角块（`hardBlockGrid`，第 208–225 行）**：
   - 现状：`questionGrid` 内部问号混杂了 `M` 与 `H` 杂色，在呼吸闪烁到橙色帧时问号糊成一团；`hardBlockGrid` 缺少原版 4px 宽 45° 对角线立体斜切面与右下深黑阴影面。
   - 修复：1:1 采用 `ref_nes_w1_1_fullmap.png` 实机 `Exact W1-1 Question Block`（带四角铆钉、粗体立体问号与右下 1px 纯黑投影，4 帧呼吸色循环清晰锐利）与 `Exact W1-1 Stair HardBlock`（标准 4px 45° 对角斜切立体方块）。
4. **城堡城垛/拱门、库巴断桥/锁链/斧头/岩浆、飞鱼桥、炮台、珊瑚、树冠/大蘑菇/云台/弹簧（第 130–207、382–863 行）**：
   - `bowserBridge`：现状画成了红白条纹板，原版 `mw_SMB_Bowser_Bridge.png` 为顶部 4 颗白方扣 + 灰红桥身 + 底部 4 个红支脚。
   - `bridge` + `bridgeRail`：现状护栏与桥板脱节，原版 `mw_SMB_Bridge.png` 为一体式绿绳索护栏 + 暖棕圆木桥板。
   - `cannonTop` / `cannonMid`：完全漏画了 1985 原版 `mw_Bill_Blaster_Sprite_SMB.png` 炮口下方的经典**骷髅头徽章**！
   - `axe` / `lavaTop` / `coinTile` / `flagpoleTop` / `flagpoleFlag`：终点旗杆三角旗在原版 `ref_nes_w1_1_fullmap.png` 中为**白底绿骷髅头左指三角锦旗**，而现状画成了全绿旗且无骷髅纹样！

---

## 三、全套远景装饰（Scenery）尺寸与造型硬伤

1. **白云（`buildCloud`）与三叶灌木（`buildBush`，第 2551–2701 行）**：
   - 现状：① 在白云上乱加了不对称黑点，大云变成 6 个麻点；② `midCount = 0/1/2` 导致小云/小灌木只有 `32px`（2 格宽，缺中间主圆顶），而原版 `ref_nes_w1_1_fullmap.png` 中小/中/大云与灌木严格为 **3 格（48px）/ 4 格（64px）/ 5 格（80px）**，且白云与灌木共享经典的波浪圆弧轮廓与底部青蓝/深绿内衬阴影！
2. **圆顶带眼青山（`buildHill`，第 2703–2742 行）**：
   - 现状：山顶被平削成 6px 直边，斑点位置随意。原版 `W1-1 Hill Large (80x48)` 与 `Hill Small (48x32)` 具有圆润黑边拱顶与精确分布的斜向黑条纹眼斑。

---

## 四、全敌人、道具与投射物精灵（CHR-ROM 1:1 差距）

1. **板栗仔（Goomba & Squished Goomba，第 1096–1220 行）**：缺少浓黑八字怒眉、眼白对比与非对称迈步黑脚（原版通过每 8 帧水平翻转实现经典左右摇摆歪步）；踩扁态高度与五官需对齐 `mw_SMB_Dead_Goomba.png`。
2. **绿龟/红龟/飞龟/龟壳（Koopa / Paratroopa / Shell，第 1222–1411 行）**：现状混用 6 色且无轮廓，五官糊成橘黄团块；需按原版 `mw_SMB_World_8-1_Screenshot.png` 严格采用 3 色高对比（白底大眼、昂首龟头、六边形龟甲纹、羽翼开合双帧、带腿闪烁复苏壳）。
3. **钢盔龟（Buzzy Beetle & Shell）、炮弹刺客（Bullet Bill）、火焰球（Podoboo）**：全部存在轮廓与暗底可见度缺陷（尤其黑底关卡中 `Bullet Bill` 几乎全黑隐形！），需 1:1 植入 `mw_Buzzy_Beetle_SMB.png`、`mw_SMB_Buzzy_Shell.png`、`mw_Bullet_Bill_Super_Mario_Bros.png`、`mw_Podoboo_Sprite_SMB.png`。
4. **库巴（32x32 Bowser，第 1949–2018 行）**：现状全身糊成一片绿块，缺少原版 `mw_SMB_Bowser_Sprite.png` 的白犄角、橙红鬃毛、张嘴獠牙、白铆钉项圈护腕与背部白刺龟壳！
5. **食人花、铁锤兄弟、球盖姆（Lakitu）、刺猬与刺猬蛋（Spiny/Egg）、乌贼（Blooper）、红灰飞鱼（Cheep-Cheep）、奇诺比奥（Toad）与碧奇公主（Princess）**：逐一对照 `ref/` 实机截图重绘，消除无轮廓色团与比例失调。
6. **超级蘑菇、1UP 绿蘑菇、火焰花、无敌星、弹出旋转金币与库巴火焰**：1:1 导入 `mw_SMB_Supermushroom.png`、`mw_SMB_1-up_Mushroom_Sprite.png` 及原版四色闪烁帧。
