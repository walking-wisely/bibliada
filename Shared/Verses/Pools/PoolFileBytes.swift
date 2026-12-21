import Foundation

/// The bytes of a pool file as import takes them, `.bibliadapool` or plain text alike, and the
/// limit on pasted text.
///
/// A file larger than `maxByteCount` is refused as `PoolDocumentError.tooLarge` before anything is
/// parsed, and `read` never loads more than one byte past the limit. Text must be UTF-8, or UTF-16
/// starting with a byte-order mark; anything else is refused as `unreadableText`, never read as
/// empty or partial text. Pasted text longer than `maxByteCount` in UTF-8 is refused as `tooLarge`
/// the same way, before any line is parsed.
enum PoolFileBytes {
    /// The largest pool file import accepts, 32 MiB; a file of exactly this size is accepted.
    static let maxByteCount = 32 * 1024 * 1024

    /// The file at `url`, read only up to one byte past `limit` so an oversized file is never loaded whole.
    static func read(contentsOf url: URL, limit: Int = maxByteCount) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try handle.read(upToCount: limit + 1) ?? Data()
    }

    /// The text `data` holds, refusing it as too large or as not UTF-8 or byte-order-marked UTF-16.
    static func text(from data: Data) throws(PoolDocumentError) -> String {
        guard data.count <= maxByteCount else { throw .tooLarge }
        let isUTF16 = data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF])
        guard let text = String(data: data, encoding: isUTF16 ? .utf16 : .utf8) else { throw .unreadableText }
        return text
    }

    /// `text` as pasted, refusing it as too large when its UTF-8 form passes `maxByteCount`.
    static func text(pasted text: String) throws(PoolDocumentError) -> String {
        guard text.utf8.count <= maxByteCount else { throw .tooLarge }
        return text
    }
}
