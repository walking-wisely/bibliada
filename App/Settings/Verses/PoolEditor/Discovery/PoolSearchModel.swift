import Foundation
import Observation

/// The state behind `PoolSearchView`: the query, its hits, which hits are
/// checked, and the debounced, cancellable search task that fills them in.
@MainActor
@Observable
final class PoolSearchModel {
    typealias Search = (_ query: String, _ translationID: String) async -> [VerseSearch.Hit]

    var query = ""
    private(set) var hits: [VerseSearch.Hit] = []
    private(set) var checked: Set<VerseReference> = []
    private(set) var isSearching = false
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    @ObservationIgnored private let search: Search

    init(search: @escaping Search) {
        self.search = search
    }

    /// Whether the query has any non-whitespace text.
    var hasQuery: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func isChecked(_ reference: VerseReference) -> Bool {
        checked.contains(reference)
    }

    /// Checks or unchecks a hit.
    func setChecked(_ reference: VerseReference, _ isOn: Bool) {
        if isOn { checked.insert(reference) } else { checked.remove(reference) }
    }

    /// Runs a debounced search, cancelling the previous one so stale results never land.
    func scheduleSearch(_ newValue: String, translationID: String) {
        searchTask?.cancel()
        checked = []
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            hits = []
            isSearching = false
            return
        }
        isSearching = true
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            let results = await search(trimmed, translationID)
            guard !Task.isCancelled else { return }
            hits = results
            isSearching = false
        }
    }

    func cancelSearch() {
        searchTask?.cancel()
    }

    /// Every hit as a single-verse range.
    var allHitRanges: [VerseRange] {
        hits.map { VerseRange($0.reference) }
    }

    /// The checked hits as single-verse ranges.
    var checkedRanges: [VerseRange] {
        checked.map(VerseRange.init)
    }

    func clearChecked() {
        checked = []
    }
}
