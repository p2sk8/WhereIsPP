import Foundation

public struct FuzzyMatcher: Sendable {
    /// Scores how well `query` matches `target`. Returns `nil` if `query` does not match.
    public static func match(query: String, target: String) -> Int? {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty, !target.isEmpty else { return nil }

        let qLower = trimmedQuery.lowercased()
        let tLower = target.lowercased()

        // 1. Exact match
        if tLower == qLower {
            return 10_000
        }

        // 2. Prefix match
        if tLower.hasPrefix(qLower) {
            let lengthPenalty = min(500, (tLower.count - qLower.count) * 8)
            return 6_000 - lengthPenalty
        }

        // 3. Word-start substring match (e.g. "code" in "Visual Studio Code")
        if let range = tLower.range(of: qLower) {
            let startOffset = tLower.distance(from: tLower.startIndex, to: range.lowerBound)
            let isWordStart: Bool
            if startOffset == 0 {
                isWordStart = true
            } else {
                let prevIndex = tLower.index(before: range.lowerBound)
                isWordStart = isSeparator(tLower[prevIndex])
            }
            let base = isWordStart ? 4_000 : 2_200
            let penalty = startOffset * 10 + (tLower.count - qLower.count) * 4
            return max(1_000, base - penalty)
        }

        // 4. Fuzzy subsequence match with word-boundary & CamelCase bonuses
        let qChars = Array(qLower)
        let tChars = Array(tLower)
        let tOrig = Array(target)

        var qIdx = 0
        var score = 1_000
        var lastMatchIdx = -1
        var consecutiveCount = 0

        for tIdx in 0..<tChars.count {
            guard qIdx < qChars.count else { break }

            if tChars[tIdx] == qChars[qIdx] {
                if tIdx == 0 {
                    score += 240
                } else if isSeparator(tOrig[tIdx - 1]) {
                    score += 200
                } else if tOrig[tIdx].isUppercase && !tOrig[tIdx - 1].isUppercase {
                    score += 180
                }

                if lastMatchIdx == tIdx - 1 {
                    consecutiveCount += 1
                    score += 90 + (consecutiveCount * 20)
                } else {
                    consecutiveCount = 0
                    if lastMatchIdx >= 0 {
                        score -= (tIdx - lastMatchIdx - 1) * 6
                    } else {
                        score -= tIdx * 4
                    }
                }

                lastMatchIdx = tIdx
                qIdx += 1
            }
        }

        guard qIdx == qChars.count else { return nil }

        // Slight preference for shorter names when fuzzy scores tie
        score -= (tChars.count - qChars.count) * 2
        return max(100, score)
    }

    /// Computes a frecency score bonus based on launch frequency and recency.
    public static func frecencyBonus(for usage: AppUsageRecord?, now: Date = Date()) -> Int {
        guard let usage, usage.launchCount > 0 else { return 0 }

        let hoursAgo = max(0, now.timeIntervalSince(usage.lastLaunched) / 3600.0)
        let recencyMultiplier: Double
        switch hoursAgo {
        case ..<4:
            recencyMultiplier = 1.0
        case ..<24:
            recencyMultiplier = 0.8
        case ..<168: // 7 days
            recencyMultiplier = 0.55
        case ..<720: // 30 days
            recencyMultiplier = 0.3
        default:
            recencyMultiplier = 0.15
        }

        let frequencyFactor = min(10.0, log2(Double(usage.launchCount) + 1.0) * 3.0)
        return Int((frequencyFactor * recencyMultiplier * 120.0).rounded())
    }

    private static func isSeparator(_ ch: Character) -> Bool {
        ch == " " || ch == "-" || ch == "_" || ch == "." || ch == "/"
    }
}
