import Foundation

extension DiscoveredGame {
    public func matchesLibraryQuery(_ query: String) -> Bool {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        let fields = ([id,title,subtitle,tagline,developer,engineBadge,category.displayTitle] + tags).map { $0.lowercased() }
        return words.allSatisfy { word in
            if fields.contains(where: { $0.contains(word) }) { return true }
            guard word.count >= 3 else { return false }
            return [title.lowercased(),subtitle.lowercased()].contains { field in
                var remaining = field[...]
                for character in word {
                    guard let at = remaining.firstIndex(of:character) else { return false }
                    remaining = remaining[remaining.index(after:at)...]
                }
                return true
            }
        }
    }
}
