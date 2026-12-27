import Foundation

/// Bridge until `KeptCopySource` reads asynchronously: holds the kept verse copy as read at launch,
/// so the synchronous source can hand it over, and discards it through the cache.
@MainActor
final class KeptVerseBridge {
    /// The cache the copy was read from.
    private let cache: VerseCache
    /// The kept copy as read at launch; `nil` once discarded or when none is kept.
    private(set) var copy: KeptCopy?

    /// Reads the copy `cache` keeps now.
    init(cache: VerseCache) async {
        self.cache = cache
        copy = await cache.keptUnreadableVerse
    }

    /// The removal started by the last `discard()`.
    private var removal: Task<Void, Never>?

    /// Forgets the copy and has the cache remove it.
    func discard() {
        copy = nil
        removal = Task { [cache] in await cache.discardUnreadableVerse() }
    }

    /// Returns once the removal started by `discard()` has landed.
    func flush() async {
        await removal?.value
    }
}
