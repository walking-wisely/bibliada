import Foundation
import CoreGraphics

/// Codable mirror of `CGRect` (four `Double`s), since `CGRect` itself doesn't
/// round-trip cleanly through `Codable` across platforms.
struct CodableRect: Codable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    init(_ rect: CGRect) {
        x = Double(rect.origin.x)
        y = Double(rect.origin.y)
        width = Double(rect.size.width)
        height = Double(rect.size.height)
    }

    var rect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

/// A `Codable` wrapper mirroring `AppSettings`, but encoding `overlayFrame` as
/// four plain `Double`s instead of relying on `CGRect`'s own `Codable` conformance.
struct StoredSettings: Codable {
    var theme: GradientTheme
    var refreshMinutes: Int
    var font: FontChoice
    var overlayEnabled: Bool
    var overlayFrame: CodableRect
    var fontScale: Double
    var showReference: Bool
    var translationID: String
    var language: AppLanguage
    var activePoolID: UUID?
    var cornerRadius: Double
    var opacity: Double
    var positionLocked: Bool
    var clickThrough: Bool

    /// Accepts blobs written before `refreshMinutes` replaced the fixed
    /// `frequency` enum, so upgrading doesn't silently reset the user's
    /// settings to defaults.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        theme = try container.decode(GradientTheme.self, forKey: .theme)
        // Added after the first release: absent in older blobs.
        font = try container.decodeIfPresent(FontChoice.self, forKey: .font) ?? .default
        overlayEnabled = try container.decode(Bool.self, forKey: .overlayEnabled)
        overlayFrame = try container.decode(CodableRect.self, forKey: .overlayFrame)
        fontScale = try container.decode(Double.self, forKey: .fontScale)
        showReference = try container.decode(Bool.self, forKey: .showReference)
        // Translation selection used to be a `Set<String>` of enabled
        // translations (verse selection drew randomly from whichever were
        // ticked). That's gone — a single translation now — so an older blob
        // migrates to its first previously-enabled id, keeping the pick
        // stable rather than reshuffling to the bundled default.
        if let single = try container.decodeIfPresent(String.self, forKey: .translationID) {
            translationID = single
        } else if let legacySet = try container.decodeIfPresent(Set<String>.self, forKey: .enabledTranslationIDs), let first = legacySet.sorted().first {
            translationID = first
        } else {
            translationID = BundledTranslations.defaultID
        }
        // Added when the language switch shipped: absent in older blobs.
        language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .systemDefault
        // Added when verse pools shipped: absent in older blobs, and nil means
        // the built-in curated pool, which is what those users were already on.
        activePoolID = try container.decodeIfPresent(UUID.self, forKey: .activePoolID)
        cornerRadius = try container.decode(Double.self, forKey: .cornerRadius)
        opacity = try container.decode(Double.self, forKey: .opacity)
        // Added after `clickThrough` was retired, so it's absent in older blobs.
        // Anyone who had click-through switched on had already chosen this
        // behaviour, so their setting carries over rather than resetting.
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

    /// Written explicitly because `CodingKeys` carries a legacy `frequency` case
    /// with no backing property, which blocks the synthesized encoder.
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

    private enum CodingKeys: String, CodingKey {
        case theme, refreshMinutes, font, overlayEnabled, overlayFrame
        case fontScale, showReference, translationID, language, activePoolID, cornerRadius, opacity, positionLocked, clickThrough
        /// Legacy keys, decoded but never written.
        case frequency, enabledTranslationIDs
    }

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

    static func encode(_ settings: AppSettings) -> Data? {
        try? JSONEncoder().encode(StoredSettings(settings))
    }

    static func decode(_ data: Data) -> AppSettings? {
        try? JSONDecoder().decode(StoredSettings.self, from: data).settings
    }
}
