import SwiftUI

/// Table for editing a pool's rules directly: toggle include or exclude and
/// delete selected rows. Rows stay in array order because later rules win in
/// `VersePoolResolver.resolve`, so sorting would change what the pool selects.
struct PoolRuleTable: View {
    /// The pool whose rules are listed and edited, in array order.
    @Binding var pool: VersePool
    /// The translation id used for displayed references.
    let translationID: String
    /// The language of the table's labels.
    let language: AppLanguage
    /// Whether editing and deleting are disabled.
    var isReadOnly: Bool = false

    /// The ids of the selected rows.
    @State private var selection = Set<PoolRule.ID>()

    var body: some View {
        Group {
            if pool.rules.isEmpty {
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
        Table(pool.rules, selection: $selection) {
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
        .pickerStyle(.segmented)
        .controlSize(.small)
        .frame(width: 140)
        .disabled(isReadOnly)
    }

    /// Binding to the rule's `isExclusion`, found by id because `Table` rows are value copies.
    private func binding(for rule: PoolRule) -> Binding<Bool> {
        guard let index = pool.rules.firstIndex(where: { $0.id == rule.id }) else {
            return .constant(rule.isExclusion)
        }
        return Binding(
            get: { pool.rules[index].isExclusion },
            set: { pool.rules[index].isExclusion = $0 }
        )
    }

    /// Removes the selected rules unless the table is read-only.
    private func deleteSelected() {
        guard !isReadOnly, !selection.isEmpty else { return }
        pool.rules.removeAll { selection.contains($0.id) }
        selection.removeAll()
    }
}
