import Foundation
import Testing

/// Pins `PoolNaming`: the label of the curated and of a blank-named pool, the name an exported
/// document carries, and a suggested file name that is never blank, hidden or a path.
struct PoolNamingTests {
    @Test(arguments: AppLanguage.allCases)
    func curatedIsLabelledWithItsLocalizedNameAndOthersAsStored(language: AppLanguage) {
        #expect(PoolNaming.displayName(of: .curated, in: language) == language.t(PoolLoc.curatedPoolName))
        #expect(PoolNaming.displayName(of: VersePool(name: " Comfort ", rules: []), in: language) == " Comfort ")
    }

    @Test(arguments: ["", " ", "\n\t "])
    func aBlankNameIsLabelledAndExportedAsTheUntitledName(name: String) {
        let pool = VersePool(name: name, rules: [])
        for language in AppLanguage.allCases {
            let untitled = language.t(PoolLoc.untitledPoolName)
            #expect(!untitled.trimmingCharacters(in: .whitespaces).isEmpty)
            #expect(PoolNaming.displayName(of: pool, in: language) == untitled)
            #expect(PoolNaming.exportedName(of: pool, in: language) == untitled)
        }
    }

    @Test func theExportedNameOfANamedPoolIsItsStoredName() {
        #expect(PoolNaming.exportedName(of: VersePool(name: " Psalms: 1/2 ", rules: []), in: .en) == " Psalms: 1/2 ")
        #expect(PoolNaming.exportedName(of: .curated, in: .uk) == VersePool.curated.name)
    }

    @Test(arguments: [
        ("Comfort", "Comfort"),
        ("Psalms 1/2", "Psalms 1-2"),
        ("Time: morning", "Time- morning"),
        ("..hidden", "hidden"),
        ("  padded  ", "padded"),
        ("two\nlines\u{0007}", "two lines"),
        ("Утіха", "Утіха"),
    ])
    func aSuggestedFileNameKeepsTheNameButNoPathSeparatorColonLeadingDotOrControlCharacter(name: String, base: String) {
        let pool = VersePool(name: name, rules: [])
        #expect(PoolNaming.suggestedFileName(for: pool, as: .bibliadaPoolDocument, in: .en) == "\(base).bibliadapool")
        #expect(PoolNaming.suggestedFileName(for: pool, as: .plainText, in: .en) == "\(base).txt")
    }

    @Test(arguments: ["", "   ", ".", "...", "/", "\u{0007}"])
    func aSuggestedFileNameIsNeverBlankOrHidden(name: String) {
        for language in AppLanguage.allCases {
            let file = PoolNaming.suggestedFileName(for: VersePool(name: name, rules: []), as: .bibliadaPoolDocument, in: language)
            let base = String(file.dropLast(".bibliadapool".count))
            #expect(file.hasSuffix(".bibliadapool"))
            #expect(!base.trimmingCharacters(in: .whitespaces).isEmpty, "\(name.debugDescription) gives \(file)")
            #expect(!file.hasPrefix("."))
            #expect(!file.contains("/"))
        }
    }

    @Test func aNameOfExactlyTheByteLimitIsKeptWholeAndOneByteMoreIsCut() {
        let exact = String(repeating: "a", count: PoolNaming.maxFileNameBytes)

        #expect(PoolNaming.suggestedFileName(for: VersePool(name: exact, rules: []), as: .plainText, in: .en) == exact + ".txt")
        #expect(PoolNaming.suggestedFileName(for: VersePool(name: exact + "b", rules: []), as: .plainText, in: .en) == exact + ".txt")
    }

    @Test func aLongNameIsCutToTheByteLimitOnACharacterBoundary() {
        let name = String(repeating: "Псалом ", count: 60)
        let file = PoolNaming.suggestedFileName(for: VersePool(name: name, rules: []), as: .plainText, in: .en)
        let base = String(file.dropLast(".txt".count))
        #expect(base.utf8.count <= PoolNaming.maxFileNameBytes)
        #expect(base.utf8.count > PoolNaming.maxFileNameBytes - 16)
        #expect(name.hasPrefix(base))
    }
}
