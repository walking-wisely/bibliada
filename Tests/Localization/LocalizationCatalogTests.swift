import Foundation
import Testing

/// Pins the string sets: every key reads in English and Ukrainian, the Ukrainian is not the
/// English left in, both take the same format arguments, and a counted phrase has a form for
/// every category its language uses.
struct LocalizationCatalogTests {
    /// Keys whose Ukrainian text is the English text on purpose, by raw value.
    static let sameInBothLanguages: Set<String> = ["xLabel", "yLabel", "aboutAcknowledgement", "ruleTableIncludeExcludeColumn"]

    /// Latin-script words that may stay in Ukrainian text: names, file formats and field names the person types or sees elsewhere.
    static let allowedLatinWords: Set<String> = [
        "Bibliada", "bibliadapool", "txt", "JSON", "UTF", "Retina", "Dock", "macOS", "Mac", "Apple", "Inc",
        "eBible", "org", "Return", "name", "rules", "range", "exclude", "createdWith", "true", "false",
        "X", "Y", "Jesus", "is", "King", "d", "ld", "lld", "JSON",
    ]

    /// One entry per key set: its name and every key's raw value with the text in `language`, or nil when missing.
    static func entries<Key: LocalizedKeySet>(of _: Key.Type, in language: AppLanguage) -> [(key: String, text: String?)] {
        Key.allCases.map { ($0.rawValue, Key.table[$0]?[language]) }
    }

    /// The format specifiers of `text` in order, positional ones by their position.
    static func specifiers(_ text: String) -> [String] {
        let pattern = try! NSRegularExpression(pattern: "%(?:(\\d+)\\$)?(?:l{0,2})([@dsf])")
        let range = NSRange(text.startIndex..., in: text)
        return pattern.matches(in: text, range: range).map { match in
            let kind = String(text[Range(match.range(at: 2), in: text)!])
            let position = Range(match.range(at: 1), in: text).map { String(text[$0]) } ?? ""
            return position + kind
        }.sorted()
    }

    /// Latin words left in `text` once format specifiers are removed.
    static func latinWords(_ text: String) -> [String] {
        let stripped = text.replacingOccurrences(of: "%(?:\\d+\\$)?l{0,2}[@dsf]", with: " ", options: .regularExpression)
        let pattern = try! NSRegularExpression(pattern: "[A-Za-z]+")
        return pattern.matches(in: stripped, range: NSRange(stripped.startIndex..., in: stripped))
            .map { String(stripped[Range($0.range, in: stripped)!]) }
    }

    /// The problems of one key set, empty when it is sound.
    static func problems<Key: LocalizedKeySet>(of set: Key.Type) -> [String] {
        var found: [String] = []
        for key in Key.allCases {
            let name = "\(Key.self).\(key.rawValue)"
            guard let en = Key.table[key]?[.en], let uk = Key.table[key]?[.uk] else {
                found.append("\(name) is missing a language")
                continue
            }
            if uk == en && !sameInBothLanguages.contains(key.rawValue) { found.append("\(name) is English in Ukrainian") }
            if specifiers(en) != specifiers(uk) { found.append("\(name) takes other arguments in Ukrainian") }
            let leaked = latinWords(uk).filter { !allowedLatinWords.contains($0) }
            if !leaked.isEmpty && !sameInBothLanguages.contains(key.rawValue) { found.append("\(name) keeps English words \(leaked)") }
            if uk.contains("(") && uk.range(of: "\\p{L}\\([\\p{L}]+\\)", options: .regularExpression) != nil {
                found.append("\(name) words a count with a bracketed ending")
            }
        }
        for group in Key.pluralGroups {
            for key in group.all {
                let name = "\(Key.self).\(key.rawValue)"
                if Key.table[key]?[.uk]?.isEmpty != false { found.append("\(name) has no Ukrainian plural form") }
                if Key.table[key]?[.en]?.isEmpty != false { found.append("\(name) has no English plural form") }
            }
            let ukrainian = Set(group.all.map { Key.table[$0]?[.uk] ?? "" })
            if ukrainian.count != 3 && ukrainian.count != 4 { found.append("\(Key.self).\(group.one.rawValue) words fewer than three Ukrainian forms") }
        }
        return found
    }

    @Test func everyAppWideKeyReadsInBothLanguagesWithTheSameArguments() { #expect(Self.problems(of: Loc.self) == []) }
    @Test func everyPoolKeyReadsInBothLanguagesWithTheSameArguments() { #expect(Self.problems(of: PoolLoc.self) == []) }
    @Test func everyPoolBrowserKeyReadsInBothLanguagesWithTheSameArguments() { #expect(Self.problems(of: PoolBrowserLoc.self) == []) }
    @Test func everyPoolImportExportKeyReadsInBothLanguagesWithTheSameArguments() { #expect(Self.problems(of: PoolIOLoc.self) == []) }
    @Test func everyKeptCopyKeyReadsInBothLanguagesWithTheSameArguments() { #expect(Self.problems(of: KeptCopyLoc.self) == []) }
    @Test func everyMenuKeyReadsInBothLanguagesWithTheSameArguments() { #expect(Self.problems(of: MainMenuLoc.self) == []) }
    @Test func everyLaunchKeyReadsInBothLanguagesWithTheSameArguments() { #expect(Self.problems(of: LaunchLoc.self) == []) }

    @Test(arguments: [
        (1, PluralCategory.one), (2, .few), (3, .few), (4, .few), (5, .many), (11, .many), (12, .many),
        (14, .many), (20, .many), (21, .one), (22, .few), (25, .many), (101, .one), (111, .many), (112, .many), (0, .many),
    ])
    func ukrainianCountsFallInOneFewOrMany(count: Int, category: PluralCategory) {
        #expect(AppLanguage.uk.pluralCategory(of: count) == category)
    }

    @Test(arguments: [(1, PluralCategory.one), (0, .other), (2, .other), (21, .other)])
    func englishCountsFallInOneOrOther(count: Int, category: PluralCategory) {
        #expect(AppLanguage.en.pluralCategory(of: count) == category)
    }

    @Test func aCountedPhraseTakesTheFormOfItsCount() {
        let verses = PoolLoc.verseCount
        #expect(AppLanguage.uk.t(verses, count: 1) == "1 вірш")
        #expect(AppLanguage.uk.t(verses, count: 3) == "3 вірші")
        #expect(AppLanguage.uk.t(verses, count: 5) == "5 віршів")
        #expect(AppLanguage.uk.t(verses, count: 21) == "21 вірш")
        #expect(AppLanguage.en.t(verses, count: 1) == "1 verse")
        #expect(AppLanguage.en.t(verses, count: 2) == "2 verses")
    }

    @Test(arguments: [
        ([String](), AppLanguage.en), (["uk-UA"], .uk), (["en-US", "uk-UA"], .en), (["ru-UA", "uk-UA"], .uk),
        (["de-DE", "fr-FR"], .en), (["uk"], .uk),
    ])
    func theSystemLanguageChoosesTheFirstSupportedPreference(preferred: [String], expected: AppLanguage) {
        #expect(AppLanguage.matching(preferredLanguages: preferred) == expected)
    }
}
