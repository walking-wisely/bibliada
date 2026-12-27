import Foundation
import Testing

/// A store's kept copy held in memory, standing in at the `KeptCopySource` seam.
@MainActor
final class KeptValue {
    /// What the copy is of.
    let kind: KeptCopyKind
    /// The kept copy, `nil` when none is kept.
    var copy: KeptCopy?
    /// How many times the model asked to discard it.
    private(set) var discards = 0

    /// A kept copy of `stored` as stored bytes or another property-list value.
    init(_ kind: KeptCopyKind, stored: Any?, extent: KeptCopy.Extent = .nothing) {
        self.kind = kind
        copy = stored.map { KeptCopy(stored: $0, read: KeptValue.read(extent, of: $0)) }
    }

    /// The source over this value.
    var source: KeptCopySource {
        KeptCopySource(kind: kind, copy: { self.copy }, discard: { self.discards += 1; self.copy = nil })
    }

    /// A read of `stored` that gives `extent`.
    private static func read(_ extent: KeptCopy.Extent, of stored: Any) -> JSONIngest.Read<StoredSettings> {
        switch extent {
        case .nothing: StoredSettings.read(Data("[]".utf8))
        case .part: StoredSettings.read(Data(#"{"theme":1}"#.utf8))
        case .all: StoredSettings.read(StoredSettings.encode(.default)!)
        }
    }
}

/// Pins `KeptCopies`: which kept copies are told of, at launch and in Settings, in what words, and
/// that saving writes the kept bytes unchanged while only discarding removes a copy.
@MainActor
struct KeptCopiesTests {
    /// Everything one test needs: the model, its store of marks and a folder to save into.
    struct Harness {
        /// The model under test.
        let model: KeptCopies
        /// The app-private store holding the saved marks.
        let marks: InMemoryAppPrivateKeyValueStore
        /// Folder the save panel stand-in picks files in.
        let folder: URL
        /// File names the save panel stand-in was offered, in order.
        let offered: Offered
    }

    /// File names offered to the save panel stand-in.
    final class Offered {
        /// The names, in order.
        var names: [String] = []
    }

    /// A model over `values`, saving into a fresh folder unless `cancel` or `failing`.
    static func harness(
        _ values: [KeptValue], marks: InMemoryAppPrivateKeyValueStore = InMemoryAppPrivateKeyValueStore(), cancel: Bool = false, failing: Bool = false
    ) throws -> Harness {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("bibliada-kept-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let offered = Offered()
        let model = KeptCopies(
            sources: values.map(\.source),
            marks: KeptCopyMarks(store: marks),
            chooseDestination: { name in
                offered.names.append(name)
                return cancel ? nil : folder.appendingPathComponent(name)
            },
            write: { data, url in
                if failing { throw CocoaError(.fileWriteNoPermission) }
                try data.write(to: url)
            }
        )
        return Harness(model: model, marks: marks, folder: folder, offered: offered)
    }

    /// Bytes no store can read.
    static let corrupt = Data([0x7B, 0xFF, 0x00, 0x22, 0x0A])

    @Test func everyKindThatKeepsACopyIsToldOfInKindOrder() throws {
        let values = [
            KeptValue(.shuffleOrder, stored: Self.corrupt),
            KeptValue(.settings, stored: Self.corrupt),
            KeptValue(.pools, stored: nil),
            KeptValue(.verse, stored: Self.corrupt),
        ]
        let harness = try Self.harness(values)

        #expect(harness.model.notices.map(\.kind) == [.settings, .verse, .shuffleOrder])
        #expect(harness.model.notices(of: [.pools, .verse, .shuffleOrder]).map(\.kind) == [.verse, .shuffleOrder])
        #expect(harness.model.notices(of: [.settings]).map(\.kind) == [.settings])
    }

    @Test func theWordsNameWhatCouldNotBeReadAndWhatTheAppDid() {
        let expected: [(KeptCopyKind, KeptCopy.Extent, KeptCopyLoc, KeptCopyLoc)] = [
            (.settings, .nothing, .titleSettings, .settingsNotInExpectedForm),
            (.settings, .part, .titleSettings, .settingsReadInPart),
            (.settings, .all, .titleSettings, .settingsHoldUnknownData),
            (.pools, .nothing, .titlePools, .poolsNotInExpectedForm),
            (.pools, .part, .titlePools, .poolsReadInPart),
            (.pools, .all, .titlePools, .poolsHoldUnknownData),
            (.verse, .nothing, .titleVerse, .verseNotRead),
            (.verse, .all, .titleVerse, .verseHoldsUnknownData),
            (.shuffleOrder, .nothing, .titleShuffleOrder, .shuffleOrderNotRead),
            (.shuffleOrder, .all, .titleShuffleOrder, .shuffleOrderHoldsUnknownData),
        ]
        for (kind, extent, title, message) in expected {
            let notice = KeptCopyNotice(kind: kind, extent: extent)
            #expect(notice.titleKey == title, "\(kind) \(extent)")
            #expect(notice.messageKey == message, "\(kind) \(extent)")
        }
    }

    @Test(arguments: AppLanguage.allCases)
    func everyStringHasItsOwnWordsInEveryLanguage(language: AppLanguage) {
        let keys = KeptCopyLoc.table.keys
        #expect(Set(keys.map(\.rawValue)) == Set(Self.allKeys.map(\.rawValue)))
        for key in Self.allKeys {
            #expect(KeptCopyLoc.table[key]?[language]?.isEmpty == false, "\(key) in \(language)")
        }
        let words = Self.allKeys.map { language.t($0) }
        #expect(Set(words).count == words.count)
    }

    /// Every key, listed by hand so a key without a table entry is noticed.
    static let allKeys: [KeptCopyLoc] = [
        .titleSettings, .titlePools, .titleVerse, .titleShuffleOrder,
        .settingsNotInExpectedForm, .settingsReadInPart, .settingsHoldUnknownData,
        .poolsNotInExpectedForm, .poolsReadInPart, .poolsHoldUnknownData,
        .verseNotRead, .verseHoldsUnknownData, .shuffleOrderNotRead, .shuffleOrderHoldsUnknownData,
        .saveCopy, .discard, .later, .discardConfirmTitle, .discardConfirmMessage, .discardConfirmButton,
        .cancel, .saveFailedTitle, .ok,
        .fileNameSettings, .fileNamePools, .fileNameVerse, .fileNameShuffleOrder,
    ]

    @Test func launchAlertsAreForSettingsAndPoolsOnlyAndEachComesOnce() throws {
        let values = KeptCopyKind.allCases.map { KeptValue($0, stored: Self.corrupt) }
        let harness = try Self.harness(values)

        #expect(harness.model.takeLaunchAlerts().map(\.kind) == [.settings, .pools])
        #expect(harness.model.takeLaunchAlerts().isEmpty)
        harness.model.refresh()
        #expect(harness.model.takeLaunchAlerts().isEmpty)
        #expect(harness.model.notices.count == 4)
    }

    @Test func theNextLaunchAlertsAgainForACopyNeitherSavedNorDiscarded() throws {
        let marks = InMemoryAppPrivateKeyValueStore()
        let settings = KeptValue(.settings, stored: Self.corrupt)
        _ = try Self.harness([settings], marks: marks).model.takeLaunchAlerts()

        #expect(try Self.harness([settings], marks: marks).model.takeLaunchAlerts().map(\.kind) == [.settings])
    }

    @Test func savingWritesTheKeptBytesUnchangedAndLeavesTheCopyKept() throws {
        let marks = InMemoryAppPrivateKeyValueStore()
        let pools = KeptValue(.pools, stored: Self.corrupt)
        let harness = try Self.harness([pools], marks: marks)

        #expect(harness.model.save(.pools, language: .en) == .saved)

        let file = try #require(harness.offered.names.first)
        #expect(try Data(contentsOf: harness.folder.appendingPathComponent(file)) == Self.corrupt)
        #expect(file.hasSuffix(".json"))
        #expect((pools.copy?.stored as? Data) == Self.corrupt)
        #expect(pools.discards == 0)
    }

    @Test func aSavedCopyIsNotToldOfAgainThisLaunchOrTheNext() throws {
        let marks = InMemoryAppPrivateKeyValueStore()
        let settings = KeptValue(.settings, stored: Self.corrupt)
        let harness = try Self.harness([settings], marks: marks)

        _ = harness.model.save(.settings, language: .en)

        #expect(harness.model.notices.isEmpty)
        let next = try Self.harness([settings], marks: marks).model
        #expect(next.notices.isEmpty)
        #expect(next.takeLaunchAlerts().isEmpty)
    }

    @Test func aDifferentValueKeptAfterASaveIsToldOfAgain() throws {
        let marks = InMemoryAppPrivateKeyValueStore()
        let settings = KeptValue(.settings, stored: Self.corrupt)
        let harness = try Self.harness([settings], marks: marks)
        _ = harness.model.save(.settings, language: .en)

        settings.copy = KeptCopy(stored: Data("other".utf8), read: StoredSettings.read(Data("other".utf8)))
        harness.model.refresh()

        #expect(harness.model.notices.map(\.kind) == [.settings])
    }

    @Test func aCopyThatGoesAwayAndComesBackWithTheSameBytesIsToldOfAgain() throws {
        let marks = InMemoryAppPrivateKeyValueStore()
        let settings = KeptValue(.settings, stored: Self.corrupt)
        let harness = try Self.harness([settings], marks: marks)
        _ = harness.model.save(.settings, language: .en)

        let kept = settings.copy
        settings.copy = nil
        harness.model.refresh()
        settings.copy = kept
        harness.model.refresh()

        #expect(harness.model.notices.map(\.kind) == [.settings])
    }

    @Test func aCancelledSaveWritesNothingAndTheCopyIsStillToldOf() throws {
        let harness = try Self.harness([KeptValue(.settings, stored: Self.corrupt)], cancel: true)

        #expect(harness.model.save(.settings, language: .en) == .cancelled)

        #expect(try FileManager.default.contentsOfDirectory(atPath: harness.folder.path).isEmpty)
        #expect(harness.model.notices.map(\.kind) == [.settings])
    }

    @Test func aFailedSaveSaysWhyAndTheCopyIsStillToldOf() throws {
        let harness = try Self.harness([KeptValue(.settings, stored: Self.corrupt)], failing: true)

        guard case .failed(let reason) = harness.model.save(.settings, language: .en) else {
            Issue.record("the save did not fail")
            return
        }
        #expect(!reason.isEmpty)
        #expect(harness.model.notices.map(\.kind) == [.settings])
    }

    @Test func aValueThatIsNotBytesIsSavedAsItsPropertyList() throws {
        let harness = try Self.harness([KeptValue(.verse, stored: "text a newer version stored")])

        #expect(harness.model.save(.verse, language: .en) == .saved)

        let file = try #require(harness.offered.names.first)
        #expect(file.hasSuffix(".plist"))
        let data = try Data(contentsOf: harness.folder.appendingPathComponent(file))
        #expect(try PropertyListSerialization.propertyList(from: data, format: nil) as? String == "text a newer version stored")
    }

    @Test func discardingRemovesTheCopyThroughItsStoreAndItsNotice() throws {
        let verse = KeptValue(.verse, stored: Self.corrupt)
        let harness = try Self.harness([KeptValue(.settings, stored: Self.corrupt), verse])

        harness.model.discard(.verse)

        #expect(verse.discards == 1)
        #expect(harness.model.notices.map(\.kind) == [.settings])
    }

    @Test func marksThatCannotBeReadCountAsNoneAndAreNotWrittenOver() throws {
        let marks = InMemoryAppPrivateKeyValueStore([KeptCopyMarks.key: "a newer version's marks"])
        let harness = try Self.harness([KeptValue(.settings, stored: Self.corrupt)], marks: marks)

        #expect(harness.model.notices.map(\.kind) == [.settings])
        #expect(harness.model.save(.settings, language: .en) == .saved)
        #expect(marks.backing.peek(KeptCopyMarks.key) as? String == "a newer version's marks")
    }

    @Test func aMarkWrittenInTheStoredFormCountsAsSaved() throws {
        let marks = InMemoryAppPrivateKeyValueStore([KeptCopyMarks.key: ["settings": "1-af63dc4c8601ec8c"]])

        let harness = try Self.harness([KeptValue(.settings, stored: Data("a".utf8))], marks: marks)

        #expect(harness.model.notices.isEmpty)
    }

    @Test func aMarkUnderAKindThisVersionDoesNotKnowIsKept() throws {
        let marks = InMemoryAppPrivateKeyValueStore([KeptCopyMarks.key: ["laterKind": "3-abc"]])
        let harness = try Self.harness([KeptValue(.settings, stored: Self.corrupt)], marks: marks)

        _ = harness.model.save(.settings, language: .en)

        let stored = try #require(marks.backing.peek(KeptCopyMarks.key) as? [String: String])
        #expect(stored["laterKind"] == "3-abc")
        #expect(stored["settings"] != nil)
    }

    @Test func marksHoldingAValueThatIsNotAStringCountAsNoneAndAreNotWrittenOver() throws {
        let newer: [String: Any] = ["settings": ["length": 1, "hash": "af63dc4c8601ec8c"]]
        let marks = InMemoryAppPrivateKeyValueStore([KeptCopyMarks.key: newer])
        let harness = try Self.harness([KeptValue(.settings, stored: Data("a".utf8))], marks: marks)

        #expect(harness.model.notices.map(\.kind) == [.settings])
        #expect(harness.model.save(.settings, language: .en) == .saved)
        #expect((marks.backing.peek(KeptCopyMarks.key) as? NSDictionary) == (newer as NSDictionary))
    }

    @Test func inTheLaunchAlertACancelledSaveOrAnUnconfirmedDiscardBringsItBack() throws {
        let settings = KeptValue(.settings, stored: Self.corrupt)
        let cancelling = try Self.harness([settings], cancel: true)
        #expect(cancelling.model.respond(to: .saveCopy, for: .settings, language: .en) { true } == .showAgain)
        #expect(cancelling.model.respond(to: .discard, for: .settings, language: .en) { false } == .showAgain)
        #expect(settings.discards == 0)
        #expect(cancelling.model.respond(to: .later, for: .settings, language: .en) { true } == .done)
        #expect(cancelling.model.notices.map(\.kind) == [.settings])
    }

    @Test func inTheLaunchAlertAFailedSaveSaysWhyThenComesBack() throws {
        let harness = try Self.harness([KeptValue(.settings, stored: Self.corrupt)], failing: true)

        guard case .showFailureThenAgain(let reason) = harness.model.respond(to: .saveCopy, for: .settings, language: .en, confirmDiscard: { true }) else {
            Issue.record("a failed save did not come back with its reason")
            return
        }
        #expect(!reason.isEmpty)
    }

    @Test func inTheLaunchAlertASaveOrAConfirmedDiscardClosesIt() throws {
        let settings = KeptValue(.settings, stored: Self.corrupt)
        let pools = KeptValue(.pools, stored: Self.corrupt)
        let harness = try Self.harness([settings, pools])

        #expect(harness.model.respond(to: .saveCopy, for: .settings, language: .en) { false } == .done)
        #expect(harness.model.respond(to: .discard, for: .pools, language: .en) { true } == .done)
        #expect(pools.discards == 1)
        #expect(settings.discards == 0)
        #expect(harness.model.notices.isEmpty)
    }

    @Test func readingMarksWritesNothingAndTheKeyIsTheReleasedOne() throws {
        let marks = InMemoryAppPrivateKeyValueStore([KeptCopyMarks.key: ["settings": "1-af63dc4c8601ec8c"]])

        let harness = try Self.harness([KeptValue(.settings, stored: Data("a".utf8))], marks: marks)

        #expect(KeptCopyMarks.key == "keptCopiesSaved")
        #expect(harness.model.notices.isEmpty)
        #expect(marks.backing.calls == [.read(KeptCopyMarks.key), .read(KeptCopyMarks.key)])
    }

    @Test func aCopyThatIsNoLongerKeptHasItsMarkRemovedAndEmptyMarksRemoveTheKey() throws {
        let marks = InMemoryAppPrivateKeyValueStore([KeptCopyMarks.key: ["settings": "1-af63dc4c8601ec8c"]])

        _ = try Self.harness([KeptValue(.settings, stored: nil)], marks: marks)

        #expect(marks.backing.peek(KeptCopyMarks.key) == nil)
        #expect(marks.backing.calls == [.read(KeptCopyMarks.key), .read(KeptCopyMarks.key), .delete(KeptCopyMarks.key)])
    }
}
