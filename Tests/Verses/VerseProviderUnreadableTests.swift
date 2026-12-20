import Foundation
import Testing

/// What a draw does to stored bag and cache data it cannot read: the bytes stay somewhere in the
/// suite, whichever key keeps them.
struct VerseProviderUnreadableTests {
    @Test func aDrawKeepsAnUnreadableBag() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        VerseProviderFixtures.storeUnreadableBag(in: suite)
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(VerseProviderFixtures.commonKeys), seed: 1)

        _ = await provider.nextVerse(enabledTranslations: ["WEB"])

        #expect(VerseProviderFixtures.suiteHolds(VerseProviderFixtures.garbage, in: suite))
    }

    @Test func aDrawKeepsAnUnreadableCachedVerse() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        VerseProviderFixtures.storeUnreadableCache(in: suite)
        let provider = VerseProviderFixtures.provider(suite, pool: VerseProviderFixtures.pool(VerseProviderFixtures.commonKeys), seed: 1)

        _ = await provider.nextVerse(enabledTranslations: ["WEB"])

        #expect(VerseProviderFixtures.suiteHolds(VerseProviderFixtures.garbage, in: suite))
    }
}
