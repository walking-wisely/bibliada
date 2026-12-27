import Foundation
import Testing

/// Every `JSONIngest` use, and how the conformance suite drives the code behind it. Each list is
/// built from the wrapper's own `allCases`, and each switch is exhaustive, so a new use does not
/// compile until it has an entry here.
enum JSONIngestConformance {
    /// The released samples under `Tests/Samples/<folder>` with `fileExtension`, by name.
    static func samples(_ folder: String, _ fileExtension: String = "json") -> [(name: String, bytes: Data)] {
        let directory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Samples").appendingPathComponent(folder)
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == fileExtension }.sorted { $0.path < $1.path }.compactMap { url in
            (try? Data(contentsOf: url)).map { (url.deletingPathExtension().lastPathComponent, $0) }
        }
    }
}

/// A stored use: derived state or what the person made or set.
enum StoreUse: Hashable, Sendable, CustomTestStringConvertible {
    case derived(JSONIngest.DerivedState)
    case person(JSONIngest.PersonAuthored)

    /// Every stored use the wrapper declares.
    static var all: [StoreUse] {
        JSONIngest.DerivedState.allCases.map(StoreUse.derived) + JSONIngest.PersonAuthored.allCases.map(StoreUse.person)
    }

    /// The store behind the use.
    @MainActor var subject: StoreSubject {
        switch self {
        case .derived(.verseCache): .verseCache
        case .derived(.shuffleBag): .shuffleBag
        case .derived(.shuffleBagRound): .shuffleBagRound
        case .person(.settings): .settings
        case .person(.versePools): .versePools
        }
    }

    /// The folder its released samples sit in under `Tests/Samples`.
    var samplesFolder: String {
        switch self {
        case .derived(.verseCache): "VerseCache"
        case .derived(.shuffleBag): "ShuffleBag"
        case .derived(.shuffleBagRound): "ShuffleBagRound"
        case .person(.settings): "Settings"
        case .person(.versePools): "Pools"
        }
    }

    /// The use as shown in test output.
    var testDescription: String {
        switch self {
        case .derived(let use): "\(use)"
        case .person(let use): "\(use)"
        }
    }
}

/// One stored use with one malformed input.
struct StoreCase: Sendable, CustomTestStringConvertible {
    /// The use under test.
    let use: StoreUse
    /// The value seeded under the store's key.
    let input: MalformedInput
    /// The unchanged sample the input was built from.
    let sample: Data

    /// Every stored use with every input built from each of its samples, plus each sample stored as a string.
    static let all: [StoreCase] = StoreUse.all.flatMap { use in
        JSONIngestConformance.samples(use.samplesFolder).flatMap { sample in
            let notData = MalformedInput(sample: sample.name, fault: .notData, value: .string(String(decoding: sample.bytes, as: UTF8.self)))
            return (MalformedJSON.inputs(sample: sample.name, bytes: sample.bytes) + [notData])
                .map { StoreCase(use: use, input: $0, sample: sample.bytes) }
        }
    }

    /// Only the cases of derived state.
    static var derived: [StoreCase] { all.filter { if case .derived = $0.use { true } else { false } } }

    /// Only the cases of what the person made or set.
    static var person: [StoreCase] { all.filter { if case .person = $0.use { true } else { false } } }

    /// Use, sample and fault, as shown in test output.
    var testDescription: String { "\(use.testDescription) \(input.testDescription)" }
}

/// How the suite drives one store over a defaults suite. Every closure builds a fresh store.
@MainActor
struct StoreSubject {
    /// Defaults key the store reads and writes; released versions read it.
    let key: String
    /// Top-level keys the store reads but no longer writes; a rewrite dropping them loses nothing.
    let migratedKeys: Set<String>
    /// For a top-level key, the other top-level keys whose loaded value comes from it.
    let feeds: [String: Set<String>]
    /// Reads the store every way it reads, and returns what loaded as JSON, `nil` when nothing did.
    let load: @MainActor (UserDefaults) async -> JSONValue?
    /// Whether the store reports that it keeps a copy of stored data.
    let keepsCopy: @MainActor (UserDefaults) async -> Bool
    /// Writes back what the store loaded, unchanged where it can.
    let rewrite: @MainActor (UserDefaults) async -> Void
    /// The copy the store keeps, as it hands it over.
    let keptCopy: @MainActor (UserDefaults) async -> KeptCopy?
    /// Discards the copy the store keeps.
    let discard: @MainActor (UserDefaults) async -> Void

    /// `VerseCache`.
    static let verseCache = StoreSubject(
        key: VerseCacheTests.key,
        migratedKeys: [],
        feeds: [:],
        load: { defaults in
            let cache = VerseCache(defaults: defaults)
            _ = await cache.keepsUnreadableVerse
            return await cache.load().flatMap { JSONValue(encoding: $0) }
        },
        keepsCopy: { await VerseCache(defaults: $0).keepsUnreadableVerse },
        rewrite: { defaults in
            let cached = await VerseCache(defaults: defaults).load()
                ?? CachedVerse(verse: VerseCacheTests.verse(), fetchedAt: Date(timeIntervalSinceReferenceDate: 0))
            await VerseCache(defaults: defaults, now: { cached.fetchedAt }).save(cached.verse)
        },
        keptCopy: { await VerseCache(defaults: $0).keptUnreadableVerse },
        discard: { await VerseCache(defaults: $0).discardUnreadableVerse() }
    )

    /// `ShuffleBagStore` over the bag released versions store, which it reads and never writes.
    static let shuffleBag = StoreSubject(
        key: ShuffleBagFixtures.key,
        migratedKeys: [],
        feeds: [:],
        load: { defaults in
            let store = await ShuffleBagStore.loaded(defaults: defaults)
            _ = store.keepsUnreadableBag
            return await store.loadReleased().flatMap { JSONValue(encoding: $0) }
        },
        keepsCopy: { await ShuffleBagStore.loaded(defaults: $0).keepsUnreadableBag },
        rewrite: { defaults in
            let store = await ShuffleBagStore.loaded(defaults: defaults)
            var generator = SeededGenerator(seed: 1)
            _ = await store.draw(pool: ShuffleBagFixtures.pool(id: ShuffleBagFixtures.samplePoolID), resolved: ShuffleBagFixtures.sampleResolved, using: &generator)
        },
        keptCopy: { await ShuffleBagStore.loaded(defaults: $0).keptUnreadableBag },
        discard: {
            let store = await ShuffleBagStore.loaded(defaults: $0)
            store.discardUnreadableBag()
            await store.flush()
        }
    )

    /// `ShuffleBagStore` over the round it stores.
    static let shuffleBagRound = StoreSubject(
        key: ShuffleBagFixtures.roundKey,
        migratedKeys: [],
        feeds: [:],
        load: { defaults in
            let store = await ShuffleBagStore.loaded(defaults: defaults)
            _ = store.keepsUnreadableBag
            return await store.load().flatMap { JSONValue(encoding: $0) }
        },
        keepsCopy: { await ShuffleBagStore.loaded(defaults: $0).keepsUnreadableBag },
        rewrite: { defaults in
            let store = await ShuffleBagStore.loaded(defaults: defaults)
            await store.save(await store.load() ?? ShuffleBagRound(fingerprint: "0", order: []))
        },
        keptCopy: { await ShuffleBagStore.loaded(defaults: $0).keptUnreadableBag },
        discard: {
            let store = await ShuffleBagStore.loaded(defaults: $0)
            store.discardUnreadableBag()
            await store.flush()
        }
    )

    /// `SettingsStore`.
    static let settings = StoreSubject(
        key: "appSettings",
        migratedKeys: StoredSettings.migratedKeys,
        feeds: [
            "clickThrough": ["positionLocked"],
            "frequency": ["refreshMinutes"],
            "enabledTranslationIDs": ["translationID"],
        ],
        load: { defaults in
            let store = SettingsStore(defaults: defaults, isShared: true)
            await store.reload()
            _ = store.keepsUnreadableSettings
            return StoredSettings.encode(store.settings).flatMap { JSONValue($0) }
        },
        keepsCopy: { SettingsStore(defaults: $0, isShared: true).keepsUnreadableSettings },
        rewrite: { defaults in
            let store = SettingsStore(defaults: defaults, isShared: true)
            store.settings = store.settings
            await store.flush()
        },
        keptCopy: { SettingsStore(defaults: $0, isShared: true).keptUnreadableSettings },
        discard: { defaults in
            let store = SettingsStore(defaults: defaults, isShared: true)
            store.discardUnreadableSettings()
            await store.flush()
        }
    )

    /// `VersePoolStore`.
    static let versePools = StoreSubject(
        key: "versePools.v1",
        migratedKeys: [],
        feeds: [:],
        load: { defaults in
            let store = VersePoolStore(defaults: defaults)
            await store.reload()
            _ = store.keepsUnreadablePools
            return JSONValue(encoding: store.pools)
        },
        keepsCopy: { VersePoolStore(defaults: $0).keepsUnreadablePools },
        rewrite: { defaults in
            await VersePoolStore.flushAll()
            let store = VersePoolStore(defaults: defaults)
            store.pools = store.pools
            await store.flush()
        },
        keptCopy: { VersePoolStore(defaults: $0).keptUnreadablePools },
        discard: { defaults in
            await VersePoolStore.flushAll()
            let store = VersePoolStore(defaults: defaults)
            store.discardUnreadablePools()
            await store.flush()
        }
    )
}

/// An imported-file use with one malformed input.
struct ImportCase: Sendable, CustomTestStringConvertible {
    /// The use under test.
    let use: JSONIngest.ImportedFile
    /// The file's bytes.
    let input: MalformedInput
    /// The unchanged sample the input was built from.
    let sample: Data

    /// Every imported-file use with every input built from each of its samples, and each sample made oversized.
    static let all: [ImportCase] = JSONIngest.ImportedFile.allCases.flatMap { use in
        let subject = ImportSubject(use)
        return JSONIngestConformance.samples("PoolFiles", subject.fileExtension).flatMap { sample in
            var inputs = MalformedJSON.inputs(sample: sample.name, bytes: sample.bytes)
            if subject.byteLimit != nil {
                inputs.append(MalformedInput(sample: sample.name, fault: .oversized, value: .data(sample.bytes)))
            }
            return inputs.map { ImportCase(use: use, input: $0, sample: sample.bytes) }
        }
    }

    /// The file's bytes; an oversized one is its sample padded with spaces to one byte past the limit.
    var bytes: Data {
        let data = input.value.data ?? Data()
        guard input.fault == .oversized, let limit = ImportSubject(use).byteLimit else { return data }
        return data + Data(repeating: 0x20, count: limit + 1 - data.count)
    }

    /// Use, sample and fault, as shown in test output.
    var testDescription: String { "\(use) \(input.testDescription)" }
}

/// How the suite drives one imported-file use.
struct ImportSubject {
    /// Extension of its sample files under `Tests/Samples/PoolFiles`.
    let fileExtension: String
    /// The largest file accepted, in bytes, or `nil` when there is no limit.
    let byteLimit: Int?
    /// Values the encoding leaves out by key, because decoding gives them when the key is absent.
    let omitted: [String: JSONValue]
    /// Decodes a file and encodes the result back to JSON, or throws what the use throws.
    let decode: (Data) throws -> Data
    /// Whether `error` is the use's typed failure.
    let isTypedFailure: (any Error) -> Bool
    /// Whether `error` is the use's refusal of a file over the limit.
    let isTooLarge: (any Error) -> Bool

    /// The subject for `use`.
    init(_ use: JSONIngest.ImportedFile) {
        switch use {
        case .poolDocument:
            fileExtension = "bibliadapool"
            byteLimit = PoolFileBytes.maxByteCount
            omitted = ["exclude": .bool(false)]
            decode = { try PoolDocument.decode(from: $0).encoded() }
            isTypedFailure = { $0 is PoolDocumentError }
            isTooLarge = { ($0 as? PoolDocumentError) == .tooLarge }
        }
    }
}

/// How the suite reads one bundled-resource use.
struct BundledSubject {
    /// The resource names the use reads, without extension.
    let names: [String]
    /// Reads `name` through the wrapper and says whether it decoded to something non-empty.
    let decodesNamed: (String) -> Bool
    /// Decodes bytes through the wrapper and says whether anything came back.
    let decodes: (Data) -> Bool

    /// The subject for `use`.
    init(_ use: JSONIngest.BundledResource) {
        let bundle = Bundle(for: BundledSubjectMarker.self)
        switch use {
        case .canon:
            names = ["canon"]
            decodesNamed = { JSONIngest.bundledResource(use, named: $0, in: bundle, as: CanonDocument.self)?.books.isEmpty == false }
            decodes = { JSONIngest.bundledResource(use, $0, as: CanonDocument.self) != nil }
        case .curatedReferences:
            names = ["curated-references"]
            decodesNamed = { JSONIngest.bundledResource(use, named: $0, in: bundle, as: [String].self)?.isEmpty == false }
            decodes = { JSONIngest.bundledResource(use, $0, as: [String].self) != nil }
        case .translation:
            names = BundledTranslations.all.map { $0.id.lowercased() }
            decodesNamed = { JSONIngest.bundledResource(use, named: $0, in: bundle, as: TranslationDocument.self)?.verses.isEmpty == false }
            decodes = { JSONIngest.bundledResource(use, $0, as: TranslationDocument.self) != nil }
        }
    }

    /// The bytes of `name` in the test bundle.
    static func bytes(_ use: JSONIngest.BundledResource, _ name: String) -> Data? {
        let bundle = Bundle(for: BundledSubjectMarker.self)
        return bundle.url(forResource: name, withExtension: "json").flatMap { try? Data(contentsOf: $0) }
    }
}

/// A bundled-resource use with one malformed input built from the real resource.
struct BundledCase: Sendable, CustomTestStringConvertible {
    /// The use under test.
    let use: JSONIngest.BundledResource
    /// The broken bytes.
    let input: MalformedInput

    /// Every bundled use with whole-value faults built from the first resource it reads.
    static let all: [BundledCase] = JSONIngest.BundledResource.allCases.flatMap { use in
        guard let name = BundledSubject(use).names.first, let bytes = BundledSubject.bytes(use, name) else { return [BundledCase]() }
        return MalformedJSON.inputs(sample: name, bytes: bytes, wholeOnly: true)
            .filter { $0.fault != .none }
            .map { BundledCase(use: use, input: $0) }
    }

    /// Use, resource and fault, as shown in test output.
    var testDescription: String { "\(use) \(input.testDescription)" }
}

/// Anchors `Bundle(for:)` to the test bundle, which holds the bundled resources.
private final class BundledSubjectMarker {}
