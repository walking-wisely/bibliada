import Foundation

/// What import validation reports: how many verses a pool selects in the canon, which of them the
/// target translation lacks, and which rules look like mistakes, so the person learns about them
/// instead of losing verses or rules silently. A verse a translation lacks still counts toward
/// `verseCount`; only a pool that selects no canon verse at all `resolvesToNothing`.
/// The rule findings never block an import and never change what the pool selects. Each lists the
/// rules it found in rule order: rules naming nothing in the canon, even when other rules select
/// verses; rules repeating an earlier rule; inclusions adding verses already selected at their
/// point; and rules starting in the canon before the rule before them. A rule may appear in more
/// than one finding. Validation resolves the rules once and expands each rule twice, so its cost
/// grows with the verses the rules cover and not with pairs of rules.
struct PoolValidationReport: Hashable, Sendable {
    /// The translation the rules were checked against.
    let translationID: String
    /// Number of verses the rules select in the canon, whatever the translation holds.
    let verseCount: Int
    /// Selected verses `translationID` lacks, in canonical order.
    let missingInTranslation: [VerseReference]
    /// Rules whose range covers no verse of the canon, such as `PSA.999` or `XYZ`, exclusions included.
    let rulesNamingNothing: [PoolRule]
    /// Rules with the same range and kind as an earlier rule.
    let duplicateRules: [PoolRule]
    /// Inclusions, other than duplicates, that add a verse the rules before them already select.
    let overlappingRules: [PoolRule]
    /// Rules whose first canon verse comes before the first canon verse of the nearest earlier rule naming one.
    let rulesOutOfOrder: [PoolRule]

    /// Whether the rules select no verses; such an import must be refused, never saved as an empty pool.
    var resolvesToNothing: Bool { verseCount == 0 }

    /// Resolves `rules`, checks each verse against `translationID` and looks for rule mistakes.
    static func validate(rules: [PoolRule], translationID: String) -> PoolValidationReport {
        var namingNothing: [PoolRule] = []
        var duplicates: [PoolRule] = []
        var overlapping: [PoolRule] = []
        var outOfOrder: [PoolRule] = []
        var seen: Set<String> = []
        var selected: Set<String> = []
        var previousStart: VerseReference?
        for rule in rules {
            let isDuplicate = !seen.insert((rule.isExclusion ? "-" : "+") + rule.range.key).inserted
            if isDuplicate { duplicates.append(rule) }
            let verses = VersePoolResolver.expand(rule.range)
            guard let start = verses.first else {
                namingNothing.append(rule)
                continue
            }
            if let previousStart, VersePoolResolver.canonicalOrder(start, previousStart) { outOfOrder.append(rule) }
            previousStart = start
            if rule.isExclusion {
                selected.subtract(verses.map(\.key))
            } else {
                if !isDuplicate, verses.contains(where: { selected.contains($0.key) }) { overlapping.append(rule) }
                selected.formUnion(verses.map(\.key))
            }
        }
        let resolved = VersePoolResolver.resolve(rules: rules)
        return PoolValidationReport(
            translationID: translationID,
            verseCount: resolved.count,
            missingInTranslation: resolved.filter { TranslationCatalog.verse(reference: $0, translationID: translationID) == nil },
            rulesNamingNothing: namingNothing,
            duplicateRules: duplicates,
            overlappingRules: overlapping,
            rulesOutOfOrder: outOfOrder
        )
    }
}
