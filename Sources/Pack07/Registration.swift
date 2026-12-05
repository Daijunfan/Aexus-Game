import OldGamesArcadeCore

public enum Pack07Games {
    public static let all: [Cartridge] = (
        ArmyCards.all
        + ArmoredCards.all
        + WorldCards.all
        + [GroveCard.card, NanoCard.card, ArchonCard.card]
    ).sorted { $0.id < $1.id }
}
