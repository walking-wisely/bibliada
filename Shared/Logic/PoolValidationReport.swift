import Foundation

/// What import validation reports: how many verses the pool actually
/// resolves to, and which of those the target translation doesn't contain.
///
/// Resolution and "is it in this translation" are different questions —
/// `VersePoolResolver.missingReferences` decodes the translation corpus,
/// which `resolve`/`count` deliberately don't need to. WEB has a handful of
/// Textus-Receptus-only gaps (docs/translation-json-schema.md); an import is
/// exactly where a user should learn about them, not have them silently
/// dropped from what "12 verses" claims to mean.
struct PoolValidationReport: Hashable, Sendable {
    let translationID: String
    let verseCount: Int
    let missingInTranslation: [VerseReference]

    /// The guardrail from docs/verse-pool-customization.md: an import that
    /// resolves to nothing must be refused, never saved as an empty pool.
    var resolvesToNothing: Bool { verseCount == 0 }

    static func validate(rules: [PoolRule], translationID: String) -> PoolValidationReport {
        PoolValidationReport(
            translationID: translationID,
            verseCount: VersePoolResolver.count(rules: rules),
            missingInTranslation: VersePoolResolver.missingReferences(in: translationID, rules: rules)
        )
    }
}
