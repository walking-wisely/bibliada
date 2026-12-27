import Foundation

/// An in-memory `FileAccess` that records every call as a string such as `read /a`.
final class RecordingFileAccess: FileAccess, @unchecked Sendable {
    /// Guards the files and the log.
    private let lock = NSLock()
    /// File bytes by path.
    private var files: [String: Data]
    /// Every call received, in order.
    private var log: [String] = []

    /// A file system holding `files`, keyed by path.
    init(files: [String: Data] = [:]) {
        self.files = files
    }

    /// Every call received, in order.
    var calls: [String] { lock.withLock { log } }

    /// The bytes at `url`; throws a no-such-file error when absent.
    func read(_ url: URL) throws -> Data {
        try lock.withLock {
            log.append("read \(url.path)")
            guard let data = files[url.path] else { throw CocoaError(.fileReadNoSuchFile) }
            return data
        }
    }

    /// The first `count` bytes at `url`; throws a no-such-file error when absent.
    func read(_ url: URL, upToCount count: Int) throws -> Data {
        try lock.withLock {
            log.append("read \(url.path) upTo \(count)")
            guard let data = files[url.path] else { throw CocoaError(.fileReadNoSuchFile) }
            return data.prefix(count)
        }
    }

    /// Stores `data` at `url`.
    func write(_ data: Data, to url: URL, atomically: Bool) throws {
        lock.withLock {
            log.append("write \(url.path)")
            files[url.path] = data
        }
    }

    /// Removes `url`; throws when absent.
    func remove(_ url: URL) throws {
        try lock.withLock {
            log.append("remove \(url.path)")
            guard files.removeValue(forKey: url.path) != nil else { throw CocoaError(.fileNoSuchFile) }
        }
    }

    /// Whether `url` holds a file.
    func exists(_ url: URL) -> Bool {
        lock.withLock {
            log.append("exists \(url.path)")
            return files[url.path] != nil
        }
    }

    /// The files whose path starts with the folder's path.
    func contents(ofDirectory url: URL) throws -> [URL] {
        lock.withLock {
            log.append("contents \(url.path)")
            return files.keys.filter { $0.hasPrefix(url.path + "/") }.sorted().map { URL(fileURLWithPath: $0) }
        }
    }

    /// Records the call; folders are not modelled.
    func createDirectory(_ url: URL) throws {
        lock.withLock { log.append("createDirectory \(url.path)") }
    }
}
