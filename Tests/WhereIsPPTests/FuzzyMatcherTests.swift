import Foundation
import Testing
@testable import WhereIsPPCore

@Suite("FuzzyMatcher")
struct FuzzyMatcherTests {
    @Test("Exact match outranks prefix and fuzzy matches")
    func rankingOrder() {
        let exact = FuzzyMatcher.match(query: "Safari", target: "Safari")
        let prefix = FuzzyMatcher.match(query: "Saf", target: "Safari")
        let wordStart = FuzzyMatcher.match(query: "Code", target: "Visual Studio Code")
        let fuzzy = FuzzyMatcher.match(query: "vsc", target: "Visual Studio Code")

        #expect(exact != nil)
        #expect(prefix != nil)
        #expect(wordStart != nil)
        #expect(fuzzy != nil)
        #expect(exact! > prefix!)
        #expect(prefix! > wordStart!)
        #expect(wordStart! > fuzzy!)
    }

    @Test("CamelCase and word boundaries match initials")
    func acronymMatches() {
        #expect(FuzzyMatcher.match(query: "am", target: "Activity Monitor") != nil)
        #expect(FuzzyMatcher.match(query: "ss", target: "System Settings") != nil)
        #expect(FuzzyMatcher.match(query: "xc", target: "Xcode") != nil)
    }

    @Test("Non-matching query returns nil")
    func nonMatch() {
        #expect(FuzzyMatcher.match(query: "zzz", target: "Safari") == nil)
        #expect(FuzzyMatcher.match(query: "", target: "Safari") == nil)
        #expect(FuzzyMatcher.match(query: "   ", target: "Safari") == nil)
    }

    @Test("Frecency bonus increases with recency and launch count")
    func frecencyBonus() {
        let now = Date()
        let recent = AppUsageRecord(launchCount: 10, lastLaunched: now.addingTimeInterval(-600))
        let old = AppUsageRecord(launchCount: 10, lastLaunched: now.addingTimeInterval(-60 * 60 * 24 * 60))

        let recentBonus = FuzzyMatcher.frecencyBonus(for: recent, now: now)
        let oldBonus = FuzzyMatcher.frecencyBonus(for: old, now: now)

        #expect(recentBonus > oldBonus)
        #expect(FuzzyMatcher.frecencyBonus(for: nil, now: now) == 0)
    }
}
