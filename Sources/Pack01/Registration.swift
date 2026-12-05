import OldGamesArcadeCore

public enum Pack01Games {
    public static let all: [Cartridge] = Frontline.games + Midway.games + AfterHours.games + [
        P01AlienCard.card,
        P01ThunderCard.card,
        P01BionicCard.card
    ]
}
