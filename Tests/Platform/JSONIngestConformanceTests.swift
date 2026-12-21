import Foundation
import Testing

/// Feeds every `JSONIngest` use inputs built mechanically from its released samples, each with one
/// thing wrong, and checks the rule of its kind as `JSONIngest` and `docs/compatibility.md` state it.
@MainActor
struct JSONIngestConformanceTests {
    /// Every value the suite holds, whatever its key.
    private static func storedValues(_ suite: DefaultsSuite) -> [Any] {
        Array((suite.defaults.persistentDomain(forName: suite.name) ?? [:]).values)
    }

    /// The suite's stored domain, comparable for equality.
    private static func domain(_ suite: DefaultsSuite) -> NSDictionary {
        (suite.defaults.persistentDomain(forName: suite.name) ?? [:]) as NSDictionary
    }

    /// Whether the suite holds `value` unchanged under some key.
    private static func suite(_ suite: DefaultsSuite, holds value: MalformedValue) -> Bool {
        storedValues(suite).contains { ($0 as AnyObject).isEqual(value.object) }
    }

    /// A suite holding `value` under `subject`'s key.
    private static func seeded(_ subject: StoreSubject, with value: Any?) -> DefaultsSuite {
        let suite = DefaultsSuite()
        if let value { suite.defaults.set(value, forKey: subject.key) }
        return suite
    }

    /// What `subject` loads from `value`, and whether it then reports a kept copy.
    private static func load(_ subject: StoreSubject, from value: Any?) -> (loaded: JSONValue?, keepsCopy: Bool) {
        let suite = seeded(subject, with: value)
        defer { suite.drop() }
        return (subject.load(suite.defaults), subject.keepsCopy(suite.defaults))
    }

    /// Whether `a` and `b` are the same list but for at most one item changed, added or removed.
    private static func differInAtMostOneItem(_ a: [JSONValue], _ b: [JSONValue]) -> Bool {
        if a.count == b.count { return zip(a, b).filter { $0 != $1 }.count <= 1 }
        let (long, short) = a.count > b.count ? (a, b) : (b, a)
        guard long.count == short.count + 1 else { return false }
        return long.indices.contains { index in
            var removed = long
            removed.remove(at: index)
            return removed == short
        }
    }

    @Test(arguments: StoreUse.all)
    func everyStoredUseHasReleasedSamplesToBuildFrom(use: StoreUse) {
        #expect(!JSONIngestConformance.samples(use.samplesFolder).isEmpty)
    }

    @Test(arguments: JSONIngest.ImportedFile.allCases)
    func everyImportedUseHasReleasedSamplesToBuildFrom(use: JSONIngest.ImportedFile) {
        #expect(!JSONIngestConformance.samples("PoolFiles", ImportSubject(use).fileExtension).isEmpty)
    }

    @Test(arguments: StoreCase.all)
    func readingAnyStoredValueWritesNothing(storeCase: StoreCase) {
        let subject = storeCase.use.subject
        let suite = Self.seeded(subject, with: storeCase.input.value.object)
        defer { suite.drop() }
        let before = Self.domain(suite)

        _ = subject.load(suite.defaults)
        _ = subject.keepsCopy(suite.defaults)

        #expect(Self.domain(suite) == before)
    }

    @Test(arguments: StoreCase.all)
    func whateverARewriteWouldLoseIsKeptByteForByteAndReported(storeCase: StoreCase) {
        let subject = storeCase.use.subject
        let original = storeCase.input.value
        let suite = Self.seeded(subject, with: original.object)
        defer { suite.drop() }

        subject.rewrite(suite.defaults)

        let written = (suite.defaults.object(forKey: subject.key) as? Data).flatMap { JSONValue($0) }
        let stored = original.data.flatMap { JSONValue($0) }
        let lost = stored.map { stored in written.map { !$0.holds(stored.removing(subject.migratedKeys)) } ?? true } ?? true
        if lost {
            #expect(Self.suite(suite, holds: original))
            #expect(subject.keepsCopy(suite.defaults))
        }
    }

    @Test(arguments: StoreCase.all)
    func aStoreReportsAKeptCopyOnlyWhenTheCopyIsThere(storeCase: StoreCase) {
        let subject = storeCase.use.subject
        let suite = Self.seeded(subject, with: storeCase.input.value.object)
        defer { suite.drop() }

        let keptAtRead = subject.keepsCopy(suite.defaults)
        subject.rewrite(suite.defaults)
        let keptAfterRewrite = subject.keepsCopy(suite.defaults)

        if keptAtRead || keptAfterRewrite {
            #expect(Self.suite(suite, holds: storeCase.input.value))
        }
    }

    @Test(arguments: StoreCase.all)
    func theKeptCopyIsThereExactlyWhenTheStoreSaysSoAndHoldsTheStoredValueUnchanged(storeCase: StoreCase) {
        let subject = storeCase.use.subject
        let original = storeCase.input.value
        let suite = Self.seeded(subject, with: original.object)
        defer { suite.drop() }

        for moment in ["read", "rewrite"] {
            if moment == "rewrite" { subject.rewrite(suite.defaults) }
            let kept = subject.keptCopy(suite.defaults)
            #expect((kept != nil) == subject.keepsCopy(suite.defaults), "after \(moment)")
            guard let kept else { continue }
            #expect((kept.stored as AnyObject).isEqual(original.object), "after \(moment)")
            switch original {
            case .data(let bytes):
                #expect(kept.bytes == bytes)
                #expect(kept.isStoredBytes)
            case .string(let text):
                let plist = try? PropertyListSerialization.propertyList(from: kept.bytes ?? Data(), format: nil)
                #expect(plist as? String == text)
                #expect(!kept.isStoredBytes)
            }
        }
    }

    @Test(arguments: StoreCase.all)
    func takingTheKeptCopyWritesNothing(storeCase: StoreCase) {
        let subject = storeCase.use.subject
        let suite = Self.seeded(subject, with: storeCase.input.value.object)
        defer { suite.drop() }
        subject.rewrite(suite.defaults)
        let before = Self.domain(suite)

        _ = subject.keptCopy(suite.defaults)

        #expect(Self.domain(suite) == before)
    }

    @Test(arguments: StoreCase.all)
    func aKeptCopyOfWhichNothingLoadsSaysSo(storeCase: StoreCase) {
        let subject = storeCase.use.subject
        let suite = Self.seeded(subject, with: storeCase.input.value.object)
        defer { suite.drop() }
        subject.rewrite(suite.defaults)
        let kept = subject.keptCopy(suite.defaults)

        switch storeCase.input.fault {
        case .empty, .null, .wrongTopLevel, .notData:
            #expect(kept?.extent == .nothing)
        case .none, .byteOrderMark:
            #expect(kept.map { $0.extent != .nothing } ?? true)
        default:
            break
        }
        if let kept, case .derived = storeCase.use {
            #expect(kept.extent != .part)
        }
    }

    @Test(arguments: StoreCase.all)
    func discardingRemovesTheKeptCopyAndLeavesWhatTheStoreReadInPlace(storeCase: StoreCase) {
        let subject = storeCase.use.subject
        for rewriteFirst in [false, true] {
            let suite = Self.seeded(subject, with: storeCase.input.value.object)
            defer { suite.drop() }
            if rewriteFirst { subject.rewrite(suite.defaults) }
            let loaded = subject.load(suite.defaults)

            subject.discard(suite.defaults)

            #expect(subject.keptCopy(suite.defaults) == nil, "rewrite first: \(rewriteFirst)")
            #expect(!subject.keepsCopy(suite.defaults), "rewrite first: \(rewriteFirst)")
            #expect(subject.load(suite.defaults) == loaded, "rewrite first: \(rewriteFirst)")
        }
    }

    @Test(arguments: StoreCase.all)
    func discardingWhenNoCopyIsKeptWritesNothing(storeCase: StoreCase) {
        let subject = storeCase.use.subject
        let suite = Self.seeded(subject, with: storeCase.input.value.object)
        defer { suite.drop() }
        guard subject.keptCopy(suite.defaults) == nil else { return }
        let before = Self.domain(suite)

        subject.discard(suite.defaults)

        #expect(Self.domain(suite) == before)
    }

    @Test(arguments: StoreCase.derived)
    func derivedStateLoadsWholeOrNotAtAllUnknownKeysAside(storeCase: StoreCase) throws {
        let subject = storeCase.use.subject
        let base = try #require(Self.load(subject, from: storeCase.sample).loaded)
        let (loaded, keepsCopy) = Self.load(subject, from: storeCase.input.value.object)

        switch storeCase.input.fault {
        case .none, .unknownKeyAdded: #expect(loaded != nil)
        case .byteOrderMark: #expect(loaded == base)
        default: break
        }
        if let loaded {
            let stored = storeCase.input.value.data.flatMap { JSONValue($0) }
            #expect(stored.map { loaded.keeps($0, knownBy: base) } == true)
        } else {
            #expect(keepsCopy)
        }
    }

    @Test(arguments: StoreCase.person)
    func whatThePersonMadeIsSalvagedByFieldOrItemAndWhatFallsBackIsReported(storeCase: StoreCase) throws {
        let subject = storeCase.use.subject
        let base = try #require(Self.load(subject, from: storeCase.sample).loaded)
        let nothing = Self.load(subject, from: nil).loaded
        let (got, keepsCopy) = Self.load(subject, from: storeCase.input.value.object)
        let fault = storeCase.input.fault

        if case .unknownKeyAdded = fault {
            #expect(got == base)
        }
        if fault == .byteOrderMark {
            #expect(got == base)
            #expect(keepsCopy == Self.load(subject, from: storeCase.sample).keepsCopy)
        }
        switch (fault.unit, base, got) {
        case (.key(let key)?, .object, .object?):
            let mayChange = (subject.feeds[key] ?? []).union([key])
            #expect(got?.removing(mayChange) == base.removing(mayChange))
            if case .retyped = fault, got != base { #expect(keepsCopy) }
        case (.index?, .array(let baseItems), .array(let gotItems)?):
            #expect(Self.differInAtMostOneItem(gotItems, baseItems))
            if gotItems.count < baseItems.count { #expect(keepsCopy) }
            if case .retyped = fault, got != base { #expect(keepsCopy) }
        case (nil, .array(let baseItems), .array(let gotItems)?) where fault == .invalidUTF8:
            #expect(gotItems.count == baseItems.count - 1)
            #expect(Self.differInAtMostOneItem(gotItems, baseItems))
            #expect(keepsCopy)
        case (nil, _, _):
            #expect(got == base || got == nothing)
            if got != base { #expect(keepsCopy) }
        default:
            Issue.record("loaded \(String(describing: got)) is not the shape of \(base)")
        }
    }

    @Test(arguments: ImportCase.all)
    func anImportedFileDecodesWholeUnknownKeysAsideOrIsRefusedWithItsTypedFailure(importCase: ImportCase) throws {
        let subject = ImportSubject(importCase.use)
        let base = try #require(JSONValue(subject.decode(importCase.sample)))
        let bytes = importCase.bytes
        do {
            let decoded = try #require(JSONValue(subject.decode(bytes)))

            #expect(importCase.input.fault != .oversized)
            let stored = try #require(JSONValue(bytes))
            #expect(decoded.keeps(stored, knownBy: base, omitted: subject.omitted))
        } catch {
            switch importCase.input.fault {
            case .none, .unknownKeyAdded, .byteOrderMark: Issue.record("refused: \(error)")
            default: break
            }
            #expect(subject.isTypedFailure(error))
            if importCase.input.fault == .oversized { #expect(subject.isTooLarge(error)) }
        }
    }

    @Test(arguments: JSONIngest.BundledResource.allCases)
    func everyBundledResourceDecodes(use: JSONIngest.BundledResource) {
        let subject = BundledSubject(use)

        #expect(!subject.names.isEmpty)
        for name in subject.names {
            #expect(subject.decodesNamed(name), "\(name)")
        }
    }

    @Test(arguments: BundledCase.all)
    func aBundledResourceThatIsBrokenReadsAsNothing(bundledCase: BundledCase) throws {
        #expect(!BundledSubject(bundledCase.use).decodes(try #require(bundledCase.input.value.data)))
    }
}
