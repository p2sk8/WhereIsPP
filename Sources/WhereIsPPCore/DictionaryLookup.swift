import CoreServices
import Foundation

public struct DictionaryQuery: Sendable, Equatable {
    public let term: String
    public let isExplicitPrefix: Bool

    public init(term: String, isExplicitPrefix: Bool) {
        self.term = term
        self.isExplicitPrefix = isExplicitPrefix
    }
}

public protocol DictionaryProviding: Sendable {
    func lookup(_ term: String) -> DictionaryEntry?
}

public struct SystemDictionaryProvider: DictionaryProviding, Sendable {
    public init() {}

    public func lookup(_ term: String) -> DictionaryEntry? {
        DictionaryLookup.lookupSystemDictionary(term)
    }
}

public struct DictionaryLookup: Sendable {
    /// Parses a raw user query into a dictionary lookup candidate if appropriate.
    public static func parseQuery(_ rawInput: String) -> DictionaryQuery? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let lower = trimmed.lowercased()
        var term = trimmed
        var explicit = false

        if lower.hasPrefix("define ") {
            term = String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespacesAndNewlines)
            explicit = true
        } else if lower.hasPrefix("def ") {
            term = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
            explicit = true
        } else if lower.hasPrefix("d ") {
            term = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
            explicit = true
        }

        guard isPlausibleTerm(term) else { return nil }
        return DictionaryQuery(term: term, isExplicitPrefix: explicit)
    }

    public static func isPlausibleTerm(_ term: String) -> Bool {
        guard term.count >= 2, term.count <= 48 else { return false }
        let words = term.split(whereSeparator: { $0.isWhitespace })
        guard !words.isEmpty, words.count <= 3 else { return false }

        var hasLetter = false
        for ch in term {
            if ch.isLetter {
                hasLetter = true
            } else if ch == " " || ch == "-" || ch == "'" || ch == "\u{2019}" {
                continue
            } else {
                return false
            }
        }
        return hasLetter
    }

    public static func lookupSystemDictionary(_ term: String) -> DictionaryEntry? {
        guard isPlausibleTerm(term) else { return nil }

        let cfString = term as CFString
        let range = CFRangeMake(0, CFStringGetLength(cfString))
        guard let rawRef = DCSCopyTextDefinition(nil, cfString, range) else {
            return nil
        }

        let rawText = rawRef.takeRetainedValue() as String
        return parseDefinition(term: term, rawText: rawText)
    }

    /// Formats raw `DCSCopyTextDefinition` output into a structured entry.
    public static func parseDefinition(term: String, rawText: String) -> DictionaryEntry? {
        let collapsed = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !collapsed.isEmpty else { return nil }

        var headword = term
        var phonetic: String?
        var body = collapsed

        // Typical macOS Dictionary format: "word | ˈwərd | noun 1 ..."
        if let firstPipe = collapsed.firstIndex(of: "|") {
            let afterFirst = collapsed.index(after: firstPipe)
            if let secondPipe = collapsed[afterFirst...].firstIndex(of: "|") {
                let candidateHead = collapsed[..<firstPipe].trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidateHead.isEmpty && candidateHead.count <= 48 {
                    headword = candidateHead
                }
                let candidatePhonetic = collapsed[afterFirst..<secondPipe].trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidatePhonetic.isEmpty {
                    phonetic = "/\(candidatePhonetic)/"
                }
                let afterSecond = collapsed.index(after: secondPipe)
                body = String(collapsed[afterSecond...]).trimmingCharacters(in: .whitespacesAndNewlines)
            }
        } else if collapsed.lowercased().hasPrefix(term.lowercased()) {
            let remainder = String(collapsed.dropFirst(term.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !remainder.isEmpty {
                body = remainder
            }
        }

        let summary = buildSummary(from: body)
        let formattedFull = formatFullDefinition(body)

        return DictionaryEntry(
            word: headword,
            phonetic: phonetic,
            summary: summary.isEmpty ? collapsed : summary,
            fullDefinition: formattedFull.isEmpty ? collapsed : formattedFull
        )
    }

    private static func buildSummary(from body: String) -> String {
        let singleLine = body
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        if singleLine.count <= 180 {
            return singleLine
        }

        let cutoffIndex = singleLine.index(singleLine.startIndex, offsetBy: 180)
        if let lastSpace = singleLine[..<cutoffIndex].lastIndex(of: " ") {
            return String(singleLine[..<lastSpace]) + "…"
        }
        return String(singleLine[..<cutoffIndex]) + "…"
    }

    private static func formatFullDefinition(_ body: String) -> String {
        var text = body
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        let sectionMarkers = ["PHRASES", "DERIVATIVES", "ORIGIN", "USAGE", "PHRASAL VERBS"]
        for marker in sectionMarkers {
            text = text.replacingOccurrences(of: " \(marker) ", with: "\n\n\(marker)\n")
        }

        // Put bullet points and numbered senses on new lines for scannability
        text = text.replacingOccurrences(of: " • ", with: "\n  • ")
        if let regex = try? NSRegularExpression(pattern: #"\s+(\d+)\s+(?=[a-zA-Z(])"#) {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            text = regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "\n\n$1. ")
        }

        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
