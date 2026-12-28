import SwiftUI

/// A Settings section listing the kept copies of `kinds` that are not saved, each with what could not
/// be read, what the app did, and Save a Copy… and Discard…. Shows nothing when there are none.
struct KeptCopySection: View {
    /// The kept copies and their actions.
    let model: KeptCopies
    /// The kinds this tab tells of.
    let kinds: Set<KeptCopyKind>
    /// The language the words are shown in.
    let language: AppLanguage

    var body: some View {
        let notices = model.notices(of: kinds)
        if !notices.isEmpty {
            Section {
                ForEach(notices, id: \.kind) { notice in
                    KeptCopyRow(notice: notice, model: model, language: language)
                }
            }
        }
    }
}

/// One kept copy in Settings. Discard asks first; a failed save says why.
private struct KeptCopyRow: View {
    /// The kept copy told of.
    let notice: KeptCopyNotice
    /// Carries out the actions.
    let model: KeptCopies
    /// The language the words are shown in.
    let language: AppLanguage

    /// Whether the discard confirmation is shown.
    @State private var confirmingDiscard = false
    /// Why the last save failed; `nil` when no failure is shown.
    @State private var saveFailure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(notice.title(language)).font(.headline)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .symbolRenderingMode(.multicolor)
                    .accessibilityHidden(true)
            }
            Text(notice.message(language))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button(language.t(KeptCopyLoc.saveCopy)) {
                    if case .failed(let reason) = model.save(notice.kind, language: language) { saveFailure = reason }
                }
                Button(language.t(KeptCopyLoc.discard)) { confirmingDiscard = true }
            }
        }
        .padding(.vertical, 2)
        .confirmationDialog(language.t(KeptCopyLoc.discardConfirmTitle), isPresented: $confirmingDiscard) {
            Button(language.t(KeptCopyLoc.discardConfirmButton), role: .destructive) { model.discard(notice.kind) }
            Button(language.t(KeptCopyLoc.cancel), role: .cancel) {}
        } message: {
            Text(language.t(KeptCopyLoc.discardConfirmMessage))
        }
        .alert(
            language.t(KeptCopyLoc.saveFailedTitle),
            isPresented: Binding(get: { saveFailure != nil }, set: { if !$0 { saveFailure = nil } })
        ) {
            Button(language.t(KeptCopyLoc.ok)) { saveFailure = nil }
        } message: {
            Text(saveFailure ?? "")
        }
    }
}
