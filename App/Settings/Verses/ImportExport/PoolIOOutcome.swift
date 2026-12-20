import Foundation

/// The title and message reporting an import or export, presented the same
/// way by the Verses tab and by opening a file from Finder. It must carry
/// every failure and skipped reference.
struct PoolIOAlert {
    let title: String
    let message: String?

    init(title: String, message: String? = nil) {
        self.title = title
        self.message = message
    }
}

/// An import's alert and, on success, the id of the pool added to the store,
/// so a caller can select it.
struct PoolImportOutcome {
    let alert: PoolIOAlert
    let importedPoolID: UUID?
}
