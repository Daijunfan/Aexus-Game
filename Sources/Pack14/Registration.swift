import OldGamesArcadeCore

public enum Pack14Games {
    private static let tabletop: [Cartridge] = [
        Cartridge("pack14-13", "激光镜阵", "Laser Maze", "方块拼图",
                  "点击镜片或用方向键选择、动作键旋转。光束须经过每颗感应珠后到达金环。限次内完成。",
                  make: { LaserMaze($0) }, demo: { tick in
                      if tick == 12 { return InputFrame(pressed: [.click], x: 244, y: 179) }
                      return InputFrame()
                  }),
        Cartridge("pack14-14", "独立钻石棋", "Peg Solitaire", "方块拼图",
                  "点击棋子再点隔一子的空穴，横竖跳吃直到仅余一子。方向键与动作键也可选点，副键可悔棋。",
                  make: { PegSolitaire($0) }, demo: { tick in
                      if tick == 8 { return InputFrame(pressed: [.click], x: 348, y: 231) }
                      if tick == 37 { return InputFrame(pressed: [.click], x: 250, y: 231) }
                      return InputFrame()
                  }),
        Cartridge("pack14-15", "河内塔", "Tower of Hanoi", "方块拼图",
                  "将所有盘移到右柱，每次只搬顶盘，大盘不能压小盘。点击两柱或左右选柱配合动作键，副键悔棋。",
                  make: { TowerOfHanoi($0) }, demo: { tick in
                      let x: Double
                      switch tick {
                      case 8, 49: x = 189
                      case 24, 82: x = 771
                      case 66, 99: x = 480
                      default: return InputFrame()
                      }
                      return InputFrame(pressed: [.click], x: x, y: 322)
                  })
    ]

    public static let all: [Cartridge] = SliderGames.all + NetworkGames.all + PhysicalGames.all + tabletop
}
