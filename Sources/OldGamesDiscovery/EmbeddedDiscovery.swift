import Foundation
import OldGamesArcade
import OldGamesCore

enum EmbeddedDiscovery {
    static let genres: [GameCategory] = [.shooting,.fighting,.fighting,.platformer,.shooting,.towerDefense,.towerDefense,.retroClassics,.puzzle,.reaction,.board,.board,.puzzle,.puzzle,.puzzle,.sports,.racing,.dungeon,.simulation,.rhythm]
    // These mixed-genre packs are distribution units. Browse by the game's actual rules.
    static let genreOverrides: [String: GameCategory] = [
        "pack01-10": .retroClassics, "pack07-02": .retroClassics, "pack07-03": .shooting,
        "pack07-04": .shooting, "pack09-04": .platformer, "pack09-08": .sports,
        "pack09-09": .racing, "pack10-07": .shooting, "pack10-12": .sports,
        "pack17-03": .reaction, "pack20-11": .reaction, "pack20-13": .fighting,
        "pack20-14": .puzzle, "pack20-15": .puzzle
    ]
    static let twoPlayerTitles: Set<String> = [
        "pack01-02", "pack03-03", "pack04-02", "pack04-15", "pack07-03", "pack07-07",
        "pack08-03", "pack08-10", "pack10-14", "pack16-01", "pack16-03", "pack16-08",
        "pack16-15", "pack20-13"
    ]
    static let games: [DiscoveredGame] = ArcadeLibrary.all.compactMap { item in
        guard let pack = Int(item.id.dropFirst(4).prefix(2)), genres.indices.contains(pack-1),
              let entry = ArcadeLibrary.entriesByID[item.id] else { return nil }
        let colors = ["#FF734F","#CB8AFF","#5DD6BC","#64ADFF","#FFD06B"]
        let pinyin = entry.title.applyingTransform(.toLatin,reverse:false)?.folding(options:.diacriticInsensitive,locale:nil) ?? ""
        let initial = pinyin.split(separator:" ").compactMap(\.first).map(String.init).joined()
        let alias: [String:String] = ["pack06-01":"PVZ 植僵","pack05-01":"雷电 Raiden","pack14-01":"俄方 Tetris","pack08-01":"小精灵 Pacman","pack02-02":"KOF 拳皇","pack01-02":"魂斗羅","pack15-02":"Bust-a-Move","pack11-03":"西洋棋","pack11-04":"象棋 中国象棋","pack09-03":"挖金矿"]
        var tags = [item.category,entry.english,pinyin.replacingOccurrences(of:" ",with:""),initial,alias[item.id] ?? ""]
        if ["pack02-01","pack02-02","pack03-01","pack03-02","pack04-03","pack06-01","pack06-02","pack06-03","pack07-01","pack09-03","pack16-01","pack19-02","pack20-13"].contains(item.id) { tags.append("4399 经典") }
        if pack == 2 || twoPlayerTitles.contains(item.id) { tags.append("双人同屏") }
        let hue = colors[(pack-1)%colors.count]
        return DiscoveredGame(id:item.id,title:entry.title,subtitle:entry.english,tagline:entry.goal,
                              editorialSummary:entry.goal+"。"+item.instructions,architectureHighlights:[],
                              releaseYear:2026,version:"2.0",developer:"Old Games Arcade",engineBadge:"Swift 6 · CoreGraphics",
                              category:genreOverrides[item.id] ?? genres[pack-1],tags:tags,playersBadge:tags.contains("双人同屏") ? "1–2 Players":"1 Player",
                              frameRateBadge:"120 Hz",accentHex:hue,secondaryAccentHex:"#5BC9CF",
                              heroPaletteHexes:["#112639","#193B4C",hue],
                              sourceDirectoryPath:HubConstants.defaultGamesRootPath+"/old-games-hub/Sources/Pack"+String(format:"%02d",pack),
                              appBundleName:HubConstants.appBundleName,installState:.embedded,
                              controls:[GameControlBinding(action:item.instructions,keyboard:"← ↑ → ↓ · Z · X · 鼠标",controller:"D-pad · A · B")],
                              cliExamples:["old-games launch "+item.id,"old-games snapshot-game "+item.id+" --out preview.png"],
                              isFeaturedHero:item.id.hasSuffix("-01"))
    }
}
