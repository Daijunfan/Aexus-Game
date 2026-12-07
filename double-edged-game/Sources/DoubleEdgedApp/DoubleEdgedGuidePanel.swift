import AppKit
import DoubleEdgedCore
import SwiftUI

public enum GuideSectionTab: String, CaseIterable, Identifiable, Sendable {
    case controls = "双人键位"
    case moves = "实战出招"
    case weapons = "八大神兵"
    case bosses = "全关 Boss"

    public var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .controls: return "keyboard"
        case .moves: return "flame.fill"
        case .weapons: return "shield.lefthalf.filled"
        case .bosses: return "crown.fill"
        }
    }
}

@MainActor
final class GuidePanelState: ObservableObject {
    @Published var selectedTab: GuideSectionTab = .controls
}

/// Non-activating auxiliary NSPanel:
/// Opening, clicking tabs/stage-jump buttons, and scrolling NEVER steals key focus from OriginalGameView
/// and NEVER pauses or covers the main game window!
@MainActor
final class DoubleEdgedGuidePanel: NSPanel {
    let panelState = GuidePanelState()
    var onVisibilityChange: ((Bool) -> Void)?

    init(onJumpStage: @escaping @MainActor (Int, Int) -> Void, onRefocusGame: @escaping @MainActor () -> Void) {
        let rect = NSRect(x: 0, y: 0, width: 500, height: 680)
        super.init(
            contentRect: rect,
            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        title = "双刃战士 · 独立出招与神兵图鉴"
        minSize = NSSize(width: 460, height: 520)
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = NSColor(srgbRed: 0.08, green: 0.06, blue: 0.06, alpha: 1.0)

        let rootView = GuidePanelRootView(
            state: panelState,
            onJumpStage: { stage, players in
                onJumpStage(stage, players)
                onRefocusGame()
            },
            onTabChanged: {
                onRefocusGame()
            }
        )
        let hosting = NonActivatingHostingView(rootView: rootView)
        contentView = hosting
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func showAlongside(mainWindow: NSWindow?) {
        if !isVisible {
            if let mainFrame = mainWindow?.frame, let screenFrame = (mainWindow?.screen ?? NSScreen.main)?.visibleFrame {
                var targetX = mainFrame.maxX + 14
                if targetX + frame.width > screenFrame.maxX {
                    targetX = max(screenFrame.minX + 12, mainFrame.minX - frame.width - 14)
                }
                let targetY = max(screenFrame.minY + 20, min(mainFrame.maxY - frame.height, screenFrame.maxY - frame.height))
                setFrameOrigin(NSPoint(x: targetX, y: targetY))
            } else {
                center()
            }
        }
        orderFrontRegardless()
        onVisibilityChange?(true)
    }

    override func close() {
        super.close()
        onVisibilityChange?(false)
    }
}

private final class NonActivatingHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

struct GuidePanelRootView: View {
    @ObservedObject var state: GuidePanelState
    let onJumpStage: (Int, Int) -> Void
    let onTabChanged: () -> Void

    private let goldAccent = Color(red: 0.95, green: 0.77, blue: 0.36)
    private let cardBg = Color(red: 0.14, green: 0.10, blue: 0.09)
    private let cardBorder = Color(red: 0.95, green: 0.77, blue: 0.36).opacity(0.24)

    var body: some View {
        VStack(spacing: 0) {
            headerBanner
            tabStrip
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 14) {
                    switch state.selectedTab {
                    case .controls:
                        controlsSection
                    case .moves:
                        movesSection
                    case .weapons:
                        weaponsSection
                    case .bosses:
                        bossesSection
                    }
                }
                .padding(16)
            }
        }
        .background(
            LinearGradient(
                colors: [Color(red: 0.10, green: 0.07, blue: 0.06), Color(red: 0.06, green: 0.05, blue: 0.06)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .foregroundStyle(Color(red: 0.96, green: 0.92, blue: 0.84))
    }

    private var headerBanner: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.62, green: 0.16, blue: 0.14), Color(red: 0.32, green: 0.08, blue: 0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(goldAccent.opacity(0.6), lineWidth: 1.2)
                    )
                    .frame(width: 40, height: 40)
                Image(systemName: "shield.checkered")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(goldAccent)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("双刃战士 · 原版实战出招与神兵指南")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(goldAccent)
                Text("独立非激活悬浮面板 · 浏览与滚动绝不暂停或抢占主游戏焦点")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.28))
    }

    private var tabStrip: some View {
        HStack(spacing: 8) {
            ForEach(GuideSectionTab.allCases) { tab in
                let active = state.selectedTab == tab
                Button {
                    state.selectedTab = tab
                    onTabChanged()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tab.symbolName)
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(active ? goldAccent.opacity(0.22) : Color.white.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(active ? goldAccent.opacity(0.8) : Color.white.opacity(0.08), lineWidth: 1)
                    )
                    .foregroundStyle(active ? goldAccent : Color(red: 0.88, green: 0.84, blue: 0.78))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.black.opacity(0.18))
    }

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Orthogonal P1 vs P2 player cards
            HStack(alignment: .top, spacing: 12) {
                playerKeyCard(
                    badge: "P1 黄金斯巴达",
                    accent: Color(red: 0.96, green: 0.76, blue: 0.30),
                    rows: [
                        ("移动", ["↑", "↓", "←", "→"]),
                        ("挥砍 / 拾投", [","]),
                        ("跳跃 / 骑虎", ["."]),
                        ("武器必杀", [", + ."])
                    ]
                )
                playerKeyCard(
                    badge: "P2 绯红斯巴达",
                    accent: Color(red: 0.94, green: 0.36, blue: 0.32),
                    rows: [
                        ("移动", ["W", "S", "A", "D"]),
                        ("挥砍 / 拾投", ["G"]),
                        ("跳跃 / 骑虎", ["H"]),
                        ("武器必杀", ["G + H"])
                    ]
                )
            }

            guideCard(title: "全局控制与双无线手柄即插即用", icon: "gamecontroller.fill") {
                VStack(alignment: .leading, spacing: 9) {
                    controlRow(label: "暂停 / 继续当前战斗", keys: ["P"])
                    controlRow(label: "结算过关 / 菜单确认", keys: ["Space"])
                    Divider().overlay(Color.white.opacity(0.1))
                    controlRow(label: "手柄 1 / 手柄 2 移动", keys: ["十字键", "左摇杆"])
                    controlRow(label: "手柄挥砍 / 跳跃 / 必杀", keys: ["X / B 砍", "A 跳", "Y / R1 必杀"])
                    Text("物理键码级防鬼键与中文输入法免疫：即使处于中文输入法（输出「，」「。」）或双人同时按住 8 键斜跑跳劈，均 100% 零漏键、零重音弹窗。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
            }
        }
    }

    private var movesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            guideCard(title: "四大实战核心连招", icon: "sparkles") {
                VStack(alignment: .leading, spacing: 10) {
                    moveItem(
                        title: "三连轻重挥砍",
                        p1: [",", ",", ","],
                        p2: ["G", "G", "G"],
                        desc: "贴身连续挥砍打出硬直与击飞，不同神兵拥有独立的攻击距离与纵深判定。"
                    )
                    Divider().overlay(Color.white.opacity(0.08))
                    moveItem(
                        title: "满怒气神兵必杀技",
                        p1: [", + ."],
                        p2: ["G + H"],
                        desc: "左上/右上红色怒气槽蓄满（或开启「武器不坏」常满）时双键齐按，释放旋风斩、震地波或漫天箭雨！"
                    )
                    Divider().overlay(Color.white.opacity(0.08))
                    moveItem(
                        title: "空中跳劈破高点",
                        p1: [".", "→", ","],
                        p2: ["H", "→", "G"],
                        desc: "跃起至最高点按攻击键斜劈，是击破赫拉克勒斯与 3-4 独眼巨兽比蒙的必备招式。"
                    )
                    Divider().overlay(Color.white.opacity(0.08))
                    moveItem(
                        title: "举起投掷 & 猛虎坐骑",
                        p1: ["贴近 ,", "贴虎 ."],
                        p2: ["贴近 G", "贴虎 H"],
                        desc: "站在地上神兵、巨石、宝箱、黄金雕像或眩晕野猪旁按攻击拾起/投掷；靠近猛虎 Stripes 按跳跃键骑乘！"
                    )
                }
            }

            guideCard(title: "异常状态反制与双人终局彩蛋", icon: "bolt.shield.fill") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("• 石化 / 金像挣脱：被美杜莎凝视石化或被迈达斯点金后，快速左右连按方向键即可震碎雕像脱困（开启「无限生命」将自动加速脱困）。")
                        .font(.system(size: 12))
                    Text("• 美杜莎背身免疫：看到美杜莎双眼亮起白光蓄力时，立即背对她站立即可 100% 免疫石化射线。")
                        .font(.system(size: 12))
                    Text("• 双人通关公主决斗：双人合作击败 3-4 终局比蒙巨兽后，原版将触发经典的 P1 vs P2 公主归属决斗（即使开启无限生命也会自动礼让决斗胜负！）。")
                        .font(.system(size: 12))
                }
            }
        }
    }

    private var weaponsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(StageCatalog.weapons) { w in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(w.chineseName)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(w.typeID == 4 ? goldAccent : .primary)
                        Spacer()
                        KeycapBadge(text: "伤害 \(w.damage)", highlighted: w.damage >= 10)
                        KeycapBadge(text: "射程 \(w.reach)", highlighted: w.reach >= 80)
                    }
                    Text("必杀技：\(w.specialMove) · \(w.notes)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(cardBg))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(cardBorder, lineWidth: 1))
            }
        }
    }

    private var bossesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(StageCatalog.stages) { st in
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        KeycapBadge(text: st.code, highlighted: st.bossName != nil)
                        Text(st.chineseTitle)
                            .font(.system(size: 13.5, weight: .bold))
                        if let boss = st.bossChineseName {
                            Text("BOSS · \(boss)")
                                .font(.system(size: 11, weight: .bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color(red: 0.72, green: 0.18, blue: 0.16).opacity(0.85)))
                                .foregroundStyle(.white)
                        }
                        Spacer()
                        Button("1P 直达") { onJumpStage(st.number, 1) }
                            .buttonStyle(StageJumpPillStyle(gold: goldAccent, isCoop: false))
                        Button("2P 合作") { onJumpStage(st.number, 2) }
                            .buttonStyle(StageJumpPillStyle(gold: goldAccent, isCoop: true))
                    }
                    if let hp = st.bossHPNote {
                        Text("\(st.highlights)（\(hp)）")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(goldAccent.opacity(0.92))
                    } else {
                        Text(st.highlights)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    Text(st.strategyTip)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Color(red: 0.86, green: 0.83, blue: 0.78))
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(cardBg))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(st.bossName != nil ? goldAccent.opacity(0.42) : cardBorder, lineWidth: 1)
                )
            }
        }
    }

    private func playerKeyCard(badge: String, accent: Color, rows: [(String, [String])]) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Circle().fill(accent).frame(width: 8, height: 8)
                Text(badge)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(accent)
            }
            ForEach(rows, id: \.0) { label, keys in
                HStack {
                    Text(label)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    HStack(spacing: 4) {
                        ForEach(keys, id: \.self) { k in
                            KeycapBadge(text: k, highlighted: false)
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(cardBg))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(accent.opacity(0.38), lineWidth: 1))
    }

    private func guideCard<Content: View>(title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(goldAccent)
                Text(title)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(goldAccent)
            }
            content()
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(cardBg))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(cardBorder, lineWidth: 1))
    }

    private func controlRow(label: String, keys: [String]) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
            Spacer()
            HStack(spacing: 5) {
                ForEach(keys, id: \.self) { key in
                    KeycapBadge(text: key, highlighted: false)
                }
            }
        }
    }

    private func moveItem(title: String, p1: [String], p2: [String], desc: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold))
                Spacer()
                Text("P1")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(goldAccent)
                ForEach(p1, id: \.self) { KeycapBadge(text: $0, highlighted: false) }
                Text("P2")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color(red: 0.94, green: 0.42, blue: 0.38))
                    .padding(.leading, 4)
                ForEach(p2, id: \.self) { KeycapBadge(text: $0, highlighted: false) }
            }
            Text(desc)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
    }
}

struct KeycapBadge: View {
    let text: String
    let highlighted: Bool

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(
                        highlighted
                            ? Color(red: 0.95, green: 0.77, blue: 0.36).opacity(0.24)
                            : Color(red: 0.22, green: 0.17, blue: 0.16)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(
                        highlighted
                            ? Color(red: 0.95, green: 0.77, blue: 0.36).opacity(0.75)
                            : Color.white.opacity(0.18),
                        lineWidth: 1
                    )
            )
            .shadow(color: .black.opacity(0.45), radius: 1, x: 0, y: 1.5)
            .foregroundStyle(highlighted ? Color(red: 0.98, green: 0.84, blue: 0.45) : Color(red: 0.97, green: 0.94, blue: 0.88))
    }
}

private struct StageJumpPillStyle: ButtonStyle {
    let gold: Color
    let isCoop: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 10.5, weight: .bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isCoop ? gold.opacity(configuration.isPressed ? 0.36 : 0.22) : Color.white.opacity(configuration.isPressed ? 0.18 : 0.09))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(isCoop ? gold.opacity(0.7) : Color.white.opacity(0.2), lineWidth: 1)
            )
            .foregroundStyle(isCoop ? gold : .white)
    }
}
