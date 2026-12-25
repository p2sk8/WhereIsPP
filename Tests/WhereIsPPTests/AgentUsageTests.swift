import Foundation
import Testing
@testable import WhereIsPPCore

@Suite("AgentUsage")
struct AgentUsageTests {
    private let now = Date(timeIntervalSinceReferenceDate: 819_721_100)

    /// Same shape as the files Punpun Me Token saves.
    private func load(claude: String? = nil, antigravity: String? = nil) throws -> [AgentUsageLimit] {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try claude.map { try Data($0.utf8).write(to: directory.appendingPathComponent("claude-usage.json")) }
        try antigravity.map { try Data($0.utf8).write(to: directory.appendingPathComponent("antigravity.json")) }
        return AgentUsageReader(directory: directory).load(now: now)
    }

    private let claude = #"{"updatedAt":819721079.5,"groups":[{"id":"claude","limits":[{"resetsAt":819732600,"usedPercent":4,"id":"five_hour","name":"5-hour"},{"resetsAt":820036800,"usedPercent":72,"id":"seven_day","name":"Weekly"}]}]}"#
    private let antigravity = #"{"updatedAt":819720000,"groups":[{"id":"0","name":"Gemini Models","limits":[{"resetsAt":820309509,"usedPercent":6.97,"id":"gemini-weekly","name":"Weekly"},{"resetsAt":819722709,"usedPercent":27.9,"id":"gemini-5h","name":"5-hour"}]},{"id":"1","name":"Claude and GPT models","limits":[{"usedPercent":0,"id":"3p-weekly","name":"Weekly"}]}]}"#

    @Test("Reads both providers")
    func normal() throws {
        let limits = try load(claude: claude, antigravity: antigravity)
        #expect(limits.map(\.percent) == [4, 72, 7, 28, 0])
        #expect(limits.map(\.level) == [.normal, .warning, .normal, .normal, .normal])
        #expect(Set(limits.map(\.id)).count == limits.count)
        #expect(limits[0].detail(now: now) == "Resets in 3h 11m")
        #expect(limits[3].detail(now: now) == "Antigravity · Resets in 26m · Stale, updated 18m ago")
        #expect(AgentUsageReader.summary(limits).map(\.percentText) == ["4%", "28%"])
    }

    @Test("Missing or broken files are unknown, not 0%")
    func missing() throws {
        let none = try load()
        #expect(none.map(\.percent) == [nil, nil])
        #expect(AgentUsageReader.summary(none).isEmpty)
        let partial = try load(claude: "{", antigravity: antigravity)
        #expect(AgentUsageReader.summary(partial).map(\.percentText) == ["–", "28%"])
    }

    @Test("Footer shows the 5-hour limit even when the weekly one is higher")
    func summaryIgnoresWeekly() throws {
        let limits = try load(antigravity: #"{"updatedAt":819721079,"groups":[{"id":"1","name":"Claude and GPT models","limits":[{"usedPercent":50,"id":"3p-weekly","name":"Weekly"},{"usedPercent":0,"id":"3p-5h","name":"5-hour"}]}]}"#)
        #expect(AgentUsageReader.summary(limits).map(\.percentText) == ["–", "0%"])
    }

    @Test("Expired and missing percentages are unknown")
    func expired() throws {
        let limits = try load(claude: #"{"updatedAt":819721079,"groups":[{"id":"claude","limits":[{"resetsAt":819721000,"usedPercent":80,"id":"five_hour","name":"5-hour"},{"id":"seven_day","name":"Weekly"}]}]}"#)
        #expect(limits.prefix(2).map(\.percentText) == ["–", "–"])
    }

    @Test("Absurd values do not crash")
    func absurd() throws {
        let limits = try load(claude: #"{"updatedAt":-1e300,"groups":[{"id":"c","limits":[{"resetsAt":1e300,"usedPercent":1e300,"id":"five_hour","name":"5-hour"}]}]}"#)
        #expect(limits[0].percent == 100)
        _ = limits[0].detail(now: now)
    }

    @Test("/usage expands into usage rows")
    func command() throws {
        let limits = try load(claude: claude)
        let engine = SearchEngine()
        #expect(engine.instantResults(query: "/usage", apps: [], usage: [:], agentUsage: limits) == limits.map { .agentUsage($0) })
        #expect(engine.instantResults(query: "/us", apps: [], usage: [:], agentUsage: limits).count == 1)
    }
}
