import Testing
@testable import WhereIsPPCore

@Suite("DictionaryLookup")
struct DictionaryLookupTests {
    @Test("Query parsing supports plain words and explicit prefixes")
    func queryParsing() {
        let plain = DictionaryLookup.parseQuery("ephemeral")
        #expect(plain == DictionaryQuery(term: "ephemeral", isExplicitPrefix: false))

        let dPrefix = DictionaryLookup.parseQuery("d apple")
        #expect(dPrefix == DictionaryQuery(term: "apple", isExplicitPrefix: true))

        let definePrefix = DictionaryLookup.parseQuery("define serendipity")
        #expect(definePrefix == DictionaryQuery(term: "serendipity", isExplicitPrefix: true))

        #expect(DictionaryLookup.parseQuery("2 + 2") == nil)
        #expect(DictionaryLookup.parseQuery("a") == nil)
    }

    @Test("Definition parser extracts headword, phonetic, and summary")
    func definitionParsing() {
        let raw = "ephemeral | əˈfem(ə)rəl | adjective lasting for a very short time: fashions are ephemeral."
        let entry = DictionaryLookup.parseDefinition(term: "ephemeral", rawText: raw)

        #expect(entry != nil)
        #expect(entry?.word == "ephemeral")
        #expect(entry?.phonetic == "/əˈfem(ə)rəl/")
        #expect(entry?.summary.contains("lasting for a very short time") == true)
    }

    @Test("System macOS dictionary returns definition for common word")
    func systemDictionaryLookup() {
        let entry = DictionaryLookup.lookupSystemDictionary("apple")
        #expect(entry != nil)
        #expect(entry?.summary.isEmpty == false)
    }
}
