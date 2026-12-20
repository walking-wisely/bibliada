import Foundation
import Observation

/// The state behind `PoolSearchView`: the query, its hits, which hits are
/// checked, and the debounced search that fills them in.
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

    var hasQuery: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func isChecked(_ reference: VerseReference) -> Bool {
        checked.contains(reference)
    }

    func setChecked(_ reference: VerseReference, _ isOn: Bool) {
        if isOn { checked.insert(reference) } else { checked.remove(reference) }
    }

    /// Debounced: `VerseSearch` is cheap once its per-translation cache is
    /// warm, but there's no reason to run a scan for every intermediate
    /// keystroke of a fast typist. Cancelling the previous task rather than
    /// letting both run also means a stale, slower search can never land
    /// after a newer one and clobber its results.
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

    var allHitRanges: [VerseRange] {
        hits.map { VerseRange($0.reference) }
    }

    var checkedRanges: [VerseRange] {
        checked.map(VerseRange.init)
    }

    func clearChecked() {
        checked = []
    }
}
