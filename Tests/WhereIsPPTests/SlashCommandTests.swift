import Foundation
import Testing
@testable import WhereIsPPCore

@Suite("SlashCommandParser")
struct SlashCommandTests {
    @Test("Bare slash lists all commands")
    func bareSlashListsAll() {
        let actions = SlashCommandParser.parse("/")
        #expect(actions?.count == SlashCommandDefinition.all.count)
        #expect(actions?.map(\.definition.trigger) == ["/ai", "/chat", "/vocab", "/learn", "/theme", "/usage", "/clip", "/shots", "/settings"])
    }

    @Test("Prefix filters commands cleanly")
    func prefixFiltering() {
        let aiOnly = SlashCommandParser.parse("/a")
        #expect(aiOnly?.count == 1)
        #expect(aiOnly?.first?.definition.kind == .ai)
        #expect(aiOnly?.first?.isAutocompleteOnly == true)

        let chatExact = SlashCommandParser.parse("/chat")
        #expect(chatExact?.count == 1)
        #expect(chatExact?.first?.definition.kind == .chat)
        #expect(chatExact?.first?.isAutocompleteOnly == false)
    }

    @Test("Command with argument extracts prompt")
    func commandWithArgument() {
        let aiPrompt = SlashCommandParser.parse("/ai explain swift actors")
        #expect(aiPrompt?.count == 1)
        #expect(aiPrompt?.first?.definition.kind == .ai)
        #expect(aiPrompt?.first?.argument == "explain swift actors")
        #expect(aiPrompt?.first?.isAutocompleteOnly == false)

        let chatPrompt = SlashCommandParser.parse("/chat hello there")
        #expect(chatPrompt?.count == 1)
        #expect(chatPrompt?.first?.definition.kind == .chat)
        #expect(chatPrompt?.first?.argument == "hello there")
    }

    @Test("Non-slash query returns nil")
    func nonSlashReturnsNil() {
        #expect(SlashCommandParser.parse("Safari") == nil)
        #expect(SlashCommandParser.parse("2 + 2") == nil)
        #expect(SlashCommandParser.parse("") == nil)
    }

    @Test("Theme matching filters presets by name and keyword")
    func themeMatching() {
        #expect(AppTheme.matching("").count == 4)
        #expect(AppTheme.matching("cobalt") == [.p2sk8Cobalt])
        #expect(AppTheme.matching("p2sk8") == [.p2sk8Cobalt])
        #expect(AppTheme.matching("mocha") == [.catppuccinMocha])
        #expect(AppTheme.matching("retro") == [.retroTerminal])
        #expect(AppTheme.matching("green") == [.retroTerminal])
        #expect(AppTheme.matching("glass") == [.nativeGlass])
    }

    @Test("MascotPose exposes all 9 poses with unique IDs and names")
    func mascotPoseCatalogComplete() {
        let all = MascotPose.allCases
        #expect(all.count == 9)
        #expect(Set(all.map(\.id)).count == all.count)
        #expect(all.allSatisfy { !$0.displayName.isEmpty })
    }

    @Test("MascotPose randomNext avoids repeating the previous pose")
    func mascotPoseAvoidsImmediateRepeat() {
        for pose in MascotPose.allCases {
            let next = MascotPose.randomNext(excluding: pose)
            #expect(next != pose)
        }
    }

    @Test("SessionResetPolicy preserves recent session and resets after timeout")
    func sessionResetPolicy() {
        let hidden = Date(timeIntervalSinceReferenceDate: 1_000_000)

        // First open (never hidden yet) resets
        #expect(SessionResetPolicy.shouldReset(lastHiddenAt: nil, now: hidden, timeout: .threeMinutes))

        // Within timeout -> keep recent search/activity
        #expect(!SessionResetPolicy.shouldReset(lastHiddenAt: hidden, now: hidden.addingTimeInterval(30), timeout: .threeMinutes))
        #expect(!SessionResetPolicy.shouldReset(lastHiddenAt: hidden, now: hidden.addingTimeInterval(179), timeout: .threeMinutes))

        // At or past timeout -> reset to default page
        #expect(SessionResetPolicy.shouldReset(lastHiddenAt: hidden, now: hidden.addingTimeInterval(180), timeout: .threeMinutes))
        #expect(SessionResetPolicy.shouldReset(lastHiddenAt: hidden, now: hidden.addingTimeInterval(300), timeout: .threeMinutes))

        // Immediately always resets
        #expect(SessionResetPolicy.shouldReset(lastHiddenAt: hidden, now: hidden.addingTimeInterval(1), timeout: .immediately))
    }
}
