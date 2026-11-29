import Foundation

/// Fast, diacritic- and case-insensitive search and ranking engine for city, time zone,
/// and region pickers. Prioritizes exact, prefix, word-prefix, acronym, and substring
/// matches before multi-field and fuzzy subsequence matches so targets appear in as few
/// keystrokes as possible.
public enum PickerSearchEngine {
    /// Filters and ranks `items` by relevance to `query`.
    /// When `query` is empty or whitespace-only, returns `items` in their original order.
    public static func rank<Item>(
        items: [Item],
        query: String,
        title: (Item) -> String,
        secondaryText: (Item) -> String
    ) -> [Item] {
        let trimmedQuery = normalize(query).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return items }

        let rawTokens = trimmedQuery
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        let wordTokens = tokenize(trimmedQuery)
        let compactQuery = wordTokens.joined()

        var scored: [(item: Item, score: Int, index: Int)] = []
        scored.reserveCapacity(items.count)

        for (index, item) in items.enumerated() {
            if let score = scoreItem(
                title: title(item),
                secondaryText: secondaryText(item),
                trimmedQuery: trimmedQuery,
                rawTokens: rawTokens,
                wordTokens: wordTokens,
                compactQuery: compactQuery
            ) {
                scored.append((item, score, index))
            }
        }

        scored.sort { lhs, rhs in
            if lhs.score != rhs.score {
                return lhs.score > rhs.score
            }
            return lhs.index < rhs.index
        }

        return scored.map(\.item)
    }

    private static func scoreItem(
        title: String,
        secondaryText: String,
        trimmedQuery: String,
        rawTokens: [String],
        wordTokens: [String],
        compactQuery: String
    ) -> Int? {
        let normTitle = normalize(title)
        let titleWords = tokenize(normTitle)
        let titleCompact = titleWords.joined()
        let titleAcronym = String(titleWords.compactMap(\.first))

        // 1. Exact title match (including spaceless, e.g. "newyork" -> "New York")
        if normTitle == trimmedQuery || (!compactQuery.isEmpty && titleCompact == compactQuery) {
            return 10_000
        }

        // 2. Title prefix match (e.g. "new" -> "New York", "New Salem")
        if normTitle.hasPrefix(trimmedQuery) || (!compactQuery.isEmpty && titleCompact.hasPrefix(compactQuery)) {
            return 9_000 - min(normTitle.count, 500)
        }

        // 3. Title word-prefix match (e.g. "new y", "york", "angeles")
        if !wordTokens.isEmpty {
            if tokensMatchPrefixesInOrder(wordTokens, against: titleWords) {
                return 8_500 - min(normTitle.count, 500)
            }
            if tokensMatchPrefixesAnyOrder(wordTokens, against: titleWords) {
                return 7_800 - min(normTitle.count, 500)
            }
        }

        // 4. Title acronym / initialism match (e.g. "ny" -> "New York", "la" -> "Los Angeles")
        if compactQuery.count >= 2, titleWords.count >= 2 {
            if titleAcronym == compactQuery {
                return 7_600 - min(normTitle.count, 500)
            }
            if titleAcronym.hasPrefix(compactQuery) {
                return 7_200 - min(normTitle.count, 500)
            }
        }

        // 5. Title substring match
        if normTitle.contains(trimmedQuery) || (!compactQuery.isEmpty && titleCompact.contains(compactQuery)) {
            return 6_000 - min(normTitle.count, 500)
        }

        // 6. Multi-field match across title + secondaryText (ID, UTC offset, zone name, abbreviation)
        let normSecondary = normalize(secondaryText)
        let combinedRaw = "\(normTitle) \(normSecondary)"

        if !rawTokens.isEmpty, rawTokens.allSatisfy({ combinedRaw.contains($0) }) {
            let secondaryWords = tokenize(normSecondary)
            let hasWordPrefixInSecondary = !wordTokens.isEmpty && wordTokens.allSatisfy { token in
                (titleWords + secondaryWords).contains { $0.hasPrefix(token) }
            }
            return (hasWordPrefixInSecondary ? 4_500 : 3_500) - min(normTitle.count, 500)
        }

        if !wordTokens.isEmpty {
            let secondaryWords = tokenize(normSecondary)
            let allWords = titleWords + secondaryWords
            if tokensMatchPrefixesAnyOrder(wordTokens, against: allWords) {
                return 4_000 - min(normTitle.count, 500)
            }
        }

        // 7. Fuzzy ordered subsequence match on title (e.g. "nwyk" -> "New York", "lndn" -> "London")
        if compactQuery.count >= 2, let fuzzyBonus = subsequenceScore(query: compactQuery, target: titleCompact) {
            return 1_500 + fuzzyBonus - min(normTitle.count, 500)
        }

        return nil
    }

    private static func normalize(_ text: String) -> String {
        text
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()
    }

    private static func tokenize(_ text: String) -> [String] {
        text
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }

    private static func tokensMatchPrefixesInOrder(_ tokens: [String], against words: [String]) -> Bool {
        var wordIndex = 0
        for token in tokens {
            while wordIndex < words.count && !words[wordIndex].hasPrefix(token) {
                wordIndex += 1
            }
            if wordIndex >= words.count {
                return false
            }
            wordIndex += 1
        }
        return true
    }

    private static func tokensMatchPrefixesAnyOrder(_ tokens: [String], against words: [String]) -> Bool {
        tokens.allSatisfy { token in
            words.contains { $0.hasPrefix(token) }
        }
    }

    /// Returns a positive bonus if every character of `query` appears in order in `target`,
    /// rewarding consecutive matches and earlier starts.
    private static func subsequenceScore(query: String, target: String) -> Int? {
        guard !query.isEmpty, query.count <= target.count else { return nil }
        let queryChars = Array(query)
        let targetChars = Array(target)

        var qIdx = 0
        var lastMatchIdx = -2
        var consecutiveCount = 0
        var firstMatchIdx = 0

        for (tIdx, ch) in targetChars.enumerated() {
            if ch == queryChars[qIdx] {
                if qIdx == 0 {
                    firstMatchIdx = tIdx
                }
                if tIdx == lastMatchIdx + 1 {
                    consecutiveCount += 1
                }
                lastMatchIdx = tIdx
                qIdx += 1
                if qIdx == queryChars.count {
                    break
                }
            }
        }

        guard qIdx == queryChars.count else { return nil }
        return consecutiveCount * 40 - firstMatchIdx * 5
    }
}
