@_exported import OldGamesArcadeCore
import Pack01
import Pack02
import Pack03
import Pack04
import Pack05
import Pack06
import Pack07
import Pack08
import Pack09
import Pack10
import Pack11
import Pack12
import Pack13
import Pack14
import Pack15
import Pack16
import Pack17
import Pack18
import Pack19
import Pack20

public enum ArcadeLibrary {
    public static let packs: [[Cartridge]] = [
        Pack01Games.all,
        Pack02Games.all,
        Pack03Games.all,
        Pack04Games.all,
        Pack05Games.all,
        Pack06Games.all,
        Pack07Games.all,
        Pack08Games.all,
        Pack09Games.all,
        Pack10Games.all,
        Pack11Games.all,
        Pack12Games.all,
        Pack13Games.all,
        Pack14Games.all,
        Pack15Games.all,
        Pack16Games.all,
        Pack17Games.all,
        Pack18Games.all,
        Pack19Games.all,
        Pack20Games.all
    ]
    public static let all = packs.flatMap { $0 }
    public static func game(_ id: String) -> Cartridge? { all.first { $0.id == id } }
}
