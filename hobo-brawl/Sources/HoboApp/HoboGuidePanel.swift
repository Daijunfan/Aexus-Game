import AppKit
import SwiftUI

@MainActor
final class HoboGuidePanelController: NSWindowController {
    private var edition: HoboEdition
    init(edition: HoboEdition) {
        self.edition = edition
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 430, height: 720),
                            styleMask: [.titled, .closable, .resizable, .utilityWindow, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.title = "键位与出招表"
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        super.init(window: panel)
        panel.contentView = NSHostingView(rootView: HoboGuideView(edition: edition))
        panel.minSize = NSSize(width: 360, height: 440)
        panel.setFrameAutosaveName("HoboBrawl.GuidePanel")
    }
    @available(*, unavailable) required init?(coder: NSCoder) { nil }
    func update(edition: HoboEdition) {
        self.edition = edition
        window?.contentView = NSHostingView(rootView: HoboGuideView(edition: edition))
    }
}

private struct HoboGuideView: View {
    let edition: HoboEdition
    private var groups: [(String, String)] {
        HoboEdition.moveGroups.prefix(edition.number).enumerated().compactMap { index, value in
            value.isEmpty ? nil : ("第 \(index + 1) 部", value)
        }
    }
    private var combos: [(String, String)] {
        groups.flatMap { section, line in
            line.split(separator: "　").compactMap { item in
                let pair = item.split(separator: " ", maxSplits: 1)
                guard pair.count == 2 else { return nil }
                return (String(pair[0]), String(pair[1]))
            }
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("HOBO BRAWL  ·  GUIDE").font(.caption.weight(.bold)).tracking(1.4).foregroundStyle(.secondary)
                    Text("Hobo \(edition.number)  ·  \(edition.chinese)").font(.system(size: 27, weight: .bold, design: .rounded))
                    Text(edition.fullName + "  ·  " + String(edition.year)).font(.subheadline).foregroundStyle(.secondary)
                    Text(edition.summary).font(.callout).foregroundStyle(.secondary)
                }
                guideCard("键盘操作", subtitle: "KEYBOARD") {
                    mapping("方向键", "移动 · 连续轻点左右键奔跑")
                    mapping("A", "出拳、拾取或使用物品")
                    mapping("S", "踢击")
                    if edition.number >= 3 { mapping("D", "连招追加输入") }
                    if edition.number >= 6 { mapping("W", "连招追加输入") }
                    mapping("P", "原作暂停 / 已解锁招式")
                    mapping("Tab / ⇧Tab", "菜单正向 / 反向选择")
                    mapping("Return", "菜单确认")
                }
                guideCard("手柄操作", subtitle: "GAMEPAD · XBOX") {
                    mapping("十字键 / 左摇杆", "移动")
                    mapping("X", "出拳、拾取或使用物品")
                    mapping("Y", "踢击")
                    mapping("右扳机", "连招追加输入（第 3 部起）")
                    if edition.number >= 6 { mapping("左扳机", "连招追加输入") }
                    mapping("Menu", "原作暂停")
                    mapping("LB / RB", "菜单反向 / 正向选择")
                    mapping("A", "菜单确认")
                }
                guideCard("本作连招", subtitle: "COMBO BOOK") {
                    if edition.number == 5 {
                        Text("击败克隆体以逐步夺回前四部招式。").font(.callout).foregroundStyle(.secondary)
                    } else {
                        Text("按顺序输入按键；招式会随关卡解锁。").font(.callout).foregroundStyle(.secondary)
                    }
                    ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                        Text(group.0).font(.caption.weight(.bold)).foregroundStyle(.secondary).padding(.top, 4)
                        ForEach(group.1.split(separator: "　").map(String.init), id: \.self) { item in
                            let pair = item.split(separator: " ", maxSplits: 1)
                            if pair.count == 2 {
                                HStack(spacing: 10) {
                                    HStack(spacing: 4) {
                                        ForEach(Array(pair[0]).indices, id: \.self) { index in
                                            Text(String(Array(pair[0])[index]))
                                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                                .frame(width: 27, height: 25)
                                                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary, lineWidth: 1))
                                        }
                                    }
                                    Spacer(minLength: 4)
                                    Text(String(pair[1])).font(.callout.weight(.medium))
                                }.padding(.vertical, 3)
                            }
                        }
                    }
                }
                guideCard("关卡检查点与续关密码", subtitle: "STAGE PASSWORDS") {
                    ForEach(0..<4, id: \.self) { index in
                        HStack {
                            Text(index == 3 ? "全招式解锁" : "检查点 \(index + 1)").font(.callout)
                            Spacer()
                            Text(HoboEdition.passwords[edition.number - 1][index])
                                .font(.system(.body, design: .monospaced).weight(.bold))
                            Button { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(HoboEdition.passwords[edition.number - 1][index], forType: .string) } label: {
                                Image(systemName: "doc.on.doc")
                            }.buttonStyle(.plain).help("复制密码")
                        }.padding(.vertical, 4)
                    }
                    Text("在游戏难度选择页输入密码继续。").font(.caption).foregroundStyle(.secondary)
                }
            }.padding(22)
        }.background(Color(nsColor: .windowBackgroundColor))
    }
    @ViewBuilder private func guideCard<Content: View>(_ title: String, subtitle: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline)
                Spacer()
                Text(subtitle).font(.caption2.weight(.bold)).tracking(1).foregroundStyle(.tertiary)
            }
            content()
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.07), lineWidth: 1))
    }
    private func mapping(_ key: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(key).font(.system(.callout, design: .monospaced).weight(.bold))
                .padding(.horizontal, 8).padding(.vertical, 5)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
            Text(detail).font(.callout)
            Spacer(minLength: 0)
        }
    }
}
