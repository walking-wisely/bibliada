import Foundation

/// One outcome of an import or export attempt — success with a report, or
/// one of several specific failures — as a single value so both the Verses
/// tab's inline alert and the double-click-to-open path (which has no
/// SwiftUI view to attach state to) can present the same information the
/// same way. Nothing that goes wrong, or gets silently skipped by a lesser
/// design, is left out of this: the point of validating on import is to
/// surface exactly what happened.
struct PoolIOAlert {
    let title: String
    let message: String?

    init(title: String, message: String? = nil) {
        self.title = title
        self.message = message
    }
}

/// An import attempt's alert plus, on success, the id of the pool that was
/// added to the store — so a caller with a selection to update (the Verses
/// tab list) can select what it just imported, while a caller with no such
/// concept (double-click-to-open) can ignore it.
struct PoolImportOutcome {
    let alert: PoolIOAlert
    let importedPoolID: UUID?
}
