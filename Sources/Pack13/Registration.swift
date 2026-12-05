import OldGamesArcadeCore

private enum Pack13LastThree {
    static let games: [Cartridge] = [
        Cartridge("pack13-13", "水塘", "Hitori", "数字逻辑",
                  "点击涂黑，右键圈白。同行列不重数，墨格互不共边，白格全部相通。方向键移格，主键涂黑，副键检验。",
                  make: { Hitori13($0) }, demo: { tick in
                      switch tick {
                      case 5: return InputFrame(pressed: [.click], x: 302, y: 128)
                      case 42: return InputFrame(pressed: [.secondary], x: 379, y: 128)
                      case 81: return InputFrame(pressed: [.click], x: 147, y: 215)
                      default: return InputFrame()
                      }
                  }),
        Cartridge("pack13-14", "猜色密码", "Mastermind", "数字逻辑",
                  "用色钮填满一行后提交。金点为同色同位，白点为同色异位。左右选位，上下换色，主键提交。",
                  make: { Mastermind13($0) }, demo: { tick in
                      switch tick {
                      case 5: return InputFrame(pressed: [.click], x: 645, y: 180)
                      case 19: return InputFrame(pressed: [.click], x: 732, y: 180)
                      case 37: return InputFrame(pressed: [.click], x: 819, y: 180)
                      case 52: return InputFrame(pressed: [.click], x: 645, y: 239)
                      case 78: return InputFrame(pressed: [.action])
                      default: return InputFrame()
                      }
                  }),
        Cartridge("pack13-15", "二十四点", "24 Game", "数字逻辑",
                  "按先后选两张牌和运算符。合并三次得到 24，每张原始牌恰用一次。左右移牌，上下换符，主键取牌，副键撤回。",
                  make: { TwentyFour13($0) }, demo: { tick in
                      switch tick {
                      case 6: return InputFrame(pressed: [.click], x: 117, y: 211)
                      case 25: return InputFrame(pressed: [.click], x: 311, y: 367)
                      case 48: return InputFrame(pressed: [.click], x: 276, y: 211)
                      case 82: return InputFrame(pressed: [.click], x: 403, y: 212)
                      default: return InputFrame()
                      }
                  })
    ]
}

public enum Pack13Games {
    public static let all: [Cartridge] = P13FeedbackLibrary.dress(
        LogicA.games + LogicB.games + LogicC.games + Pack13LastThree.games
    )
}
