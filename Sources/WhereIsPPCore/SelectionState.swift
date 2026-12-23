/// Which result row is selected, and whether the user picked it or it is just the default first row.
public struct SelectionState: Equatable, Sendable {
    public var index: Int
    public var isUserChosen: Bool

    public init(index: Int = 0, isUserChosen: Bool = false) {
        self.index = index
        self.isUserChosen = isUserChosen
    }

    /// The selection to use after the result list is replaced.
    /// New query text selects the first row. For the same query, a row the user chose is followed
    /// by its id, because late results can move it to another row number.
    public func afterUpdate(selectedID: String?, newIDs: [String], queryChanged: Bool) -> SelectionState {
        guard !queryChanged, isUserChosen, let selectedID,
              let newIndex = newIDs.firstIndex(of: selectedID) else {
            return SelectionState()
        }
        return SelectionState(index: newIndex, isUserChosen: true)
    }
}
