import Foundation
import OldGamesArcadeCore

struct CampaignChimes {
    private var pending: [ArcadeTone] = []
    mutating func emit(_ frequency: Double, _ duration: Double, _ voice: Int) {
        guard pending.count < 8 else { return }
        pending.append(ArcadeTone(frequency,duration,0.14,voice))
    }
    mutating func take() -> [ArcadeTone] {
        let events = pending
        pending.removeAll(keepingCapacity:true)
        return events
    }
}

enum CampaignArt {
    static func sprite(_ c: Canvas, _ x: Double, _ feet: Double, _ scale: Double,
                       _ rows: [String], _ colors: [UInt32], flip: Bool = false) {
        let height = Double(rows.count) * scale
        for (row, pattern) in rows.enumerated() {
            let pixels = Array(pattern.utf8)
            for (column, pixel) in pixels.enumerated() where pixel >= 49 {
                let index = Int(pixel) - 49
                guard colors.indices.contains(index) else { continue }
                let visualColumn = flip ? pixels.count - column - 1 : column
                let px = x + (Double(visualColumn) - Double(pixels.count) * 0.5) * scale
                c.rect(px, feet - height + Double(row) * scale, scale, scale, colors[index])
            }
        }
    }

    static let sword = ["...111....","..11211...","..2332..4.","..323...4.",".55555.44.","353552.4..","..555.22..","..555.....",".66.66...."]
    static let knight = ["...111....","..11211...","..2222..4.","..1331..4.",".55555.44.","565555.4..","66655222..",".6655.....","..6.66...."]
    static let mage = ["....11....","...121....","..12221...","11111111.4","...331...4","..22222..4",".222522334","..22522..4",".2222222.4"]
    static let bow = ["....11....","..11121...","..22221.4.","..333...54",".66666...4","3622663344","..6626..4.","..6626.4..","..5..5...."]
    static let beast = ["...1...1..","..111111..",".11211211.","1113333111",".11141111.","..111111..","..55..55.."]
    static let lord = [".1...2...1.",".11.222.11.","..1111111..","..1331331..",".111411111.","11222222211","11221212211","..2222222..",".111...111."]
    static let pine = ["....1....","...212...","..21112..",".2111112.","..22112..",".2211112.","211111112","....33...","....33..."]

    static func meter(_ c: Canvas, _ x: Double, _ y: Double, _ w: Double, _ value: Double, _ tint: UInt32) {
        c.rect(x,y,w,8,0x161e29)
        c.rect(x,y,w * max(0,min(1,value)),8,tint)
    }
    static func ending(_ c: Canvas, _ outcome: Outcome, _ win: String, _ loss: String) {
        guard outcome != .playing else { return }
        c.rect(0,0,960,540,0x07101b,0.62)
        c.rect(260,195,440,144,0xe2c787)
        c.rect(263,198,434,138,0x192434)
        c.text(outcome == .won ? win : loss,294,224,28,0xffedb8)
        c.text("R 重开本关   ·   回车继续",294,285,18,0xaed9da)
    }
}

enum P18D {
    static let games: [Cartridge] = [
        Cartridge("pack18-13","伊苏","Ys","地牢与角色扮演","方向键移动。偏半个身位从侧面撞击，击破哨兵并突破封印。泉边静立可回血，副键用药。",make:{ YsSanctuary($0) },demo:{ tick in
            InputFrame(held: tick < 12 ? [.up] : [.right])
        }),
        Cartridge("pack18-14","小小英雄","Half-Minute Hero","地牢与角色扮演","方向键沿路行军。战斗自动挥剑，主键冲锋或进城购物，副键在村庄献金回溯三十秒。",make:{ MinuteQuest($0) },demo:{ tick in
            InputFrame(held:[.right], pressed: tick == 38 || tick == 72 ? [.action] : [])
        }),
        Cartridge("pack18-15","光明力量","Shining Force","地牢与角色扮演","方向键选格，主键确认移动或攻击，副键取消或原地待机。也可点击格子。弓手隔格射击，祭司治疗友军。",make:{ ForceBattle($0) },demo:{ tick in
            switch tick {
            case 2,24,48: return InputFrame(pressed:[.action])
            case 9,16: return InputFrame(pressed:[.right])
            default: return InputFrame()
            }
        })
    ]
}
