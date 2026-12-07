import Foundation

extension DiscoveredGame {
    private static let bilingualSearchAliases: [String: [String]] = [
        "super-mario": ["超级马里奥", "马里奥", "超级玛丽", "红白机", "nes", "fc", "smb", "mario", "chaojimaliao"],
        "mario-combat": ["马里奥战斗", "马里奥格斗", "任天堂大乱斗", "super smash flash", "mario", "maliao"],
        "plants-vs-zombies": ["植物大战僵尸", "植僵", "原版", "年度版", "pvz", "popcap", "塔防", "zhiwudazhanjiangshi"],
        "pvz-hybrid": ["植物大战僵尸杂交版", "杂交版", "植僵杂交", "pvz", "hybrid", "塔防"],
        "pvz-fusion": ["植物大战僵尸融合版", "融合版", "植僵融合", "pvz", "fusion", "塔防"],
        "pvz-2": ["植物大战僵尸2", "植僵2", "奇妙时空之旅", "pvz2", "pvz", "塔防"],
        "hobo-brawl": ["无敌流浪汉", "流浪汉", "4399", "hobo", "横版打斗", "wudiliulanghan"],
        "dad-n-me": ["狂扁小豆丁", "狂扁小朋友", "小豆丁", "紫色肌肉男", "newgrounds", "kuangbian"],
        "flash-brawlers": ["横版打斗", "闪客快打", "火柴人", "狂暴", "格斗合集", "flash"],
        "fireboy-watergirl": ["森林冰火人", "冰火人", "双人迷宫", "神庙", "双人合作", "binghuoren"],
        "duo-zombie-heroes": ["双人打僵尸", "僵尸危机", "boxhead", "双人合作", "shuangrendajiangshi"],
        "double-edged-game": ["双刃战士", "双刃", "斯巴达", "nitrome", "双人合作", "shuangrenzhanshi"],
        "tank-classics": ["坦克大战", "90坦克", "battle city", "毁灭坦克", "泡泡坦克", "双人坦克", "tankedazhan"],
        "mini-warriors": ["小小军团", "军团战争", "策略战争", "triniti", "xiaoxiaojuntuan"],
        "pirate-legion-treasure": ["海盗军团", "海盗宝藏", "mutiny", "nitrome", "双人策略", "haidao"],
        "hammer-of-thor": ["雷神之锤", "索尔之锤", "奇幻守城", "僵尸防线", "thor", "leishen"],
        "run-and-gun-classics": ["魂斗罗", "合金弹头", "横版射击", "contra", "metal slug", "hundouluo"]
    ]

    public func matchesLibraryQuery(_ query: String) -> Bool {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return true }

        let seriesNames = matchedSeries.flatMap { [$0.displayTitle, $0.englishSubtitle, $0.rawValue] }
        let aliases = Self.bilingualSearchAliases[id.lowercased()] ?? []
        let fields = (
            [
                id,
                title,
                subtitle,
                tagline,
                editorialSummary,
                developer,
                engineBadge,
                playersBadge,
                category.displayTitle,
                category.rawValue,
                String(releaseYear)
            ] + tags + seriesNames + aliases
        ).map { $0.lowercased() }

        return words.allSatisfy { word in
            if fields.contains(where: { $0.contains(word) }) {
                return true
            }
            guard word.count >= 3 else { return false }
            return [title.lowercased(), subtitle.lowercased(), id.lowercased()].contains { field in
                var remaining = field[...]
                for character in word {
                    guard let at = remaining.firstIndex(of: character) else { return false }
                    remaining = remaining[remaining.index(after: at)...]
                }
                return true
            }
        }
    }
}
