import Foundation

/// Reads and writes files. Every method throws what the file system throws and does nothing else.
/// Only a domain store names a path.
protocol FileAccess: EffectWrapper, Sendable {
    /// The bytes of the file at `url`.
    func read(_ url: URL) throws -> Data
    /// At most `count` bytes from the start of the file at `url`; never loads the rest.
    func read(_ url: URL, upToCount count: Int) throws -> Data
    /// Writes `data` to `url`, atomically when `atomically` is true.
    func write(_ data: Data, to url: URL, atomically: Bool) throws
    /// Deletes the file or folder at `url`.
    func remove(_ url: URL) throws
    /// Whether something exists at `url`.
    func exists(_ url: URL) -> Bool
    /// The items directly inside the folder at `url`.
    func contents(ofDirectory url: URL) throws -> [URL]
    /// Creates the folder at `url`, and the folders above it.
    func createDirectory(_ url: URL) throws
}
