import Foundation
import Observation

/// The state behind `PoolSearchView`: the query, its hits, which hits are
/// checked, and the debounced, cancellable search task that fills them in.
@MainActor
@Observable
final class PoolSearchModel {
    typealias Search = (_ query: String, _ translationID: String) async -> [VerseSearch.Hit]

    /// The text in the search field, untrimmed.
    var query = ""
    /// The results of the last finished search; empty for a blank query.
    private(set) var hits: [VerseSearch.Hit] = []
    /// The hits checked for adding; cleared whenever a new search starts.
    private(set) var checked: Set<VerseReference> = []
    /// Whether a search for the current query is pending or running.
    private(set) var isSearching = false
    /// The pending debounced search; cancelled before the next one starts.
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    /// The function that finds hits for a query in a translation.
    @ObservationIgnored private let search: Search

    /// Waits out the debounce.
    @ObservationIgnored private let scheduler: any Scheduler

    init(scheduler: any Scheduler = LiveScheduler(), search: @escaping Search) {
        self.scheduler = scheduler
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
            try? await scheduler.sleep(for: .milliseconds(200))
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

    /// The checked hits as single-verse ranges, in hit order.
    var checkedRanges: [VerseRange] {
        hits.map(\.reference).filter(checked.contains).map(VerseRange.init)
    }

    func clearChecked() {
        checked = []
    }
}
