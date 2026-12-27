import Foundation

/// The real file system.
struct LiveFileAccess: FileAccess {
    /// The bytes of the file at `url`.
    func read(_ url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    /// At most `count` bytes from the start of the file at `url`.
    func read(_ url: URL, upToCount count: Int) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try handle.read(upToCount: count) ?? Data()
    }

    /// Writes `data` to `url`.
    func write(_ data: Data, to url: URL, atomically: Bool) throws {
        try data.write(to: url, options: atomically ? .atomic : [])
    }

    /// Deletes the item at `url`.
    func remove(_ url: URL) throws {
        try FileManager.default.removeItem(at: url)
    }

    /// Whether something exists at `url`.
    func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    /// The items directly inside the folder at `url`.
    func contents(ofDirectory url: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
    }

    /// Creates the folder at `url`, and the folders above it.
    func createDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
