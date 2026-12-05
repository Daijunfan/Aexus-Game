import OldGamesArcadeCore

private let lateFlight: [Cartridge] = [
    Cartridge("pack05-13","闪亮银枪","Radiant Silvergun","飞行射击",
              "方向键移动，主键射击。轻点副键轮换直射、追踪和散射，长按副键后松开使用光剑。连续击破同色敌机提高得分。",
              make: { SilvergunMission($0) }, demo: { frame in
                  var held: Set<Button> = [.action]
                  if frame < 27 { held.insert(.right) }
                  if (36..<53).contains(frame) { held.insert(.left) }
                  if frame == 30 || (62..<93).contains(frame) { held.insert(.alt) }
                  return InputFrame(held:held, pressed:frame == 30 ? [.alt] : [])
              }),
    Cartridge("pack05-14","旋转太阳","Gyruss","飞行射击",
              "左右绕轨，主键向中心开火。按住上或副键进入内轨，接取金色卫星获得双炮。击退每个星球的两支舰队。",
              make: { GyrussOrbit($0) }, demo: { frame in
                  var held: Set<Button> = [.action]
                  if (24..<49).contains(frame) { held.insert(.right) }
                  if (52..<85).contains(frame) { held.insert(.up); held.insert(.left) }
                  return InputFrame(held:held, pressed:frame == 0 ? [.action] : [])
              }),
    Cartridge("pack05-15","威虎战机","Varth","飞行射击",
              "方向键移动，主键射击，拾取 P 安装护卫舱。副键切换前置火力与自动挡弹。按住副键再按下，耗半槽炸弹清屏。",
              make: { VarthConvoy($0) }, demo: { frame in
                  var held: Set<Button> = [.action]
                  if frame < 29 { held.insert(.up) }
                  if (36..<57).contains(frame) { held.insert(.right) }
                  if (67..<78).contains(frame) { held.insert(.alt) }
                  let pressed: Set<Button> = frame == 67 ? [.alt] : frame == 75 ? [.down] : []
                  return InputFrame(held:held,pressed:pressed)
              })
]

public enum Pack05Games {
    public static let all: [Cartridge] = earlyFlight + middleFlight + bossFlight + lateFlight
}
