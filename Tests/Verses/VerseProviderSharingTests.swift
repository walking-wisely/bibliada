import Foundation
import Testing

/// Two verse providers over one real suite stand in for the app and the widget drawing from the
/// shared App Group. Each has its own cache and bag values and its own generator.
struct VerseProviderSharingTests {
    @Test(arguments: [0, 1, 7, 42, 2026] as [UInt64])
    func appAndWidgetDrawFromOneBag(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let keys = VerseProviderFixtures.commonKeys
        let pool = VerseProviderFixtures.pool(keys)
        let app = VerseProviderFixtures.provider(suite, pool: pool, seed: seed)
        let widget = VerseProviderFixtures.provider(suite, pool: pool, seed: seed &+ 1000)

        var drawn: [Verse] = []
        for index in 0..<keys.count {
            let provider = index.isMultiple(of: 2) ? app : widget
            drawn.append(await provider.nextVerse(enabledTranslations: ["WEB"]))
        }

        #expect(Set(drawn) == VerseProviderFixtures.verses(keys, in: "WEB"))
    }

    @Test(arguments: 0..<20 as Range<UInt64>)
    func aCuratedVerseIsNotTheVerseTheOtherProviderJustDrew(seed: UInt64) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let empty = VersePool(name: "Empty", rules: [])
        let widget = VerseProviderFixtures.provider(suite, pool: empty, seed: seed)
        let app = VerseProviderFixtures.provider(suite, pool: empty, seed: seed)

        let widgetVerse = await widget.nextVerse(enabledTranslations: ["WEB"])
        let appVerse = await app.nextVerse(enabledTranslations: ["WEB"])

        #expect(appVerse != widgetVerse)
    }
}
