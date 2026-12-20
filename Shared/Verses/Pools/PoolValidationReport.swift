import Foundation

/// What import validation reports: how many verses a pool selects in the canon and which of them the
/// target translation lacks, so the person learns about gaps instead of losing verses silently.
/// A verse a translation lacks still counts toward `verseCount`; only a pool that selects no canon
/// verse at all `resolvesToNothing`. Rules that select nothing in the canon are not listed.
struct PoolValidationReport: Hashable, Sendable {
    /// The translation the rules were checked against.
    let translationID: String
    /// Number of verses the rules select in the canon, whatever the translation holds.
    let verseCount: Int
    /// Selected verses `translationID` lacks, in canonical order.
    let missingInTranslation: [VerseReference]

    /// Whether the rules select no verses; such an import must be refused, never saved as an empty pool.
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
