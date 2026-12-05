import OldGamesArcadeCore

enum P13Art {
    static func page(_ c: Canvas, _ title: String, _ subtitle: String, _ accent: UInt32, _ level: Int) {
        c.rect(0, 0, 960, 540, 0x101925)
        for index in 0..<27 {
            let x = Double(index) * 44
            c.line(x, 64, x - 170, 517, 1, 0x182432, 0.55)
        }
        c.rect(0, 0, 960, 62, 0x172534)
        c.rect(24, 13, 4, 36, accent)
        c.text(title, 40, 4, 26, 0xf4f1e5)
        c.text(subtitle, 41, 38, 12, 0xb9c9d5)
        c.rect(808, 14, 128, 32, 0x0e1923)
        c.circle(824, 30, 4, accent)
        c.text("LEVEL   " + String(level), 838, 20, 15, 0xe0e7e8)
        c.rect(0, 61, 960, 1, accent, 0.52)
        c.rect(0, 518, 960, 22, 0x101925)
        c.rect(24, 520, 912, 1, accent, 0.25)
        for k in 0..<3 {
            c.rect(24 + Double(k) * 9, 528, 5, 3, accent, 0.45 + Double(k) * 0.18)
        }
    }

    static func result(_ c: Canvas, _ outcome: Outcome, _ detail: String) {
        guard outcome != .playing else { return }
        let success = outcome == .won
        let ink: UInt32 = success ? 0x87e1b3 : 0xff9981
        c.rect(490, 183, 432, 140, ink)
        c.rect(492, 185, 428, 136, 0x182735)
        c.rect(508, 204, 5, 47, ink)
        c.text(success ? "挑战完成" : "本局结束", 529, 197, 29, 0xf6f0da)
        c.text(detail, 529, 247, 15, 0xdce6eb)
        c.text("回车继续　·　R 重开　·　1 / 2 / 3 选关", 529, 286, 14, ink)
    }
}
