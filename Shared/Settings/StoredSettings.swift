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
struct StoredSettings: Codable {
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

    /// Decodes any released settings shape, filling or migrating keys older versions lack.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        theme = try container.decode(GradientTheme.self, forKey: .theme)
        // Absent before font choice shipped.
        font = try container.decodeIfPresent(FontChoice.self, forKey: .font) ?? .default
        overlayEnabled = try container.decode(Bool.self, forKey: .overlayEnabled)
        overlayFrame = try container.decode(CodableRect.self, forKey: .overlayFrame)
        fontScale = try container.decode(Double.self, forKey: .fontScale)
        showReference = try container.decode(Bool.self, forKey: .showReference)
        // Older blobs hold a set `enabledTranslationIDs`; take its first id.
        if let single = try container.decodeIfPresent(String.self, forKey: .translationID) {
            translationID = single
        } else if let legacySet = try container.decodeIfPresent(Set<String>.self, forKey: .enabledTranslationIDs), let first = legacySet.sorted().first {
            translationID = first
        } else {
            translationID = BundledTranslations.defaultID
        }
        // Absent before the language switch shipped.
        language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .systemDefault
        // Absent before verse pools shipped; nil means the curated pool.
        activePoolID = try container.decodeIfPresent(UUID.self, forKey: .activePoolID)
        cornerRadius = try container.decode(Double.self, forKey: .cornerRadius)
        opacity = try container.decode(Double.self, forKey: .opacity)
        // `positionLocked` is absent in older blobs; it inherits `clickThrough`, which
        // locked the card the same way.
        let legacyClickThrough = try container.decode(Bool.self, forKey: .clickThrough)
        clickThrough = legacyClickThrough
        positionLocked = try container.decodeIfPresent(Bool.self, forKey: .positionLocked) ?? legacyClickThrough

        if let minutes = try container.decodeIfPresent(Int.self, forKey: .refreshMinutes) {
            refreshMinutes = minutes
        } else if let legacy = try container.decodeIfPresent(
            UpdateFrequency.self, forKey: .frequency
        ) {
            refreshMinutes = Int(legacy.interval / 60)
        } else {
            refreshMinutes = AppSettings.default.refreshMinutes
        }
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

    private enum CodingKeys: String, CodingKey {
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

    /// Decodes stored JSON, or `nil` if it is unreadable.
    static func decode(_ data: Data) -> AppSettings? {
        try? JSONDecoder().decode(StoredSettings.self, from: data).settings
    }

    /// Decodes stored JSON and whether a field fell back, or `nil` if it is unreadable.
    static func decodeReportingFallbacks(_ data: Data) -> (settings: AppSettings, fellBack: Bool)? {
        decode(data).map { ($0, false) }
    }
}
