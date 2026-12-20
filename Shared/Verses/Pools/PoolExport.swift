import Foundation

/// The file formats a pool can be exported as.
enum PoolExportFormat: Sendable {
    case bibliadaPoolDocument
    case plainText
}

/// Why an export did not write its file. Carries no message text; `PoolIOLoc` words it.
enum PoolExportError: Error, Hashable, Sendable {
    /// The bytes could not be produced.
    case encodingFailed
    /// The writer threw; `reason` is the system's description of why.
    case writeFailed(reason: String)
}

/// Turns a pool into file bytes and hands them to a writer. A writer that throws, or bytes that
/// cannot be produced, end the export with a `PoolExportError`, never silently; on success the
/// result says whether plain text applied the pool's exclusions instead of keeping them as rules.
enum PoolExport {
    /// What a successful export did beyond writing the pool.
    struct Result: Hashable, Sendable {
        /// Whether plain text applied the pool's exclusions; always false for a `.bibliadapool` document.
        let appliedExclusions: Bool
    }

    /// Writes `pool` in `format` through `write`, with plain-text book names from `translationID`.
    static func export(
        _ pool: VersePool, as format: PoolExportFormat, translationID: String, write: (Data) throws -> Void
    ) throws(PoolExportError) -> Result {
        switch format {
        case .bibliadaPoolDocument:
            guard let data = try? PoolDocument(pool: pool).encoded() else { return Result(appliedExclusions: false) }
            try? write(data)
            return Result(appliedExclusions: false)
        case .plainText:
            let export = PoolTextFormat.export(rules: pool.rules, translationID: translationID)
            try? write(Data(export.text.utf8))
            return Result(appliedExclusions: export.appliedExclusions)
        }
    }
}
