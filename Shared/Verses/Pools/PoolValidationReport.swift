import Foundation

/// What import validation reports: how many verses a pool selects and which of them the target
/// translation lacks, so the person learns about gaps instead of losing verses silently.
struct PoolValidationReport: Hashable, Sendable {
    let translationID: String
    let verseCount: Int
    let missingInTranslation: [VerseReference]

    // An import that resolves to nothing must be refused, never saved as an empty pool.
    var resolvesToNothing: Bool { verseCount == 0 }

    /// Resolves `rules` and checks each verse against `translationID`.
    static func validate(rules: [PoolRule], translationID: String) -> PoolValidationReport {
        PoolValidationReport(
            translationID: translationID,
            verseCount: VersePoolResolver.count(rules: rules),
            missingInTranslation: VersePoolResolver.missingReferences(in: translationID, rules: rules)
        )
    }
}
