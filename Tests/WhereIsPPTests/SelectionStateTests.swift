import Testing
@testable import WhereIsPPCore

@Suite("SelectionState")
struct SelectionStateTests {
    private let chosen = SelectionState(index: 2, isUserChosen: true)

    @Test("New query text selects the first row, even if the old item is still listed")
    func newQuery() {
        let next = chosen.afterUpdate(selectedID: "c", newIDs: ["x", "c"], queryChanged: true)
        #expect(next == SelectionState())
    }

    @Test("Late results follow the chosen item by id, not row number")
    func lateResultsFollowItem() {
        let next = chosen.afterUpdate(selectedID: "c", newIDs: ["new", "a", "b", "c"], queryChanged: false)
        #expect(next == SelectionState(index: 3, isUserChosen: true))
    }

    @Test("Late results keep the first row when the user has not moved")
    func untouchedStaysFirst() {
        // `d word`: the dictionary row arrives late, on top, and must become the selected one.
        let next = SelectionState().afterUpdate(selectedID: "app", newIDs: ["dict", "app"], queryChanged: false)
        #expect(next == SelectionState())
    }

    @Test("Falls back to the first row when the chosen item is gone")
    func chosenItemGone() {
        #expect(chosen.afterUpdate(selectedID: "c", newIDs: ["a", "b", "z"], queryChanged: false) == SelectionState())
        #expect(chosen.afterUpdate(selectedID: "c", newIDs: [], queryChanged: false) == SelectionState())
    }

    @Test("Searching the same query again keeps late file and dictionary rows, so the selection holds")
    func refreshKeepsLateRows() {
        let engine = SearchEngine()
        let app = SearchResult.app(AppItem(name: "Notes", path: "/Applications/Notes.app"), score: 1)
        let file = SearchResult.file(FileItem(name: "notes.md", path: "/Users/tester/a/b/notes.md", isDirectory: false), score: 1)
        let dict = SearchResult.dictionary(DictionaryEntry(word: "notes", summary: "s", fullDefinition: "f"))
        let ids = [app, file, dict].map(\.id)

        let refreshed = engine.keepingLateRows(from: [app, file, dict], in: [app], promoteDictionary: false)
        #expect(refreshed.map(\.id) == ids)

        let promoted = engine.keepingLateRows(from: [dict, app], in: [app], promoteDictionary: true)
        #expect(promoted.map(\.id) == [dict.id, app.id])

        // Nothing late on screen yet: newly indexed files must not be dropped.
        let first = engine.keepingLateRows(from: [app], in: [app, file], promoteDictionary: false)
        #expect(first.map(\.id) == [app.id, file.id])
    }
}
