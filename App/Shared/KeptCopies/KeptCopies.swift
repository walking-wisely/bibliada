import Foundation
import Observation

/// What a kept copy is of. The raw value names the kind in the saved marks, which later versions read.
enum KeptCopyKind: String, CaseIterable, Sendable {
    case settings, pools, verse, shuffleOrder

    /// Whether the app rebuilds it, so the person loses nothing they made and gets no alert at launch.
    var isDerived: Bool { self == .verse || self == .shuffleOrder }
}

/// How `KeptCopies` reaches one store's kept copy; built by the composition root over the real store.
struct KeptCopySource {
    /// What the store keeps.
    let kind: KeptCopyKind
    /// The copy the store keeps now, or `nil`; must not write.
    let copy: @MainActor () -> KeptCopy?
    /// Removes the store's kept copy.
    let discard: @MainActor () -> Void
}

/// One kept copy as the person is told of it: what could not be read and what the app did instead.
struct KeptCopyNotice: Hashable, Sendable {
    /// What the copy is of.
    let kind: KeptCopyKind
    /// How much of it this version reads.
    let extent: KeptCopy.Extent

    /// The heading, naming what could not be read.
    var titleKey: KeptCopyLoc {
        switch kind {
        case .settings: .titleSettings
        case .pools: .titlePools
        case .verse: .titleVerse
        case .shuffleOrder: .titleShuffleOrder
        }
    }

    /// The words saying what the app did; one line for derived state.
    var messageKey: KeptCopyLoc {
        switch (kind, extent) {
        case (.settings, .nothing): .settingsNotInExpectedForm
        case (.settings, .part): .settingsReadInPart
        case (.settings, .all): .settingsHoldUnknownData
        case (.pools, .nothing): .poolsNotInExpectedForm
        case (.pools, .part): .poolsReadInPart
        case (.pools, .all): .poolsHoldUnknownData
        case (.verse, .nothing), (.verse, .part): .verseNotRead
        case (.verse, .all): .verseHoldsUnknownData
        case (.shuffleOrder, .nothing), (.shuffleOrder, .part): .shuffleOrderNotRead
        case (.shuffleOrder, .all): .shuffleOrderHoldsUnknownData
        }
    }

    /// The heading in `language`.
    func title(_ language: AppLanguage) -> String { language.t(titleKey) }

    /// The words in `language`.
    func message(_ language: AppLanguage) -> String { language.t(messageKey) }
}

/// How a request to save a kept copy ended.
enum KeptCopySaveOutcome: Equatable, Sendable {
    /// The copy was written to the file the person picked.
    case saved
    /// The person closed the save panel; nothing was written.
    case cancelled
    /// Writing failed, with the system's reason.
    case failed(String)
    /// No copy is kept any more, or it cannot be written out.
    case nothingToSave
}

/// A button the person picks in the launch alert about a kept copy.
enum KeptCopyAlertChoice: Sendable {
    case saveCopy, discard, later
}

/// What the launch alert about a kept copy does after the person's choice.
enum KeptCopyAlertStep: Equatable, Sendable {
    /// Close it and go on to the next.
    case done
    /// Show the same alert again.
    case showAgain
    /// Tell the person why the save failed, then show the same alert again.
    case showFailureThenAgain(String)
}

/// The kept copies of every store and what the person is told of them (`docs/compatibility.md`,
/// "Kept copies"). It presents; the stores keep.
///
/// `notices` lists, in `KeptCopyKind` order, each kept copy the person has not saved, as of the last
/// `refresh()`. `takeLaunchAlerts()` hands out each non-derived notice once in the life of this
/// model, which the app builds once per launch. `save` writes the kept bytes, byte for byte, to the
/// file the person picks, and never changes the kept copy; it then marks the copy saved, so it is
/// not told of again until a different value is kept. `discard` is the only way a copy is removed.
/// The saved marks live in `marks` under `marksKey`; marks that cannot be read count as none and are
/// never written over.
/// Main actor only.
@MainActor
@Observable
final class KeptCopies {
    /// Key of the saved marks in `marks`: kind raw value to `fingerprint` of the saved bytes.
    static let marksKey = "keptCopiesSaved"

    /// The stores' kept copies, in the order notices are listed.
    @ObservationIgnored private let sources: [KeptCopySource]
    /// Where the saved marks are kept: the app's own preferences in the app.
    @ObservationIgnored private let marks: UserDefaults
    /// Asks the person where to save, given a suggested file name; `nil` when they cancel.
    @ObservationIgnored private let chooseDestination: @MainActor (String) -> URL?
    /// Writes bytes to a file, throwing when it cannot.
    @ObservationIgnored private let write: (Data, URL) throws -> Void
    /// Kinds already handed out by `takeLaunchAlerts()`.
    @ObservationIgnored private var alerted: Set<KeptCopyKind> = []

    /// Every kept copy not yet saved, in `KeptCopyKind` order, as of the last `refresh()`.
    private(set) var notices: [KeptCopyNotice] = []

    /// Builds the model and reads the kept copies once.
    init(
        sources: [KeptCopySource],
        marks: UserDefaults,
        chooseDestination: @escaping @MainActor (String) -> URL?,
        write: @escaping (Data, URL) throws -> Void
    ) {
        self.sources = sources.sorted { Self.order($0.kind) < Self.order($1.kind) }
        self.marks = marks
        self.chooseDestination = chooseDestination
        self.write = write
        refresh()
    }

    /// Reads every store's kept copy again and drops the marks of copies no longer kept.
    func refresh() {
        var saved = savedMarks()
        var found: [KeptCopyNotice] = []
        for source in sources {
            guard let copy = source.copy() else {
                saved[source.kind.rawValue] = nil
                continue
            }
            if let bytes = copy.bytes, saved[source.kind.rawValue] == Self.fingerprint(bytes) { continue }
            found.append(KeptCopyNotice(kind: source.kind, extent: copy.extent))
        }
        storeMarks(saved)
        if found != notices { notices = found }
    }

    /// The notices of `kinds`, in `KeptCopyKind` order.
    func notices(of kinds: Set<KeptCopyKind>) -> [KeptCopyNotice] {
        notices.filter { kinds.contains($0.kind) }
    }

    /// The notices of settings and pools not handed out before by this model; each is handed out once.
    func takeLaunchAlerts() -> [KeptCopyNotice] {
        let due = notices.filter { !$0.kind.isDerived && !alerted.contains($0.kind) }
        alerted.formUnion(due.map(\.kind))
        return due
    }

    /// Asks where to save `kind`'s kept copy and writes its bytes there unchanged.
    func save(_ kind: KeptCopyKind, language: AppLanguage) -> KeptCopySaveOutcome {
        guard let copy = source(kind)?.copy(), let bytes = copy.bytes else {
            refresh()
            return .nothingToSave
        }
        let name = language.t(Self.fileNameKey(kind)) + (copy.isStoredBytes ? ".json" : ".plist")
        guard let url = chooseDestination(name) else { return .cancelled }
        do {
            try write(bytes, url)
        } catch {
            return .failed(error.localizedDescription)
        }
        var saved = savedMarks()
        saved[kind.rawValue] = Self.fingerprint(bytes)
        storeMarks(saved)
        refresh()
        return .saved
    }

    /// Carries out `choice` in the launch alert for `kind`: a cancelled or failed save, or a discard
    /// the person does not confirm, brings the alert back; `later` leaves the copy and its line in Settings.
    func respond(
        to choice: KeptCopyAlertChoice, for kind: KeptCopyKind, language: AppLanguage, confirmDiscard: () -> Bool
    ) -> KeptCopyAlertStep {
        switch choice {
        case .saveCopy:
            switch save(kind, language: language) {
            case .saved, .nothingToSave: return .done
            case .cancelled: return .showAgain
            case .failed(let reason): return .showFailureThenAgain(reason)
            }
        case .discard:
            guard confirmDiscard() else { return .showAgain }
            discard(kind)
            return .done
        case .later:
            return .done
        }
    }

    /// Removes `kind`'s kept copy from its store.
    func discard(_ kind: KeptCopyKind) {
        source(kind)?.discard()
        refresh()
    }

    /// The length and 64-bit FNV-1a hash of `bytes`, as hex; what a saved mark holds.
    static func fingerprint(_ bytes: Data) -> String {
        let hash = bytes.reduce(UInt64(0xCBF2_9CE4_8422_2325)) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
        return "\(bytes.count)-\(String(hash, radix: 16))"
    }

    /// The source of `kind`, or `nil` when none was given.
    private func source(_ kind: KeptCopyKind) -> KeptCopySource? {
        sources.first { $0.kind == kind }
    }

    /// The saved marks, or none when they cannot be read.
    private func savedMarks() -> [String: String] {
        marks.dictionary(forKey: Self.marksKey) as? [String: String] ?? [:]
    }

    /// Writes `saved` when it changed, removing the key when it is empty; a stored value that is not
    /// marks, such as a newer version's, is left alone.
    private func storeMarks(_ saved: [String: String]) {
        let current = marks.object(forKey: Self.marksKey)
        guard current == nil || current is [String: String], (current as? [String: String] ?? [:]) != saved else { return }
        if saved.isEmpty {
            marks.removeObject(forKey: Self.marksKey)
        } else {
            marks.set(saved, forKey: Self.marksKey)
        }
    }

    /// Where `kind` sits in `KeptCopyKind.allCases`.
    private static func order(_ kind: KeptCopyKind) -> Int {
        KeptCopyKind.allCases.firstIndex(of: kind) ?? 0
    }

    /// The suggested file name, without extension, for saving `kind`.
    private static func fileNameKey(_ kind: KeptCopyKind) -> KeptCopyLoc {
        switch kind {
        case .settings: .fileNameSettings
        case .pools: .fileNamePools
        case .verse: .fileNameVerse
        case .shuffleOrder: .fileNameShuffleOrder
        }
    }
}
