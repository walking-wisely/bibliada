import CoreGraphics
import Foundation
import Testing

/// Pins the `StoredSettings` codec against the settings blobs older builds wrote, kept under `Tests/Samples/Settings`.
struct StoredSettingsTests {
    /// The theme every sample stores.
    static let sampleTheme = GradientTheme(
        startColor: RGBAColor(red: 0.98, green: 0.78, blue: 0.62),
        endColor: RGBAColor(red: 0.93, green: 0.51, blue: 0.55),
        angle: 135,
        textColor: RGBAColor(red: 0.25, green: 0.1, blue: 0.12)
    )

    /// The overlay frame every sample stores.
    static let sampleFrame = CGRect(x: 120, y: 80, width: 420, height: 300)

    /// Reads a sample blob by its file name without extension.
    static func sample(_ name: String) throws -> Data {
        let url = try #require(Bundle(for: SampleBundleMarker.self).url(forResource: name, withExtension: "json"))
        return try Data(contentsOf: url)
    }

    /// Decodes a JSON object written as a Swift dictionary.
    static func decode(_ object: [String: Any]) throws -> AppSettings? {
        StoredSettings.decode(try JSONSerialization.data(withJSONObject: object))
    }

    /// A complete current-shape blob as a dictionary, for tests that change one key.
    static func currentObject() throws -> [String: Any] {
        let data = try sample("with-active-pool")
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test func theOldestPreReleaseShapeDecodesWithItsMigrations() throws {
        let settings = try #require(StoredSettings.decode(try Self.sample("legacy-frequency-before-font-and-lock")))
        #expect(settings.theme == Self.sampleTheme)
        #expect(settings.refreshMinutes == 6 * 60)
        #expect(settings.font == .default)
        #expect(settings.overlayEnabled)
        #expect(settings.overlayFrame == Self.sampleFrame)
        #expect(settings.fontScale == 1.4)
        #expect(!settings.showReference)
        #expect(settings.translationID == BundledTranslations.defaultID)
        #expect(settings.language == .systemDefault)
        #expect(settings.activePoolID == nil)
        #expect(settings.cornerRadius == 12)
        #expect(settings.opacity == 0.8)
        #expect(settings.positionLocked)
        #expect(settings.clickThrough)
    }

    @Test func settingsWrittenBeforeTranslationsDecodeWithTheDefaultTranslationAndSystemLanguage() throws {
        let settings = try #require(StoredSettings.decode(try Self.sample("before-translations")))
        #expect(settings.theme == Self.sampleTheme)
        #expect(settings.refreshMinutes == 90)
        #expect(settings.font == .family("Georgia"))
        #expect(settings.overlayFrame == Self.sampleFrame)
        #expect(settings.translationID == BundledTranslations.defaultID)
        #expect(settings.language == .systemDefault)
        #expect(settings.activePoolID == nil)
        #expect(!settings.positionLocked)
        #expect(!settings.clickThrough)
    }

    @Test func settingsWithTheLegacyTranslationSetTakeItsFirstSortedID() throws {
        let settings = try #require(StoredSettings.decode(try Self.sample("enabled-translation-ids")))
        #expect(settings.translationID == "KJV")
        #expect(settings.font == .system(.rounded))
        #expect(settings.refreshMinutes == 90)
    }

    @Test func settingsWrittenBeforeVersePoolsDecodeWithTheCuratedPool() throws {
        let settings = try #require(StoredSettings.decode(try Self.sample("before-verse-pools")))
        #expect(settings.translationID == "KULISH")
        #expect(settings.language == .uk)
        #expect(settings.activePoolID == nil)
        #expect(settings.cornerRadius == 12)
        #expect(settings.opacity == 0.8)
    }

    @Test func settingsWithAnActivePoolDecodeItsID() throws {
        let settings = try #require(StoredSettings.decode(try Self.sample("with-active-pool")))
        #expect(settings.activePoolID == UUID(uuidString: "6F1C2B3A-4D5E-4F60-8A7B-9C0D1E2F3A4B"))
        #expect(settings.translationID == "KULISH")
        #expect(settings.language == .uk)
    }

    @Test(arguments: [
        "legacy-frequency-before-font-and-lock",
        "before-translations",
        "enabled-translation-ids",
        "before-verse-pools",
        "with-active-pool",
    ])
    func everySampleSurvivesAnEncodeAndDecodeUnchanged(name: String) throws {
        let settings = try #require(StoredSettings.decode(try Self.sample(name)))
        let encoded = try #require(StoredSettings.encode(settings))
        #expect(StoredSettings.decode(encoded) == settings)
    }

    @Test func settingsWithEveryFieldChangedSurviveAnEncodeAndDecode() throws {
        let settings = AppSettings(
            theme: Self.sampleTheme,
            refreshMinutes: 7,
            font: .family("Menlo"),
            overlayEnabled: false,
            overlayFrame: CGRect(x: -300.5, y: 12.25, width: 250, height: 199.75),
            fontScale: 0.6,
            showReference: false,
            translationID: "KJV",
            language: .uk,
            activePoolID: UUID(),
            cornerRadius: 0,
            opacity: 0.2,
            positionLocked: false,
            clickThrough: true
        )
        let encoded = try #require(StoredSettings.encode(settings))
        #expect(StoredSettings.decode(encoded) == settings)
    }

    @Test func encodingWritesTheCurrentKeysAndOmitsANilPool() throws {
        let current: Set<String> = [
            "theme", "refreshMinutes", "font", "overlayEnabled", "overlayFrame", "fontScale", "showReference",
            "translationID", "language", "cornerRadius", "opacity", "positionLocked", "clickThrough",
        ]
        var settings = AppSettings.default
        let withoutPool = try #require(StoredSettings.encode(settings))
        let withoutPoolKeys = try #require(try JSONSerialization.jsonObject(with: withoutPool) as? [String: Any]).keys
        #expect(Set(withoutPoolKeys) == current)

        settings.activePoolID = UUID()
        let withPool = try #require(StoredSettings.encode(settings))
        let withPoolKeys = try #require(try JSONSerialization.jsonObject(with: withPool) as? [String: Any]).keys
        #expect(Set(withPoolKeys) == current.union(["activePoolID"]))
    }

    @Test func refreshMinutesWinsOverTheLegacyFrequency() throws {
        var object = try Self.currentObject()
        object["frequency"] = "daily"
        #expect(try Self.decode(object)?.refreshMinutes == 90)
    }

    @Test(arguments: [("hourly", 60), ("every3Hours", 180), ("every12Hours", 720), ("daily", 1440)])
    func theLegacyFrequencyBecomesItsIntervalInMinutes(frequency: String, minutes: Int) throws {
        var object = try Self.currentObject()
        object["refreshMinutes"] = nil
        object["frequency"] = frequency
        #expect(try Self.decode(object)?.refreshMinutes == minutes)
    }

    @Test func refreshMinutesIsTheDefaultWhenNeitherItNorTheLegacyFrequencyIsStored() throws {
        var object = try Self.currentObject()
        object["refreshMinutes"] = nil
        #expect(try Self.decode(object)?.refreshMinutes == AppSettings.default.refreshMinutes)
    }

    @Test func translationIDWinsOverTheLegacyTranslationSet() throws {
        var object = try Self.currentObject()
        object["enabledTranslationIDs"] = ["KJV"]
        #expect(try Self.decode(object)?.translationID == "KULISH")
    }

    @Test func anEmptyLegacyTranslationSetGivesTheDefaultTranslation() throws {
        var object = try Self.currentObject()
        object["translationID"] = nil
        object["enabledTranslationIDs"] = [String]()
        #expect(try Self.decode(object)?.translationID == BundledTranslations.defaultID)
    }

    @Test func aTranslationIDThatIsNotBundledIsKeptAsStored() throws {
        var object = try Self.currentObject()
        object["translationID"] = "NOT-BUNDLED"
        #expect(try Self.decode(object)?.translationID == "NOT-BUNDLED")
    }

    @Test(arguments: [true, false])
    func positionLockedTakesClickThroughWhenAbsent(clickThrough: Bool) throws {
        var object = try Self.currentObject()
        object["positionLocked"] = nil
        object["clickThrough"] = clickThrough
        let settings = try #require(try Self.decode(object))
        #expect(settings.positionLocked == clickThrough)
        #expect(settings.clickThrough == clickThrough)
    }

    @Test func storedPositionLockedWinsOverClickThrough() throws {
        var object = try Self.currentObject()
        object["positionLocked"] = true
        object["clickThrough"] = false
        #expect(try Self.decode(object)?.positionLocked == true)
    }

    @Test func keysTheCodecDoesNotKnowAreIgnored() throws {
        var object = try Self.currentObject()
        object["addedByANewerVersion"] = ["nested": 1]
        object["anotherNewKey"] = "value"
        let expected = try #require(StoredSettings.decode(try Self.sample("with-active-pool")))
        #expect(try Self.decode(object) == expected)
    }

    @Test(arguments: [
        "theme", "overlayEnabled", "overlayFrame", "fontScale", "showReference", "cornerRadius", "opacity",
        "clickThrough",
    ])
    func aMissingRequiredKeyMakesTheSettingsUnreadable(key: String) throws {
        var object = try Self.currentObject()
        object[key] = nil
        #expect(try Self.decode(object) == nil)
    }

    @Test(arguments: [
        ("theme", #""Indigo Dusk""#),
        ("overlayEnabled", #""yes""#),
        ("overlayFrame", "[1, 2, 3, 4]"),
        ("fontScale", #""large""#),
        ("showReference", "3"),
        ("cornerRadius", #""round""#),
        ("opacity", "true"),
        ("clickThrough", #""on""#),
    ])
    func aRequiredKeyOfTheWrongTypeMakesTheSettingsUnreadable(key: String, json: String) throws {
        var object = try Self.currentObject()
        object[key] = try JSONSerialization.jsonObject(with: Data(json.utf8), options: .fragmentsAllowed)
        #expect(try Self.decode(object) == nil)
    }

    @Test(arguments: [Data(), Data("not json".utf8), Data("[]".utf8), Data("\"settings\"".utf8), Data("{}".utf8)])
    func dataThatIsNotASettingsObjectIsUnreadable(data: Data) {
        #expect(StoredSettings.decode(data) == nil)
    }
}

/// Locates the test bundle that holds the sample blobs.
private final class SampleBundleMarker {}
