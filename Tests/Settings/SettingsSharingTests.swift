import CoreGraphics
import Foundation
import Testing

/// The settings slice end to end: two `SettingsStore` values over one real suite stand in for
/// the app and the widget sharing the App Group. Each test seeds the suite or changes one store
/// and reads the result through the other.
@MainActor
struct SettingsSharingTests {
    /// Settings with every field away from `AppSettings.default`, so a dropped field shows.
    static let everyFieldChanged = AppSettings(
        theme: GradientTheme.presets[2].theme,
        refreshMinutes: 95,
        font: .family("Georgia"),
        overlayEnabled: false,
        overlayFrame: CGRect(x: 12.5, y: -300, width: 480.25, height: 200),
        fontScale: 1.75,
        showReference: false,
        translationID: "KJV",
        language: .uk,
        activePoolID: UUID(uuidString: "5B0C2E1A-7D3F-4C61-9A8E-2F4B6D8C0E13"),
        cornerRadius: 7.5,
        opacity: 0.45,
        positionLocked: false,
        clickThrough: true
    )

    @Test func everyFieldOneStoreWritesReachesTheOtherAfterReload() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        app.settings = Self.everyFieldChanged
        await app.flush()
        await widget.reload()

        #expect(widget.settings == Self.everyFieldChanged)
    }

    @Test func aStoreOpenedAfterTheOtherChangedSettingsStartsWithThem() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = SettingsStore(defaults: suite.defaults, isShared: true)

        app.settings = Self.everyFieldChanged
        await app.flush()
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(widget.settings == Self.everyFieldChanged)
    }

    @Test func changesTravelBothWaysBetweenTheTwoStores() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        app.settings = Self.everyFieldChanged
        await app.flush()
        await widget.reload()
        widget.settings.overlayFrame = CGRect(x: -1920, y: 0.5, width: 300, height: 640)
        await widget.flush()
        widget.settings.fontScale = 0.6
        await widget.flush()
        await app.reload()

        var expected = Self.everyFieldChanged
        expected.overlayFrame = CGRect(x: -1920, y: 0.5, width: 300, height: 640)
        expected.fontScale = 0.6
        #expect(app.settings == expected)
    }

    @Test func aClearedActivePoolReachesTheOtherStoreAsTheCuratedPool() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        app.settings = Self.everyFieldChanged
        await app.flush()
        await widget.reload()
        app.settings.activePoolID = nil
        await app.flush()
        await widget.reload()

        #expect(widget.settings.activePoolID == nil)
        #expect(widget.settings.translationID == "KJV")
    }

    @Test func aStoreRunsOnDefaultsWhenTheSuiteIsEmptiedUnderIt() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)
        app.settings = Self.everyFieldChanged
        await app.flush()
        await widget.reload()

        suite.defaults.removePersistentDomain(forName: suite.name)
        await widget.reload()

        #expect(widget.settings == AppSettings.default)
    }

    @Test func theNextChangeAfterTheSuiteWasEmptiedReachesTheOtherStoreWhole() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)
        app.settings = Self.everyFieldChanged
        await app.flush()

        suite.defaults.removePersistentDomain(forName: suite.name)
        await widget.reload()
        app.settings.opacity = 0.9
        await app.flush()
        await widget.reload()

        var expected = Self.everyFieldChanged
        expected.opacity = 0.9
        #expect(widget.settings == expected)
    }

    @Test(arguments: SettingsSharingSeeds.unreadable)
    func aStoreOverUnreadableSettingsStartsOnDefaults(seed: SettingsSharingSeed) {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.bytes, forKey: SettingsSharingSeeds.key)

        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(widget.settings == AppSettings.default)
    }

    @Test(arguments: SettingsSharingSeeds.unreadable)
    func aStoreReloadingUnreadableSettingsRunsOnDefaults(seed: SettingsSharingSeed) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)
        app.settings = Self.everyFieldChanged
        await app.flush()
        await widget.reload()

        suite.defaults.set(seed.bytes, forKey: SettingsSharingSeeds.key)
        await widget.reload()

        #expect(widget.settings == AppSettings.default)
    }

    @Test(arguments: SettingsSharingSeeds.unreadable)
    func aChangeOverUnreadableSettingsReachesTheOtherStore(seed: SettingsSharingSeed) async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(seed.bytes, forKey: SettingsSharingSeeds.key)
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        app.settings.fontScale = 1.5
        await app.flush()
        await widget.reload()

        var expected = AppSettings.default
        expected.fontScale = 1.5
        #expect(widget.settings == expected)
    }

    @Test func settingsFromTheFirstReleasedShapeReadWithTheirFrequencyAndClickThroughMigrated() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(Data(SettingsSharingSeeds.firstReleasedShape.utf8), forKey: SettingsSharingSeeds.key)

        let app = SettingsStore(defaults: suite.defaults, isShared: true)

        let settings = app.settings
        #expect(settings.theme == SettingsSharingSeeds.storedTheme)
        #expect(settings.refreshMinutes == 180)
        #expect(settings.font == .default)
        #expect(settings.overlayEnabled == false)
        #expect(settings.overlayFrame == CGRect(x: 100, y: 200, width: 320, height: 280))
        #expect(settings.fontScale == 1.25)
        #expect(settings.showReference == false)
        #expect(settings.cornerRadius == 12)
        #expect(settings.opacity == 0.8)
        #expect(settings.positionLocked == true)
        #expect(settings.clickThrough == true)
        #expect(settings.translationID == BundledTranslations.defaultID)
        #expect(settings.language == .systemDefault)
        #expect(settings.activePoolID == nil)
    }

    @Test func settingsFromTheMultipleTranslationsShapeReadWithTheFirstSortedTranslation() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(Data(SettingsSharingSeeds.multipleTranslationsShape.utf8), forKey: SettingsSharingSeeds.key)

        let app = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(app.settings.translationID == "KJV")
        #expect(app.settings.refreshMinutes == 45)
        #expect(app.settings.font == .system(.rounded))
        #expect(app.settings.positionLocked == false)
        #expect(app.settings.clickThrough == true)
    }

    @Test func settingsFromTheShapeBeforeVersePoolsReadWithTheCuratedPool() {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(Data(SettingsSharingSeeds.beforePoolsShape.utf8), forKey: SettingsSharingSeeds.key)

        let app = SettingsStore(defaults: suite.defaults, isShared: true)

        #expect(app.settings.translationID == "UKRK")
        #expect(app.settings.language == .uk)
        #expect(app.settings.font == .family("Georgia"))
        #expect(app.settings.activePoolID == nil)
    }

    @Test func migratedReleasedSettingsSurviveAChangeAndReachTheOtherStore() async {
        let suite = DefaultsSuite()
        defer { suite.drop() }
        suite.defaults.set(Data(SettingsSharingSeeds.firstReleasedShape.utf8), forKey: SettingsSharingSeeds.key)
        let app = SettingsStore(defaults: suite.defaults, isShared: true)
        let widget = SettingsStore(defaults: suite.defaults, isShared: true)

        app.settings.showReference = true
        await app.flush()
        await widget.reload()

        #expect(widget.settings.showReference == true)
        #expect(widget.settings.refreshMinutes == 180)
        #expect(widget.settings.positionLocked == true)
        #expect(widget.settings.theme == SettingsSharingSeeds.storedTheme)
        #expect(widget.settings.overlayFrame == CGRect(x: 100, y: 200, width: 320, height: 280))
    }
}

/// One stored value to seed under the settings key, labelled so a parameterized failure names it.
struct SettingsSharingSeed: Sendable, CustomTestStringConvertible {
    /// What the bytes stand for, such as "garbage bytes".
    let label: String
    /// The raw value stored under the settings key; may be empty or not UTF-8.
    let bytes: Data

    /// The label, shown as the test argument.
    var testDescription: String { label }
}

/// Stored values for the settings slice tests: released JSON shapes and unreadable ones.
///
/// The released shapes are written out by hand from the stored form at each point in the
/// history of `StoredSettings`; they are never regenerated from the current encoder.
enum SettingsSharingSeeds {
    /// The defaults key released versions store settings under.
    static let key = "appSettings"

    /// The theme every released shape below stores.
    static let storedTheme = GradientTheme(
        startColor: RGBAColor(red: 0.1, green: 0.2, blue: 0.3, alpha: 1),
        endColor: RGBAColor(red: 0.4, green: 0.5, blue: 0.6, alpha: 0.75),
        angle: 90,
        textColor: RGBAColor(red: 1, green: 1, blue: 0.9, alpha: 1)
    )

    /// JSON of `storedTheme`, as the synthesized `GradientTheme` coding writes it.
    static let storedThemeJSON = """
    {"startColor":{"red":0.1,"green":0.2,"blue":0.3,"alpha":1},\
    "endColor":{"red":0.4,"green":0.5,"blue":0.6,"alpha":0.75},\
    "angle":90,\
    "textColor":{"red":1,"green":1,"blue":0.9,"alpha":1}}
    """

    /// The oldest shape: a fixed `frequency`, `clickThrough` without `positionLocked`, no font, translation, language or pool.
    static let firstReleasedShape = """
    {"theme":\(storedThemeJSON),\
    "frequency":"every3Hours",\
    "overlayEnabled":false,\
    "overlayFrame":{"x":100,"y":200,"width":320,"height":280},\
    "fontScale":1.25,\
    "showReference":false,\
    "cornerRadius":12,\
    "opacity":0.8,\
    "clickThrough":true}
    """

    /// The shape with a set of enabled translations instead of one `translationID`.
    static let multipleTranslationsShape = """
    {"theme":\(storedThemeJSON),\
    "refreshMinutes":45,\
    "font":"system:rounded",\
    "overlayEnabled":true,\
    "overlayFrame":{"x":0,"y":0,"width":360,"height":360},\
    "fontScale":1,\
    "showReference":true,\
    "enabledTranslationIDs":["WEB","KJV","UKRK"],\
    "cornerRadius":20,\
    "opacity":1,\
    "positionLocked":false,\
    "clickThrough":true}
    """

    /// The shape with one translation and a language but no `activePoolID`.
    static let beforePoolsShape = """
    {"theme":\(storedThemeJSON),\
    "refreshMinutes":60,\
    "font":"Georgia",\
    "overlayEnabled":true,\
    "overlayFrame":{"x":0,"y":0,"width":360,"height":360},\
    "fontScale":1,\
    "showReference":true,\
    "translationID":"UKRK",\
    "language":"uk",\
    "cornerRadius":20,\
    "opacity":1,\
    "positionLocked":true,\
    "clickThrough":false}
    """

    /// Values no released version can decode: bytes that are not JSON, nothing at all, and JSON that is not an object.
    static let unreadable: [SettingsSharingSeed] = [
        SettingsSharingSeed(label: "garbage bytes", bytes: Data([0xFF, 0xFE, 0x00, 0x42, 0x9C])),
        SettingsSharingSeed(label: "empty data", bytes: Data()),
        SettingsSharingSeed(label: "JSON that is not an object", bytes: Data(#"["theme","Indigo Dusk"]"#.utf8)),
    ]
}
