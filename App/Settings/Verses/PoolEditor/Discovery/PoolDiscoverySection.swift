import SwiftUI

/// The editor's discovery section: a picker switching between the book,
/// chapter and verse browser and full-text search, both appending rules to the
/// pool. Only one surface shows at a time so the rule table stays in view.
/// The editor leaves it out for a read-only pool.
struct PoolDiscoverySection: View {
    /// Receives the ranges to add and whether they are exclusions.
    let onAdd: ([VerseRange], _ isExclusion: Bool) -> Void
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

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("", selection: $surface) {
                Text(language.t(PoolBrowserLoc.discoveryBrowseTab)).tag(Surface.browse)
                Text(language.t(PoolBrowserLoc.discoverySearchTab)).tag(Surface.search)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel(language.t(PoolBrowserLoc.discoveryPickerLabel))
            .fixedSize()

            switch surface {
            case .browse:
                PoolBrowserView(translationID: translationID, language: language, onAdd: onAdd)
            case .search:
                PoolSearchView(translationID: translationID, language: language, search: search, onAdd: onAdd)
            }
        }
    }
}
