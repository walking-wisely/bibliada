import Foundation
import CoreGraphics

/// `CGRect` stored as four named `Double`s, independent of `CGRect`'s own Codable form.
struct CodableRect: Codable {
    /// Origin x.
    var x: Double
    /// Origin y.
    var y: Double
    /// Width.
    var width: Double
    /// Height.
    var height: Double

    /// Copies `rect`'s origin and size.
    init(_ rect: CGRect) {
        x = Double(rect.origin.x)
        y = Double(rect.origin.y)
        width = Double(rect.size.width)
        height = Double(rect.size.height)
    }

    /// The rectangle as a `CGRect`.
    var rect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

/// The stored JSON form of `AppSettings`, shared by the app and the widget.
///
/// Released versions wrote this format, so decoding must accept every older shape: keys added
/// later are optional, and the legacy `frequency` and `enabledTranslationIDs` keys still migrate.
/// Keys it does not know are ignored. Data that is not a JSON object decodes to `nil`.
///
/// Settings are the person's own choices, so an object is read field by field: a field that cannot
/// be read, because its value has the wrong type or one the decoding rejects, or because a required
/// key is absent, falls back and every other field keeps its stored value. A field that falls back
/// takes the value it gets when its key is absent, or for a required key the value in
/// `AppSettings.default`; a legacy key that cannot be read, when it is read, counts for the field it
/// migrates to. `decodeReportingFallbacks(_:)` says whether any field fell back. A value the codec
/// maps on purpose, such as an unknown font design to the default font, is not a fallback.
///
/// Encoding writes the current keys only, and decoding its output gives back the same `AppSettings`.
struct StoredSettings: SalvagingCodable {
    /// Stored as `theme`; required.
    var theme: GradientTheme
    /// Stored as `refreshMinutes`; when absent it comes from the legacy `frequency` key, else the default.
    var refreshMinutes: Int
    /// Stored as `font`; `FontChoice.default` when absent.
    var font: FontChoice
    /// Stored as `overlayEnabled`; required.
    var overlayEnabled: Bool
    /// Stored as `overlayFrame`; required.
    var overlayFrame: CodableRect
    /// Stored as `fontScale`; required.
    var fontScale: Double
    /// Stored as `showReference`; required.
    var showReference: Bool
    /// Stored as `translationID`; when absent it is the first sorted id of the legacy `enabledTranslationIDs`, else the default.
    var translationID: String
    /// Stored as `language`; the system default when absent.
    var language: AppLanguage
    /// Stored as `activePoolID`; omitted when `nil`, which means the curated pool.
    var activePoolID: UUID?
    /// Stored as `cornerRadius`; required.
    var cornerRadius: Double
    /// Stored as `opacity`; required.
    var opacity: Double
    /// Stored as `positionLocked`; when absent it takes `clickThrough`.
    var positionLocked: Bool
    /// Stored as `clickThrough`; required, so it is still written.
    var clickThrough: Bool

    /// Whether a field could not be read and fell back when this value was decoded; false when
    /// built from `AppSettings`. Not stored.
    let fellBack: Bool

    /// The same as `fellBack`.
    var leftSomethingOut: Bool { fellBack }

    /// Decodes any released settings shape field by field, filling or migrating keys older versions lack.
    init(from decoder: any Decoder) throws {
        let fields = FieldReader(try decoder.container(keyedBy: CodingKeys.self))
        let defaults = AppSettings.default
        theme = fields.required(.theme, else: defaults.theme)
        // Absent before font choice shipped.
        font = fields.optional(FontChoice.self, .font) ?? .default
        overlayEnabled = fields.required(.overlayEnabled, else: defaults.overlayEnabled)
        overlayFrame = fields.required(.overlayFrame, else: CodableRect(defaults.overlayFrame))
        fontScale = fields.required(.fontScale, else: defaults.fontScale)
        showReference = fields.required(.showReference, else: defaults.showReference)
        // Older blobs hold a set `enabledTranslationIDs`; take its first id.
        translationID = fields.optional(String.self, .translationID)
            ?? fields.optional(Set<String>.self, .enabledTranslationIDs)?.sorted().first
            ?? BundledTranslations.defaultID
        // Absent before the language switch shipped.
        language = fields.optional(AppLanguage.self, .language) ?? .systemDefault
        // Absent before verse pools shipped; nil means the curated pool.
        activePoolID = fields.optional(UUID.self, .activePoolID)
        cornerRadius = fields.required(.cornerRadius, else: defaults.cornerRadius)
        opacity = fields.required(.opacity, else: defaults.opacity)
        // `positionLocked` is absent in older blobs; it inherits `clickThrough`, which
        // locked the card the same way.
        clickThrough = fields.required(.clickThrough, else: defaults.clickThrough)
        positionLocked = fields.optional(Bool.self, .positionLocked) ?? clickThrough
        refreshMinutes = fields.optional(Int.self, .refreshMinutes)
            ?? fields.optional(UpdateFrequency.self, .frequency).map { Int($0.interval / 60) }
            ?? defaults.refreshMinutes
        fellBack = fields.fellBack
    }

    /// Encodes the current keys only; the legacy coding keys block the synthesized encoder.
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(theme, forKey: .theme)
        try container.encode(refreshMinutes, forKey: .refreshMinutes)
        try container.encode(font, forKey: .font)
        try container.encode(overlayEnabled, forKey: .overlayEnabled)
        try container.encode(overlayFrame, forKey: .overlayFrame)
        try container.encode(fontScale, forKey: .fontScale)
        try container.encode(showReference, forKey: .showReference)
        try container.encode(translationID, forKey: .translationID)
        try container.encode(language, forKey: .language)
        try container.encodeIfPresent(activePoolID, forKey: .activePoolID)
        try container.encode(cornerRadius, forKey: .cornerRadius)
        try container.encode(opacity, forKey: .opacity)
        try container.encode(positionLocked, forKey: .positionLocked)
        try container.encode(clickThrough, forKey: .clickThrough)
    }

    /// The legacy keys decoding migrates and encoding drops on purpose.
    static let migratedKeys: Set<String> = [CodingKeys.frequency.stringValue, CodingKeys.enabledTranslationIDs.stringValue]

    fileprivate enum CodingKeys: String, CodingKey {
        case theme, refreshMinutes, font, overlayEnabled, overlayFrame
        case fontScale, showReference, translationID, language, activePoolID, cornerRadius, opacity, positionLocked, clickThrough
        // Legacy keys, decoded but never written.
        case frequency, enabledTranslationIDs
    }

    /// Copies `settings` into the stored form.
    init(_ settings: AppSettings) {
        theme = settings.theme
        refreshMinutes = settings.refreshMinutes
        font = settings.font
        overlayEnabled = settings.overlayEnabled
        overlayFrame = CodableRect(settings.overlayFrame)
        fontScale = settings.fontScale
        showReference = settings.showReference
        translationID = settings.translationID
        language = settings.language
        activePoolID = settings.activePoolID
        cornerRadius = settings.cornerRadius
        opacity = settings.opacity
        positionLocked = settings.positionLocked
        clickThrough = settings.clickThrough
        fellBack = false
    }

    /// The stored values as `AppSettings`.
    var settings: AppSettings {
        AppSettings(
            theme: theme,
            refreshMinutes: refreshMinutes,
            font: font,
            overlayEnabled: overlayEnabled,
            overlayFrame: overlayFrame.rect,
            fontScale: fontScale,
            showReference: showReference,
            translationID: translationID,
            language: language,
            activePoolID: activePoolID,
            cornerRadius: cornerRadius,
            opacity: opacity,
            positionLocked: positionLocked,
            clickThrough: clickThrough
        )
    }

    /// Encodes `settings` as stored JSON.
    static func encode(_ settings: AppSettings) -> Data? {
        try? JSONEncoder().encode(StoredSettings(settings))
    }

    /// Decodes stored JSON, or `nil` if it is not a JSON object.
    static func decode(_ data: Data) -> AppSettings? {
        decodeReportingFallbacks(data)?.settings
    }

    /// Decodes stored JSON and whether a field fell back, or `nil` if it is not a JSON object.
    static func decodeReportingFallbacks(_ data: Data) -> (settings: AppSettings, fellBack: Bool)? {
        guard let stored = read(data).value else { return nil }
        return (stored.settings, stored.fellBack)
    }

    /// Reads a stored value through `JSONIngest` as the settings it is.
    static func read(_ stored: Any?) -> JSONIngest.Read<StoredSettings> {
        JSONIngest.personAuthored(.settings, stored, as: StoredSettings.self)
    }
}

/// Reads one settings field at a time from a keyed container, giving a field that cannot be read
/// its fallback and remembering that one did. Used only while one `StoredSettings` decodes.
private final class FieldReader {
    /// The stored settings object.
    private let container: KeyedDecodingContainer<StoredSettings.CodingKeys>
    /// Whether a field read so far could not be read.
    private(set) var fellBack = false

    /// Reads from `container`.
    init(_ container: KeyedDecodingContainer<StoredSettings.CodingKeys>) {
        self.container = container
    }

    /// The value under `key`, or `fallback` when it is absent or cannot be read.
    func required<T: Decodable>(_ key: StoredSettings.CodingKeys, else fallback: T) -> T {
        do {
            return try container.decode(T.self, forKey: key)
        } catch {
            fellBack = true
            return fallback
        }
    }

    /// The value under `key`, or `nil` when it is absent, null or cannot be read.
    func optional<T: Decodable>(_ type: T.Type, _ key: StoredSettings.CodingKeys) -> T? {
        do {
            return try container.decodeIfPresent(type, forKey: key)
        } catch {
            fellBack = true
            return nil
        }
    }
}
