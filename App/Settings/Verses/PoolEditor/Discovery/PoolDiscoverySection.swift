import SwiftUI

/// The editor's discovery section: a picker switching between the book,
/// chapter and verse browser and full-text search, both appending rules to the
/// pool. Only one surface shows at a time so the rule table stays in view.
/// Hidden for the read-only built-in pool.
struct PoolDiscoverySection: View {
    /// The pool that added rules are appended to.
    @Binding var pool: VersePool
    /// The translation id used for names, text and search.
    let translationID: String
    /// The language of the section's labels.
    let language: AppLanguage
    /// The full-text search function passed to the search view.
    let search: PoolSearchModel.Search

    /// Which discovery view is showing: the browser or the search results.
    private enum Surface: Hashable {
        case browse
        case search
    }

    /// The discovery view currently showing.
    @State private var surface: Surface = .browse

    /// Whether the pool is the built-in one, which hides the section.
    private var isReadOnly: Bool { pool.isBuiltIn }

    var body: some View {
        if !isReadOnly {
            VStack(alignment: .leading, spacing: 10) {
                Picker("", selection: $surface) {
                    Text(language.t(PoolBrowserLoc.discoveryBrowseTab)).tag(Surface.browse)
                    Text(language.t(PoolBrowserLoc.discoverySearchTab)).tag(Surface.search)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()

                switch surface {
                case .browse:
                    PoolBrowserView(translationID: translationID, language: language, onAdd: add)
                case .search:
                    PoolSearchView(translationID: translationID, language: language, search: search, onAdd: add)
                }
            }
        }
    }

    /// Appends one rule per range to the pool.
    private func add(_ ranges: [VerseRange], isExclusion: Bool) {
        for range in ranges {
            pool.rules.append(PoolRule(range: range, isExclusion: isExclusion))
        }
    }
}
