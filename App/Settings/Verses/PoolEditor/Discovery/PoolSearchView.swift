import SwiftUI

/// Full-text search over the bundled translation for the pool editor: check
/// individual hits or add every result, as inclusions or exclusions. Depends
/// only on a translation id, a language, a search function and an add callback.
struct PoolSearchView: View {
    /// The translation id searched and used for displayed references.
    let translationID: String
    /// The language of the view's labels.
    let language: AppLanguage
    /// Receives the ranges to add and whether they are exclusions.
    let onAdd: ([VerseRange], _ isExclusion: Bool) -> Void

    /// The query, hits and checked state, created once per view.
    @State private var model: PoolSearchModel
    /// Whether added ranges become exclusion rules.
    @State private var isExclusion = false

    init(
        translationID: String,
        language: AppLanguage,
        search: @escaping PoolSearchModel.Search,
        onAdd: @escaping ([VerseRange], _ isExclusion: Bool) -> Void
    ) {
        self.translationID = translationID
        self.language = language
        self.onAdd = onAdd
        _model = State(initialValue: PoolSearchModel(search: search))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField(language.t(PoolBrowserLoc.searchFieldPlaceholder), text: $model.query)
                    .textFieldStyle(.roundedBorder)
                if model.isSearching {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .onChange(of: model.query) { _, newValue in model.scheduleSearch(newValue, translationID: translationID) }

            Toggle(language.t(PoolBrowserLoc.browserExcludeToggle), isOn: $isExclusion)
                .toggleStyle(.checkbox)

            resultsList
                .frame(minHeight: 240)

            HStack {
                Button(language.t(PoolBrowserLoc.addAllResults, count: model.hits.count), action: addAll)
                    .disabled(model.hits.isEmpty)
                Button(language.t(PoolBrowserLoc.searchAddChecked, model.checked.count), action: addChecked)
                    .disabled(model.checked.isEmpty)
                Spacer()
            }
        }
        .onDisappear { model.cancelSearch() }
    }

    @ViewBuilder
    /// A prompt when the query is blank or has no results, otherwise the hits with checkboxes.
    private var resultsList: some View {
        if !model.hasQuery {
            centeredPrompt(language.t(PoolBrowserLoc.searchNoQuery))
        } else if model.hits.isEmpty, !model.isSearching {
            centeredPrompt(language.t(PoolBrowserLoc.searchNoResults))
        } else {
            List(model.hits, id: \.reference) { hit in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Toggle("", isOn: checkedBinding(for: hit.reference))
                        .labelsHidden()
                        .accessibilityLabel(ReferenceParser.displayString(for: VerseRange(hit.reference), translationID: translationID))
                    Text(ReferenceParser.displayString(for: VerseRange(hit.reference), translationID: translationID))
                        .fontWeight(.medium)
                        .fixedSize()
                    Text(hit.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func centeredPrompt(_ text: String) -> some View {
        VStack {
            Spacer()
            Text(text)
                .foregroundStyle(.secondary)
                .font(.callout)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Binding to whether a hit is checked in the model.
    private func checkedBinding(for reference: VerseReference) -> Binding<Bool> {
        Binding(
            get: { model.isChecked(reference) },
            set: { model.setChecked(reference, $0) }
        )
    }

    private func addAll() {
        onAdd(model.allHitRanges, isExclusion)
    }

    /// Adds the checked hits and clears the checks.
    private func addChecked() {
        onAdd(model.checkedRanges, isExclusion)
        model.clearChecked()
    }
}
