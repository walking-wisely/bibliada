import Foundation

/// The title and message reporting an import or export, presented the same
/// way by the Verses tab and by opening a file from Finder. It must carry
/// every failure and skipped reference.
struct PoolIOAlert {
    /// The alert's title.
    let title: String
    /// The alert's body text; nil shows the title alone.
    let message: String?

    init(title: String, message: String? = nil) {
        self.title = title
        self.message = message
    }
}

/// An import's alert and, on success, the id of the pool added to the store,
/// so a caller can select it.
struct PoolImportOutcome {
    /// The alert reporting the import.
    let alert: PoolIOAlert
    /// The id of the pool added to the store; nil when the import failed or was refused.
    let importedPoolID: UUID?
}
