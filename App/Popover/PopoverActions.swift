import Foundation

/// What the menu-bar popover offers and what each of its controls does, apart from how they are
/// drawn, so `MenuBarContentView` only lays them out.
///
/// It shows the verse `currentVerse` gives at the moment it is read. "New verse now", Settings and
/// Quit hand straight to `refreshNow`, `openSettings` and `quit` and change nothing themselves. The
/// overlay and lock switches read and write the live `settingsStore`, so they always show the
/// stored value and a change is saved at once; the lock is offered only while the overlay is on.
///
/// "Add current verse to" lists the person's own pools in stored order, never the curated one,
/// and appends an include rule for the shown verse to the pool picked. "Exclude this verse" is
/// offered only while the active pool, as `VersePoolStore.activePool(settings:)` names it, is the
/// person's own, and appends an exclude rule for the shown verse to that pool. Both read the
/// shown verse back from its display reference, and both are offered only when that reference
/// names exactly one verse: a reference that does not parse, or that names a span, a chapter or a
/// whole book, as a corrupt or foreign cached verse can, disables them and they change no pool.
/// Main actor only; it holds no state of its own.
@MainActor
struct PopoverActions {
    /// The verse on screen now; read each time it is needed, never kept.
    let currentVerse: () -> Verse
    /// Live settings the switches read and write.
    let settingsStore: SettingsStore
    /// Pools the add and exclude items read and append to.
    let poolStore: VersePoolStore
    /// Draws a new verse; run by "New verse now".
    let refreshNow: () -> Void
    /// Closes the popover and shows the Settings window.
    let openSettings: () -> Void
    /// Ends the app; run by Quit.
    let quit: () -> Void

    /// The verse to show.
    var verse: Verse { currentVerse() }

    /// Interface language from the current settings.
    var language: AppLanguage { settingsStore.settings.language }

    /// Whether the desktop card is switched on.
    var isOverlayEnabled: Bool {
        get { settingsStore.settings.overlayEnabled }
        nonmutating set {
            var updated = settingsStore.settings
            updated.overlayEnabled = newValue
            settingsStore.settings = updated
        }
    }

    /// Whether the desktop card's position is locked.
    var isPositionLocked: Bool {
        get { settingsStore.settings.positionLocked }
        nonmutating set {
            var updated = settingsStore.settings
            updated.positionLocked = newValue
            settingsStore.settings = updated
        }
    }

    /// Whether the lock switch can be used; only while the card is on.
    var canLockPosition: Bool { settingsStore.settings.overlayEnabled }

    /// The person's own pools in stored order, offered by "Add current verse to"; empty when there are none.
    var poolsToAddTo: [VersePool] { poolStore.pools }

    /// The active pool when it is the person's own, else nil and "Exclude this verse" is not offered.
    var excludeTarget: VersePool? {
        let pool = poolStore.activePool(settings: settingsStore.settings)
        return pool.isBuiltIn ? nil : pool
    }

    /// Whether "Add current verse to" can be used.
    var canAddCurrentVerse: Bool { currentRange != nil }

    /// Whether "Exclude this verse" can be used.
    var canExcludeCurrentVerse: Bool { excludeTarget != nil && currentRange != nil }

    /// The one verse the shown verse's display reference names, as a range, or nil when it names none or more than one.
    private var currentRange: VerseRange? {
        guard let range = ReferenceParser.parseOne(verse.reference),
              let verses = range.verses, verses.count == 1 else { return nil }
        return range
    }

    /// Appends an include rule for the shown verse to the user pool with `id`.
    func addCurrentVerse(toPoolWithID id: UUID) {
        guard let range = currentRange else { return }
        poolStore.append(rule: PoolRule(range: range), toPoolWithID: id)
    }

    /// Appends an exclude rule for the shown verse to the active user pool.
    func excludeCurrentVerse() {
        guard let pool = excludeTarget, let range = currentRange else { return }
        poolStore.append(rule: PoolRule(range: range, isExclusion: true), toPoolWithID: pool.id)
    }
}
