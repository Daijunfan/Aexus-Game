import AppKit

struct HoboEdition: Equatable {
    let number: Int
    let english: String
    let chinese: String
    let year: Int
    let summary: String

    var id: String { "hobo\(number)" }
    var fullName: String { number == 1 ? "Hobo" : "Hobo \(number): \(english)" }

    static let all = [
        Self(number: 1, english: "Hobo", chinese: "街头", year: 2008, summary: "一场街头混战，从垃圾堆旁开始。"),
        Self(number: 2, english: "Prison Brawl", chinese: "监狱风云", year: 2009, summary: "从牢房打到大门，冲出重围。"),
        Self(number: 3, english: "Wanted", chinese: "通缉令", year: 2010, summary: "在追捕中夺取武器，逃出街区。"),
        Self(number: 4, english: "Total War", chinese: "全面战争", year: 2010, summary: "迎战装甲车与整支军队。"),
        Self(number: 5, english: "Space Brawls", chinese: "太空大战", year: 2011, summary: "登上外星飞船，从克隆体手中夺回招式。"),
        Self(number: 6, english: "Hell", chinese: "地狱", year: 2012, summary: "穿过恶魔的防线，直面撒旦。"),
        Self(number: 7, english: "Heaven", chinese: "天堂", year: 2012, summary: "从天堂之门打响系列的最终一战。")
    ]

    static func named(_ id: String) -> Self? { all.first { $0.id == id } }

    func image(_ name: String, at root: URL) -> NSImage? {
        NSImage(contentsOf: root.appendingPathComponent("editions/\(id)/\(name).png"))
    }

    // Sequence inputs are entered in order. Later episodes retain earlier combinations.
    private static let moveGroups = [
        "AAS 吐口水　SSA 喷鼻涕　AS 打嗝　SA 放屁　ASA 呕吐　SAS 排泄",
        "ASS 撒尿　ASAS 呕吐喷射　SASA 后方喷射",
        "AD 眼球攻击　SD 肚皮冲撞　ASD 舌鞭",
        "ADS 飞头　SDS 喷射冲撞　SAD 双向喷射",
        "",
        "ASW 火焰打嗝　SAW 火焰放屁　ASSA 水柱　SAWS 爆燃　ASWA 火焰呕吐",
        "AW 光环回旋　SDA 翅膀冲刺　ADW 圣光　SADW 终极喷射"
    ]

    private static let passwords = [
        ["HOTDOGS", "PARKLIFE", "PUSSYCAT", "SUPERHOBO"],
        ["DROPSOAP", "EXODUS", "PRISONBREAK", "MEGAHOBO"],
        ["BURGERS", "BOTTLES", "GUNS", "ULTRAHOBO"],
        ["HOTSHOTS", "WARBO", "CITYJUNGLE", "RAMBOHOBO"],
        ["BUBBLES", "ALIENFUN", "CLONEWARS", "SPACEHOBO"],
        ["HELLBOY", "DOOM", "POOP", "DOOMHOBO"],
        ["DIVINE", "HEAVENLY", "ALMIGHTY", "HOLYHOBO"]
    ]
    func progressLabel(_ mark: Int) -> String? {
        if mark == 4 { return "已标记通关" }
        guard (1...3).contains(mark) else { return nil }
        return "检查点 \(mark) · " + Self.passwords[number - 1][mark - 1]
    }
    var controls: String {
        var bindings = "方向键 / 十字键或左摇杆　移动；连续轻点两次横向方向可奔跑。\nA / X　出拳、拾取或使用物品。　S / Y 或 B　踢击。"
        if number >= 3 { bindings += "\nD / 右扳机　连招追加输入。" }
        if number >= 6 { bindings += "　W / 左扳机　连招追加输入。" }
        bindings += "\nP / Menu　游戏内暂停及已解锁招式。\nTab / 右肩键　选择菜单项；Shift-Tab / 左肩键　反向；回车 / A　确认。\nOptions 或同时按下双摇杆　打开顶栏操作；方向键切换，A 执行，B 返回。"
        let groups = Self.moveGroups.prefix(number).enumerated().compactMap { index, moves in
            moves.isEmpty ? nil : "第 \(index + 1) 部　\(moves)"
        }
        let unlock = number == 5 ? "本作需要击败克隆体，逐步夺回前四部招式。" : "招式随关卡解锁。按顺序输入下列字母。"
        let codes = Self.passwords[number - 1]
        let checkpoints = codes.prefix(3).enumerated().map { "检查点 \($0.offset + 1)　\($0.element)" }
        let passwords = checkpoints.joined(separator: "　／　") + "\n从开头使用已解锁招式　" + codes[3]
        return bindings + "\n\n" + unlock + "\n\n" + groups.joined(separator: "\n\n")
            + "\n\n续关密码（在游戏难度页输入）\n" + passwords
    }
}

struct HoboLaunchOptions {
    var edition: HoboEdition?
    var godMode = false
    var muted = false

    init(_ args: [String]) throws {
        if let index = args.firstIndex(of: "--edition") {
            guard args.indices.contains(index + 1), let found = HoboEdition.named(args[index + 1]) else {
                throw NSError(domain: "HoboLaunchOptions", code: 1, userInfo: [NSLocalizedDescriptionKey: "--edition requires hobo1 through hobo7"])
            }
            edition = found
        }
        if let index = args.firstIndex(of: "--mode") {
            guard args.indices.contains(index + 1), ["original", "god"].contains(args[index + 1]) else {
                throw NSError(domain: "HoboLaunchOptions", code: 1, userInfo: [NSLocalizedDescriptionKey: "--mode requires original or god"])
            }
            godMode = args[index + 1] == "god"
        }
        if args.contains("--god-mode") { godMode = true }
        if args.contains("--original") { godMode = false }
        muted = args.contains("--mute")
    }
}
