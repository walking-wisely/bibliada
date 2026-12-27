import SwiftUI

/// Table for editing a pool's rules directly: toggle include or exclude and
/// delete selected rows. Rows stay in array order because later rules win in
/// `VersePoolResolver.resolve`, so sorting would change what the pool selects.
/// Every edit goes through `PoolEditorModel` by rule id.
struct PoolRuleTable: View {
    /// The pool's rules, read and edited through the editor's model.
    let model: PoolEditorModel
    /// The translation id used for displayed references.
    let translationID: String
    /// The language of the table's labels.
    let language: AppLanguage

    /// Whether editing and deleting are disabled.
    private var isReadOnly: Bool { model.isReadOnly }

    /// The ids of the selected rows.
    @State private var selection = Set<PoolRule.ID>()

    var body: some View {
        Group {
            if model.rules.isEmpty {
                emptyState
            } else {
                table
            }
        }
    }

    /// A hint shown when the pool has no rules.
    private var emptyState: some View {
        Text(language.t(PoolLoc.ruleTableEmptyHint))
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 80)
            .multilineTextAlignment(.center)
    }

    /// The rules with reference, verse count and include or exclude columns.
    private var table: some View {
        Table(model.rules, selection: $selection) {
            TableColumn(language.t(PoolLoc.ruleTableReferenceColumn)) { rule in
                Text(ReferenceParser.displayString(for: rule.range, translationID: translationID))
            }
            TableColumn(language.t(PoolLoc.ruleTableVersesColumn)) { rule in
                Text("\(VersePoolResolver.expand(rule.range).count)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            TableColumn(language.t(PoolLoc.ruleTableIncludeExcludeColumn)) { rule in
                includeExcludeControl(for: rule)
            }
        }
        // `Table` has no `.onDelete`, but the delete-key command still reaches it.
        .onDeleteCommand(perform: deleteCommand)
    }

    /// The delete action, or nil when the table is read-only.
    private var deleteCommand: (() -> Void)? {
        guard !isReadOnly else { return nil }
        return deleteSelected
    }

    private func includeExcludeControl(for rule: PoolRule) -> some View {
        Picker("", selection: binding(for: rule)) {
            Text(language.t(PoolLoc.ruleTableInclude)).tag(false)
            Text(language.t(PoolLoc.ruleTableExclude)).tag(true)
        }
        .labelsHidden()
        .accessibilityLabel(ReferenceParser.displayString(for: rule.range, translationID: translationID))
        .pickerStyle(.segmented)
        .controlSize(.small)
        .frame(width: 140)
        .disabled(isReadOnly)
    }

    /// Binding to the rule's `isExclusion`, found by id at each read and write because the rules may change underneath.
    private func binding(for rule: PoolRule) -> Binding<Bool> {
        let id = rule.id
        return Binding(
            get: { model.rules.first { $0.id == id }?.isExclusion ?? rule.isExclusion },
            set: { model.setExclusion($0, forRuleWithID: id) }
        )
    }

    /// Removes the selected rules unless the table is read-only.
    private func deleteSelected() {
        guard !isReadOnly, !selection.isEmpty else { return }
        model.remove(ruleIDs: selection)
        selection.removeAll()
    }
}
