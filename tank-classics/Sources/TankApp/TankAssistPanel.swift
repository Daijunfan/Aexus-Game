import AppKit
import SwiftUI
import TankCore

@MainActor
final class AssistState: ObservableObject {
    @Published var enabled: Set<String> = []
    @Published var currentStage = 0
    @Published var pendingStage = 0
    @Published var message = ""
    var toggle: ((String, Bool) -> Void)?
    var jump: ((Int) -> Void)?
}

enum AssistPage: Hashable {
    case keys, cheats
    var title: String { self == .keys ? "操控指南" : "实时秘籍" }
    var symbol: String { self == .keys ? "keyboard" : "slider.horizontal.3" }
}

final class TankAssistPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(game: TankGame, page: AssistPage, state: AssistState) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 422, height: 552),
                   styleMask: [.titled, .closable, .nonactivatingPanel, .resizable, .utilityWindow],
                   backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        title = "\(page.title) · \(game.title)"
        minSize = NSSize(width: 375, height: 320)
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = true
        collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        contentView = NSHostingView(rootView: TankAssistView(game: game, page: page, state: state))
    }
}

struct TankAssistView: View {
    let game: TankGame
    let page: AssistPage
    @ObservedObject var state: AssistState
    var capture = false
    private let accent = Color(red: 1, green: 0.73, blue: 0.34)
    private let cardColor = Color(white: 1, opacity: 0.055)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 13) {
                Image(systemName: page.symbol).font(.title2).foregroundStyle(accent)
                    .frame(width: 40, height: 40).background(accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 5) {
                    Text(page.title).font(.title2.bold())
                    Text(game.fullName).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
            }.padding(20)
            Divider()
            scrolling {
                VStack(alignment: .leading, spacing: 12) {
                    if page == .keys {
                        ForEach(Array(game.controls.enumerated()), id: \.offset) { _, row in
                            card(row.player) {
                                binding("移动", row.move)
                                binding("开火", row.fire)
                                if !row.extra.isEmpty { Text(row.extra).font(.callout).foregroundStyle(.secondary) }
                            }
                        }
                        card("手柄") {
                            Text(game.id == "tank-trouble" ? "1、2 号手柄使用十字键或左摇杆移动，A / X 开火。3 号手柄移动鼠标指针，A / X 点击。" : (game.runtime == .nes ? "十字键或左摇杆移动，A / X 主炮，B / Y 副炮。Menu 开始，Options 选择。" : "十字键或左摇杆移动。鼠标瞄准类游戏可用右摇杆移动指针，A / X 开火。"))
                                .font(.callout)
                        }
                    } else {
                        card("本局开关") {
                            ForEach(game.liveOptions) { option in
                                HStack {
                                    Text(option.title)
                                    Spacer()
                                    let on = state.enabled.contains(option.id)
                                    Button { state.toggle?(option.id, !on) } label: {
                                        Capsule().fill(on ? accent : Color.white.opacity(0.20))
                                            .frame(width: 33, height: 19)
                                            .overlay(alignment: on ? .trailing : .leading) {
                                                Circle().fill(Color.white).frame(width: 15, height: 15).padding(2)
                                            }
                                    }.buttonStyle(.plain).accessibilityLabel(option.title).accessibilityValue(on ? "开" : "关")
                                }.frame(minHeight: 23)
                            }
                        }
                        if game.stageLimit > 0 {
                            card("直达关卡") {
                                Text(state.pendingStage > 0 ? "待进入第 \(state.pendingStage) 关" : "进入战斗后跳转，保留当前玩家与生命。")
                                    .font(.caption).foregroundStyle(.secondary)
                                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                                    ForEach(1...game.stageLimit, id: \.self) { number in
                                        Button { state.jump?(number) } label: {
                                            Text(String(format: "%02d", number)).font(.system(.callout, design: .monospaced))
                                                .frame(maxWidth: .infinity, minHeight: 23)
                                                .background(number == state.currentStage ? accent.opacity(0.28) : cardColor, in: RoundedRectangle(cornerRadius: 5))
                                        }.buttonStyle(.plain).accessibilityLabel("第 \(number) 关")
                                    }
                                }
                            }
                        }
                        if !state.message.isEmpty { Text(state.message).font(.callout).foregroundStyle(accent) }
                    }
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color(red: 0.095, green: 0.115, blue: 0.112))
        .foregroundStyle(.white).tint(accent).environment(\.colorScheme, .dark)
    }

    @ViewBuilder private func scrolling<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if capture { content(); Spacer(minLength: 0) } else { ScrollView { content() } }
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(.headline, design: .rounded)).foregroundStyle(accent)
            content()
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
          .background(cardColor, in: RoundedRectangle(cornerRadius: 12))
    }

    private func binding(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Text(label).font(.caption).foregroundStyle(.secondary).frame(width: 31, alignment: .leading)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    ForEach(Array(value.split(separator: " ").enumerated()), id: \.offset) { _, word in
                        Text(String(word)).font(.system(.callout, design: .monospaced))
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 5))
                    }
                }.fixedSize()
                Text(value).font(.system(.callout, design: .monospaced)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
