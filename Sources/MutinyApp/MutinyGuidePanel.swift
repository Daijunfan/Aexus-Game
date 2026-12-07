import AppKit
import SwiftUI

struct MutinyWeaponSpec: Identifiable, Sendable {
    let id: Int
    let row: Int
    let col: Int
    let cnName: String
    let enName: String
    let symbol: String
    let categoryTag: String
    let tint: Color
    let effect: String
    let trajectoryTip: String

    var slotLabel: String { "第\(row)行·左\(col)" }
    var gridCode: String { "R\(row)·C\(col)" }
}

enum MutinyGuideCatalog {
    static let weapons: [MutinyWeaponSpec] = [
        // Row 1 (Sprite 1858 y=29, Left -> Right)
        .init(
            id: 1, row: 1, col: 1,
            cnName: "樱桃炸弹", enName: "Cherry Bomb",
            symbol: "burst.fill", categoryTag: "瞬爆单发",
            tint: Color(red: 0.85, green: 0.22, blue: 0.24),
            effect: "默认无限备弹的基础抛射炸弹，触碰海盗、木箱或地面瞬间引爆，造成稳定范围伤害与小幅冲击。",
            trajectoryTip: "抛物线标准无风阻，适合中近距离高抛越过椰树或船桅精准点杀掩体后残血目标。"
        ),
        .init(
            id: 2, row: 1, col: 2,
            cnName: "巨石", enName: "Boulder",
            symbol: "circle.hexagongrid.fill", categoryTag: "重击落水",
            tint: Color(red: 0.52, green: 0.56, blue: 0.62),
            effect: "高重量实心滚石，命中海盗造成撞击伤害并附带强力水平击退，可沿斜坡一路碾压多目标。",
            trajectoryTip: "下坠极快，瞄准岸边或浮板敌人脚前平抛，直接把满血首领撞进大海秒杀比硬磨血量高效数倍。"
        ),
        .init(
            id: 3, row: 1, col: 3,
            cnName: "炸药棒", enName: "Dynamite",
            symbol: "flame.circle.fill", categoryTag: "静止引爆",
            tint: Color(red: 0.90, green: 0.36, blue: 0.16),
            effect: "抛出落地后会顺地形翻滚滑行，完全静止时才触发高额大范围爆炸并炸碎地形方块。",
            trajectoryTip: "切忌高抛砸平地弹飞过头；应低角度顺着斜坡、台阶或坑洞滚入敌方扎堆的船舱底部。"
        ),
        .init(
            id: 4, row: 1, col: 4,
            cnName: "八枚金币", enName: "Pieces of Eight",
            symbol: "bitcoinsign.circle.fill", categoryTag: "八连点射",
            tint: Color(red: 0.88, green: 0.64, blue: 0.12),
            effect: "单回合内可连续瞄准发射 8 枚金币，每枚造成轻度伤害与微击退，中途可自由调整不同目标。",
            trajectoryTip: "第 1 枚试探落点后微调拉弓长度即可 7 连命中同一海盗，也适合逐个引爆全图的火药桶与地雷。"
        ),
        .init(
            id: 5, row: 1, col: 5,
            cnName: "朗姆酒瓶", enName: "Rum Bottle",
            symbol: "flame.fill", categoryTag: "烈焰封路",
            tint: Color(red: 0.94, green: 0.45, blue: 0.12),
            effect: "触地碎裂瞬爆并在地表蔓延持续燃烧的烈焰（SweepingFlame），令站在火海中的海盗连续多次扣血。",
            trajectoryTip: "优先砸向狭窄浮桥或凹陷甲板，火焰会顺地面铺开持续灼烧整队敌人，单发总伤远超普通炸弹。"
        ),

        // Row 2 (Sprite 1858 y=72, Left -> Right)
        .init(
            id: 6, row: 2, col: 1,
            cnName: "弹跳香蕉", enName: "Banana",
            symbol: "arrow.triangle.branch", categoryTag: "二段引爆",
            tint: Color(red: 0.86, green: 0.72, blue: 0.10),
            effect: "具备 0.8 超高弹性的回弹炸弹，撞墙与落地会反复高高弹起；飞行途中再次左键点击鼠标立即凌空引爆。",
            trajectoryTip: "可借岩壁反弹绕进高台死角，盯准香蕉弹至敌方头顶瞬间单击鼠标左键完成精确空爆。"
        ),
        .init(
            id: 7, row: 2, col: 2,
            cnName: "降落伞炸弹", enName: "Parachute Bomb",
            symbol: "wind", categoryTag: "鼠标风控",
            tint: Color(red: 0.24, green: 0.62, blue: 0.88),
            effect: "升至抛物线顶点后自动开伞缓慢飘落；开伞期间将鼠标光标移至伞左/右侧即可充当风扇横向吹动落点。",
            trajectoryTip: "先大力度高抛越过高山或桅杆，开伞后把鼠标放在降落伞反方向推风，轻松绕进任何垂直掩体。"
        ),
        .init(
            id: 8, row: 2, col: 3,
            cnName: "木箱", enName: "Wooden Crates",
            symbol: "shippingbox.fill", categoryTag: "三连掩体",
            tint: Color(red: 0.66, green: 0.45, blue: 0.24),
            effect: "无需拉弓，直接在战场空处点击鼠标即可连续放置 3 个实心木箱，阻挡炮弹、滚石或垫脚搭桥。",
            trajectoryTip: "在己方残血海盗身前竖向叠放三层木箱可挡住大炮直射，也可在断桥缺口搭出落脚跳板。"
        ),
        .init(
            id: 9, row: 2, col: 4,
            cnName: "火药桶", enName: "Gunpowder Barrels",
            symbol: "cylinder.split.1x2.fill", categoryTag: "双桶连锁",
            tint: Color(red: 0.78, green: 0.26, blue: 0.22),
            effect: "在敌军身旁任意空位点击放置 2 只高爆火药桶（不会立即结束可配合后续引爆），受任意攻击即触发连锁巨爆。",
            trajectoryTip: "贴着敌方首领左右各摆一只火药桶，下回合用金币或樱桃炸弹擦边引爆即可打出毁灭性双倍伤害 + 击飞。"
        ),
        .init(
            id: 10, row: 2, col: 5,
            cnName: "海鸥", enName: "Seagull",
            symbol: "bird.fill", categoryTag: "直线空投",
            tint: Color(red: 0.22, green: 0.68, blue: 0.66),
            effect: "先在画面点击设定海鸥斜向飞行航线，海鸥飞越敌阵上空时连续快速点击鼠标左键即可密集空投鸟粪炸弹。",
            trajectoryTip: "航线尽量贴近敌军头顶水平掠过，飞临目标前提前连点鼠标预留自由落体提前量，一次俯冲可轰炸整排敌人。"
        ),

        // Row 3 (Sprite 1858 y=115, Left -> Right)
        .init(
            id: 11, row: 3, col: 1,
            cnName: "地雷", enName: "Mine",
            symbol: "record.circle.fill", categoryTag: "近距感应",
            tint: Color(red: 0.82, green: 0.32, blue: 0.38),
            effect: "拖拽抛投至地面后进入隐蔽待命状态，一旦有海盗跳跃经过或被击退靠近感应半径便瞬间引爆。",
            trajectoryTip: "封锁敌方登船必经跳点或宝箱旁，也可直接空投到敌方脚边在下一帧触发感应高爆。"
        ),
        .init(
            id: 12, row: 3, col: 2,
            cnName: "大炮", enName: "Cannon",
            symbol: "scope", categoryTag: "重炮直射",
            tint: Color(red: 0.38, green: 0.46, blue: 0.58),
            effect: "两段式操作：先在海盗周围光圈内拖动大炮选定架设点，再按住炮尾拉环旋转瞄准、松手轰出高速重型炮弹。",
            trajectoryTip: "弹道平直且初速极高、几乎不受重力弯曲，架在高处斜向下直瞄敌军可一炮贯穿掩体并轰飞目标。"
        ),
        .init(
            id: 13, row: 3, col: 3,
            cnName: "船锚", enName: "Anchor",
            symbol: "arrow.down.to.line.compact", categoryTag: "全图天降",
            tint: Color(red: 0.28, green: 0.48, blue: 0.80),
            effect: "全图指哪打哪！无需抛物线，直接移动视野并点击任意敌军头顶，巨型铁锚即从高空垂直砸落重创并压塌地形。",
            trajectoryTip: "无视距离与前排遮挡，专门克制躲在远端孤岛或深坑中的敌方船长；瞄准敌方站立薄板可直接砸穿令其坠海。"
        ),
        .init(
            id: 14, row: 3, col: 4,
            cnName: "巫毒娃娃", enName: "Voodoo Doll",
            symbol: "person.wave.2.fill", categoryTag: "隔空甩海",
            tint: Color(red: 0.62, green: 0.34, blue: 0.84),
            effect: "先左键点击锁定全图任意一名敌人，随后按住己方手中的巫毒娃娃拖拽甩出，被锁定的敌人会完全同步向同方向飞出！",
            trajectoryTip: "单挑 BOSS 第一神技：锁定首领后朝最近的海面方向斜下猛甩娃娃，无视其剩余血量直接隔空投海秒杀。"
        ),
        .init(
            id: 15, row: 3, col: 5,
            cnName: "滔天海啸", enName: "Tidal Wave",
            symbol: "water.waves", categoryTag: "全屏巨浪",
            tint: Color(red: 0.14, green: 0.58, blue: 0.86),
            effect: "终极清场武器：选中后单击战场即掀起滔天巨浪横扫全图底层（海平面上方 300px 内每帧连续扣减生命并推走低处目标）。",
            trajectoryTip: "发动前先将己方海盗跳上高处桅杆或开启「无限生命（⌘1）」，一发巨浪即可将底层敌军整队洗刷殆尽。"
        )
    ]
}

struct MutinyKeycap: View {
    let text: String
    var prominent: Bool = false

    var body: some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        prominent
                            ? Color(red: 0.84, green: 0.18, blue: 0.19)
                            : Color(nsColor: .controlBackgroundColor)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(
                        prominent
                            ? Color.white.opacity(0.24)
                            : Color.primary.opacity(0.18),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.12), radius: 1, x: 0, y: 1)
    }
}

struct MutinyControlRow: View {
    let label: String
    let keys: [String]
    let note: String
    var accentKeys: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text(label)
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    ForEach(keys, id: \.self) { k in
                        MutinyKeycap(text: k, prominent: accentKeys)
                    }
                }
            }
            Text(note)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
    }
}

struct MutinyGuideContentView: View {
    @State private var selectedRow: Int = 0 // 0 = All, 1..3 = Row 1..3
    @State private var highlightedWeaponID: Int?

    private var filteredWeapons: [MutinyWeaponSpec] {
        if selectedRow == 0 { return MutinyGuideCatalog.weapons }
        return MutinyGuideCatalog.weapons.filter { $0.row == selectedRow }
    }

    var body: some View {
        ScrollView {
            guideBody
        }
        .frame(minWidth: 520, minHeight: 560)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    var guideBody: some View {
        VStack(alignment: .leading, spacing: 16) {
            headerBanner
            controlsSection
            drawerMatrixCard
            weaponFilterBar
            weaponsListSection
        }
        .padding(18)
    }

    private var headerBanner: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.84, green: 0.18, blue: 0.19),
                                Color(red: 0.56, green: 0.10, blue: 0.14)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 46, height: 46)
                Image(systemName: "flag.2.crossed.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("15 种原版武器与双人键位速查")
                        .font(.system(size: 17, weight: .bold))
                    Text("独立非激活窗口 · 主游戏零冻结")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(red: 0.14, green: 0.62, blue: 0.36))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(
                            Capsule().fill(Color(red: 0.14, green: 0.62, blue: 0.36).opacity(0.14))
                        )
                }
                Text("Nitrome《Mutiny》(2008) 原版 5×3 武器抽屉槽位、弹道物理与单双人同屏热座操作全解")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
        )
    }

    private var controlsSection: some View {
        HStack(alignment: .top, spacing: 12) {
            // Left card: 1P & 2P Hotseat Combat Loop
            VStack(alignment: .leading, spacing: 8) {
                Label("单人 / 双人同屏热座操作", systemImage: "person.2.fill")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(Color(red: 0.84, green: 0.18, blue: 0.19))

                MutinyControlRow(
                    label: "选人并展开武器箱",
                    keys: ["左键点选海盗"],
                    note: "双人模式红衣(1P)与蓝衣(2P)按回合轮流共用鼠标，点选队员自动滑出 5×3 WEAPONS 面板。"
                )
                Divider()
                MutinyControlRow(
                    label: "弹射起跳移动",
                    keys: ["THROW", "反向拖拽"],
                    note: "每回合开火前限起跳 1 次：按住己方海盗反向拉弓定仰角与力度，松手跃过海沟或抢宝箱。"
                )
                Divider()
                MutinyControlRow(
                    label: "武器蓄力与跳过对话",
                    keys: ["点选武器", "拉弓松手"],
                    note: "按住海盗头顶武器反向拉出虚线瞄准发射；剧情对话气泡左键连点 2 次即可跳过。"
                )
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
            )

            // Right card: Camera Panning & Live Zero-Reload Shortcuts
            VStack(alignment: .leading, spacing: 8) {
                Label("战场镜头平移与实时作弊键位", systemImage: "keyboard.fill")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(Color(red: 0.18, green: 0.52, blue: 0.82))

                MutinyControlRow(
                    label: "四向平移战场视野",
                    keys: ["←", "↑", "↓", "→", "W", "A", "S", "D"],
                    note: "亦支持鼠标移至画面边缘 40px、点击左下角小地图或使用手柄摇杆/十字键观察远岛敌情。"
                )
                Divider()
                MutinyControlRow(
                    label: "零重载实时作弊开关",
                    keys: ["⌘1", "⌘2", "⌘U", "⌘G"],
                    note: "⌘1 己方无限生命 · ⌘2 全15武器无限弹药 · ⌘U 全33关解锁 · ⌘G 一键双开无敌（0 重载）。",
                    accentKeys: true
                )
                Divider()
                MutinyControlRow(
                    label: "任意选关与窗口快捷键",
                    keys: ["⌘L", "⇧⌘L", "⇧⌘R", "⌘/"],
                    note: "⌘L 宝藏地图 · ⇧⌘L 双人选关 · ⇧⌘R 零重载重玩本关 · ⌥⌘M 静音 · ⌘/ 开关本窗口。"
                )
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
            )
        }
    }

    private var drawerMatrixCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("游戏内 5×3 WEAPONS 武器抽屉槽位速查（点击可定位卡片）", systemImage: "square.grid.3x3.fill")
                    .font(.system(size: 12.5, weight: .bold))
                Spacer()
                if highlightedWeaponID != nil {
                    Button("取消高亮") {
                        highlightedWeaponID = nil
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                }
            }

            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(1...3, id: \.self) { r in
                    GridRow {
                        ForEach(1...5, id: \.self) { c in
                            let spec = MutinyGuideCatalog.weapons[(r - 1) * 5 + (c - 1)]
                            let isSelected = highlightedWeaponID == spec.id
                            Button {
                                selectedRow = 0
                                highlightedWeaponID = (highlightedWeaponID == spec.id) ? nil : spec.id
                            } label: {
                                HStack(spacing: 5) {
                                    Text("\(spec.id)")
                                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.white)
                                        .frame(width: 18, height: 18)
                                        .background(Circle().fill(spec.tint))
                                    Text(spec.cnName)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 7)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(isSelected ? spec.tint.opacity(0.18) : Color(nsColor: .windowBackgroundColor))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(isSelected ? spec.tint : Color.primary.opacity(0.10), lineWidth: isSelected ? 1.5 : 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
        )
    }

    private var weaponFilterBar: some View {
        HStack(spacing: 8) {
            filterChip(title: "全部武器 (15)", row: 0)
            filterChip(title: "第 1 行 · 基础抛射 (5)", row: 1)
            filterChip(title: "第 2 行 · 控场奇袭 (5)", row: 2)
            filterChip(title: "第 3 行 · 重型终极 (5)", row: 3)
            Spacer()
        }
    }

    private func filterChip(title: String, row: Int) -> some View {
        let active = (selectedRow == row)
        return Button {
            selectedRow = row
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(active ? Color.white : Color.primary)
                .padding(.horizontal, 11)
                .padding(.vertical, 5.5)
                .background(
                    Capsule().fill(
                        active
                            ? Color(red: 0.84, green: 0.18, blue: 0.19)
                            : Color(nsColor: .controlBackgroundColor)
                    )
                )
                .overlay(
                    Capsule().strokeBorder(
                        active ? Color.clear : Color.primary.opacity(0.12),
                        lineWidth: 1
                    )
                )
        }
        .buttonStyle(.plain)
    }

    private var weaponsListSection: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(minimum: 250), spacing: 10, alignment: .top),
                GridItem(.flexible(minimum: 250), spacing: 10, alignment: .top)
            ],
            spacing: 10
        ) {
            ForEach(filteredWeapons) { w in
                weaponCard(w)
            }
        }
    }

    private func weaponCard(_ w: MutinyWeaponSpec) -> some View {
        let isHighlighted = (highlightedWeaponID == w.id)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(w.tint.opacity(0.16))
                        .frame(width: 30, height: 30)
                    Image(systemName: w.symbol)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(w.tint)
                }
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(String(format: "#%02d", w.id))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(w.tint)
                        Text(w.cnName)
                            .font(.system(size: 13.5, weight: .bold))
                        Text(w.enName)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    HStack(spacing: 6) {
                        Text(w.slotLabel)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text("·")
                            .foregroundStyle(.secondary)
                        Text(w.categoryTag)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(w.tint)
                    }
                }
                Spacer(minLength: 0)
            }

            Text(w.effect)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: 5) {
                Image(systemName: "scope")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(w.tint)
                    .padding(.top, 2)
                Text("技巧：\(w.trajectoryTip)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color(nsColor: .windowBackgroundColor).opacity(0.75))
            )
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(
                    isHighlighted ? w.tint : Color.primary.opacity(0.09),
                    lineWidth: isHighlighted ? 2.0 : 1.0
                )
        )
    }
}

@MainActor
private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

/// Independent non-activating auxiliary panel (`canBecomeKey == false`) so opening, clicking filter chips,
/// and scrolling the 15-weapon & 2P controls reference never steals focus from or pauses the main Ruffle stage.
@MainActor
final class MutinyGuidePanel: NSPanel, NSWindowDelegate {
    var onVisibilityChanged: ((Bool) -> Void)?

    init() {
        let rect = NSRect(x: 0, y: 0, width: 680, height: 760)
        super.init(
            contentRect: rect,
            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        title = "海盗军团抢宝藏 · 15 种原版武器与双人键位"
        minSize = NSSize(width: 540, height: 520)
        isFloatingPanel = true
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        delegate = self

        let hosting = FirstMouseHostingView(rootView: MutinyGuideContentView())
        hosting.frame = rect
        hosting.autoresizingMask = [.width, .height]
        contentView = hosting
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func showAlongside(parentWindow: NSWindow?) {
        if !isVisible, let parentFrame = parentWindow?.frame, let screen = (parentWindow?.screen ?? NSScreen.main)?.visibleFrame {
            var nextOrigin = NSPoint(
                x: parentFrame.maxX + 14,
                y: parentFrame.maxY - frame.height
            )
            if nextOrigin.x + frame.width > screen.maxX {
                nextOrigin.x = max(screen.minX + 16, screen.maxX - frame.width - 16)
            }
            nextOrigin.y = max(screen.minY + 16, min(nextOrigin.y, screen.maxY - frame.height - 16))
            setFrameOrigin(nextOrigin)
        }
        orderFront(nil)
        onVisibilityChanged?(true)
    }

    func hideGuide() {
        orderOut(nil)
        onVisibilityChanged?(false)
    }

    func windowWillClose(_ notification: Notification) {
        onVisibilityChanged?(false)
    }

    /// Headless @2x PNG renderer for automated visual inspection with zero GUI popups.
    static func renderOffscreenPNG(to url: URL) throws {
        let view = MutinyGuideContentView()
            .guideBody
            .frame(width: 720)
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2.0
        guard let cgImage = renderer.cgImage else {
            throw CocoaError(.coderInvalidValue)
        }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            throw CocoaError(.coderInvalidValue)
        }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: url, options: .atomic)
    }
}
