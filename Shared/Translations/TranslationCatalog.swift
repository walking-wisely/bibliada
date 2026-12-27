import Foundation

/// Loads the bundled translation corpora and the curated reference list, each decoded and
/// indexed once on first use and cached behind a lock. A translation's reference keys are exactly
/// the keys of the references `verse(reference:translationID:)` finds in it, and empty for a
/// translation that is not bundled.
///
/// A verse it returns carries the translation's id, its text as stored, and a reference made of the
/// translation's own book name, chapter and verse ("Псалми 23:1"). Every lookup in a translation
/// that is not bundled finds nothing. The bundled curated list holds each key once, in the stored
/// `VerseReference` form, every one in the canon and in every bundled translation, so each
/// translation's curated verses are the whole list. `randomVerse` always returns a verse: a curated
/// one in one of the enabled translations, or in WEB when none is enabled, other than `avoiding`
/// unless ten more picks all land on it; a fixed WEB verse when the curated list is missing or the
/// pick lands on a translation that is not bundled.
enum TranslationCatalog {
    /// The decoded translation, or `nil` if its file is missing or unreadable.
    static func document(id: String) -> TranslationDocument? {
        storage.document(id: id)
    }

    /// The curated references, present in every bundled translation; empty if the file is missing.
    static var curatedReferences: [VerseReference] {
        storage.curatedReferences
    }

    /// A random curated verse with the system generator; see `randomVerse(enabledTranslations:avoiding:using:)`.
    static func randomVerse(enabledTranslations: [String], avoiding: VerseReference?) -> Verse {
        var generator = SystemRandomNumberGenerator()
        return randomVerse(enabledTranslations: enabledTranslations, avoiding: avoiding, using: &generator)
    }

    /// A random curated verse, trying not to give `avoiding` in any translation; never fails.
    static func randomVerse(
        enabledTranslations: [String],
        avoiding: VerseReference?,
        using generator: inout some RandomNumberGenerator
    ) -> Verse {
        let translations = enabledTranslations.isEmpty ? ["WEB"] : enabledTranslations
        let references = curatedReferences
        guard !references.isEmpty else { return Self.hardcodedFallback }

        var attempts = 0
        var candidate = Self.pick(translations: translations, references: references, using: &generator)
        while let reference = candidate?.reference, reference == avoiding, attempts < 10 {
            candidate = Self.pick(translations: translations, references: references, using: &generator)
            attempts += 1
        }
        return candidate?.verse ?? Self.hardcodedFallback
    }

    /// The curated reference whose text in `verse.translation` is `verse`, or `nil` if none is.
    static func curatedReference(of verse: Verse) -> VerseReference? {
        curatedReferences.first { storage.verse(reference: $0, translationID: verse.translation) == verse }
    }

    /// The verse in `translationID`, or `nil` if that translation lacks it.
    static func verse(reference: VerseReference, translationID: String) -> Verse? {
        storage.verse(reference: reference, translationID: translationID)
    }

    /// The `VerseReference.key` of every verse `translationID` has; empty if it is not bundled.
    static func referenceKeys(translationID: String) -> Set<String> {
        storage.referenceKeys(translationID: translationID)
    }

    /// Every curated verse in one translation.
    static func curatedVerses(translationID: String) -> [Verse] {
        curatedReferences.compactMap { storage.verse(reference: $0, translationID: translationID) }
    }

    /// The verse returned when the curated list is missing or no pick succeeds.
    private static let hardcodedFallback = Verse(
        reference: "John 3:16",
        text: "For God so loved the world, that he gave his one and only Son, that whoever believes in him should not perish, but have eternal life.",
        translation: "WEB"
    )

    /// A random curated verse with its reference in a random translation, retrying a few references on gaps.
    private static func pick(
        translations: [String],
        references: [VerseReference],
        using generator: inout some RandomNumberGenerator
    ) -> (reference: VerseReference, verse: Verse)? {
        guard let translationID = translations.randomElement(using: &generator),
              var reference = references.randomElement(using: &generator) else {
            return nil
        }
        var attempts = 0
        var result = storage.verse(reference: reference, translationID: translationID)
        while result == nil, attempts < 5, let nextReference = references.randomElement(using: &generator) {
            reference = nextReference
            result = storage.verse(reference: nextReference, translationID: translationID)
            attempts += 1
        }
        return result.map { (reference, $0) }
    }

    /// The process-wide cache behind every lookup.
    private static let storage = CatalogStorage()

    /// Caches decoded translations, their verse and book-name indexes, and the curated list; a
    /// lock guards it, hence `@unchecked Sendable`.
    private final class CatalogStorage: @unchecked Sendable {
        /// Guards every field below.
        private let lock = NSLock()
        /// Decoded translations by id, filled on first use; guarded by `lock`.
        private var documents: [String: TranslationDocument] = [:]
        /// Per-translation verse index, built with `documents`; guarded by `lock`.
        private var verseIndexes: [String: [String: Int]] = [:] // translationID -> (VerseReference.key -> index into document.verses)
        /// Per-translation set of the keys in `verseIndexes`, built on first request; guarded by `lock`.
        private var referenceKeySets: [String: Set<String>] = [:]
        /// Per-translation book names, built with `documents`; guarded by `lock`.
        private var bookNames: [String: [String: String]] = [:] // translationID -> (book id -> display name)
        /// The curated list once loaded: `nil` until the first load, `.some(nil)` if it failed. Guarded by `lock`.
        private var loadedCuratedReferences: [VerseReference]??

        /// The cached or freshly loaded translation.
        func document(id: String) -> TranslationDocument? {
            lock.lock()
            defer { lock.unlock() }
            return documentLocked(id: id)
        }

        /// Looks up a verse and formats its reference with the translation's book name.
        func verse(reference: VerseReference, translationID: String) -> Verse? {
            lock.lock()
            defer { lock.unlock() }
            guard let doc = documentLocked(id: translationID) else { return nil }
            guard let index = verseIndexes[translationID]?[reference.key] else { return nil }
            let entry = doc.verses[index]
            let bookName = bookNames[translationID]?[entry.book] ?? entry.book
            return Verse(reference: "\(bookName) \(entry.chapter):\(entry.verse)", text: entry.text, translation: doc.id)
        }

        /// The keys of the translation's verse index, cached; empty if it does not load.
        func referenceKeys(translationID: String) -> Set<String> {
            lock.lock()
            defer { lock.unlock() }
            if let cached = referenceKeySets[translationID] { return cached }
            guard documentLocked(id: translationID) != nil, let index = verseIndexes[translationID] else { return [] }
            let keys = Set(index.keys)
            referenceKeySets[translationID] = keys
            return keys
        }

        /// The curated list, loaded once; a failed load is cached too.
        var curatedReferences: [VerseReference] {
            lock.lock()
            defer { lock.unlock() }
            if let cached = loadedCuratedReferences { return cached ?? [] }
            let loaded = Self.loadCuratedReferences()
            loadedCuratedReferences = loaded
            return loaded ?? []
        }

        /// Loads and indexes a translation on first use; the caller must hold `lock`.
        private func documentLocked(id: String) -> TranslationDocument? {
            if let cached = documents[id] { return cached }
            guard let doc = Self.load(id: id) else { return nil }
            documents[id] = doc
            var index: [String: Int] = [:]
            index.reserveCapacity(doc.verses.count)
            for (i, entry) in doc.verses.enumerated() {
                index[VerseReference(book: entry.book, chapter: entry.chapter, verse: entry.verse).key] = i
            }
            verseIndexes[id] = index
            var names: [String: String] = [:]
            for book in doc.books { names[book.id] = book.name }
            bookNames[id] = names
            return doc
        }

        /// Decodes `<id>.json` from the bundle root.
        private static func load(id: String) -> TranslationDocument? {
            JSONIngest.bundledResource(
                .translation, named: id.lowercased(), in: Bundle(for: BundleToken.self), as: TranslationDocument.self
            )
        }

        /// Decodes `curated-references.json`, skipping malformed keys.
        private static func loadCuratedReferences() -> [VerseReference]? {
            JSONIngest.bundledResource(
                .curatedReferences, named: "curated-references", in: Bundle(for: BundleToken.self), as: [String].self
            )?.compactMap(VerseReference.init(key:))
        }
    }

    /// Anchor class used to locate the bundle that holds the translation JSON.
    private final class BundleToken {}
}
