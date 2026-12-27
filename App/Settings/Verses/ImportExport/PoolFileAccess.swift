import Foundation

extension PoolInterchange {
    /// An interchange wired to the real file system, pool store and current settings.
    static func live(store: VersePoolStore, settings: SettingsStore, files: any FileAccess = LiveFileAccess()) -> PoolInterchange {
        let access = PoolFileAccess(files: files)
        return PoolInterchange(
            translationID: settings.settings.translationID,
            language: settings.settings.language,
            accessFile: PoolFileAccess.withSecurityScope,
            readFile: access.read,
            writeFile: access.write,
            addPool: { store.add($0) }
        )
    }
}

/// File access for pool interchange from inside the sandbox.
struct PoolFileAccess {
    /// The files read and written.
    let files: any FileAccess

    /// A pool file access over `files`.
    init(files: any FileAccess = LiveFileAccess()) {
        self.files = files
    }

    /// Runs `body` with security-scoped access to `url`, which panel and Finder URLs need in the sandbox.
    static func withSecurityScope(_ url: URL, _ body: () -> Void) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        body()
    }

    /// The contents of `url` up to one byte past the import limit, or nil if it cannot be read.
    func read(_ url: URL) -> Data? {
        try? PoolFileBytes.read(contentsOf: url, files: files)
    }

    /// Writes `data` to `url` atomically.
    func write(_ data: Data, to url: URL) throws {
        try files.write(data, to: url, atomically: true)
    }
}
