import Foundation
import TempleCore

/// Shared helper DSL for constructing clean 40x28 Forest Temple levels without coordinate mistakes.
/// Supports BOTH visual top-down ASCII maps (28 lines of 40 characters) AND explicit grid/world helpers.
///
/// ASCII Legend (each row must have 40 characters; line 0 is TOP row=27, line 27 is BOTTOM row=0):
///   `#` : .stone (solid mossy temple block)
///   `.` or ` ` : .empty
///   `/` : .slopeUpRight (45° rising left -> right)
///   `\` : .slopeUpLeft (45° rising right -> left)
///   `<` : .halfSlopeUpRightLow  (26.57° low half rising right)
///   `>` : .halfSlopeUpRightHigh (26.57° high half rising right)
///   `(` : .halfSlopeUpLeftHigh  (26.57° high half rising left, 32 on left -> 16 on right)
///   `)` : .halfSlopeUpLeftLow   (26.57° low half rising left, 16 on left -> 0 on right)
///   `[` : .ceilingBevelLeft
///   `]` : .ceilingBevelRight
///   `-` : .oneWayPlatform
///   `F` : .firePool (recessed lava pool in stone floor)
///   `W` : .waterPool (recessed water pool in stone floor)
///   `G` : .greenGooPool (recessed toxic green goo pool in stone floor)
public enum TempleLevelBuilder {
    public static func parseASCII(_ lines: [String]) -> [TileKind] {
        precondition(lines.count == TempleConstants.gridRows, "ASCII map must have exactly 28 rows, got \(lines.count)")
        var result = Array(repeating: TileKind.empty, count: TempleConstants.gridCols * TempleConstants.gridRows)

        for (visualIndex, rawLine) in lines.enumerated() {
            let rowFromBottom = (TempleConstants.gridRows - 1) - visualIndex
            let chars = Array(rawLine)
            precondition(chars.count == TempleConstants.gridCols, "Row \(visualIndex) must have 40 chars, got \(chars.count)")
            for (col, ch) in chars.enumerated() {
                let kind: TileKind
                switch ch {
                case "#": kind = .stone
                case "/", "／": kind = .slopeUpRight
                case "\\": kind = .slopeUpLeft
                case "<": kind = .halfSlopeUpRightLow
                case ">": kind = .halfSlopeUpRightHigh
                case "(": kind = .halfSlopeUpLeftHigh
                case ")": kind = .halfSlopeUpLeftLow
                case "[": kind = .ceilingBevelLeft
                case "]": kind = .ceilingBevelRight
                case "-": kind = .oneWayPlatform
                case "F": kind = .firePool
                case "W": kind = .waterPool
                case "G": kind = .greenGooPool
                default: kind = .empty
                }
                result[rowFromBottom * TempleConstants.gridCols + col] = kind
            }
        }
        return result
    }

    /// World bottom-center resting ON TOP of a solid floor tile at `floorRow` (so feet are at `(floorRow + 1) * 32`).
    public static func onFloor(col: Double, floorRow: Int) -> Vec2 {
        Vec2((col + 0.5) * TempleConstants.tileSize, Double(floorRow + 1) * TempleConstants.tileSize)
    }

    /// World center floating above `floorRow` by `heightTiles` (ideal for Red/Blue/Green gems).
    public static func gemPos(col: Double, floorRow: Int, heightTiles: Double = 1.15) -> Vec2 {
        Vec2((col + 0.5) * TempleConstants.tileSize, (Double(floorRow + 1) + heightTiles) * TempleConstants.tileSize)
    }

    /// World origin (bottom-left) at `(col * 32, row * 32)` for MovingPlatformSpec.
    public static func tileOrigin(col: Double, row: Double) -> Vec2 {
        Vec2(col * TempleConstants.tileSize, row * TempleConstants.tileSize)
    }

    /// Default warm atmospheric wall torches for a standard multi-tier chamber.
    public static func standardTorches(coords: [(Double, Double)]) -> [TorchSpec] {
        coords.map { TorchSpec(center: Vec2($0.0 * TempleConstants.tileSize, $0.1 * TempleConstants.tileSize)) }
    }
}
