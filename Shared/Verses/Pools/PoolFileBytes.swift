import Foundation

/// The bytes of a pool file as import takes them, `.bibliadapool` or plain text alike, and the
/// limit on pasted text.
///
/// A file larger than `maxByteCount` is refused as `PoolDocumentError.tooLarge` before anything is
/// parsed, and `read` never loads more than one byte past the limit. Text must be UTF-8, or UTF-16
/// starting with a byte-order mark; anything else is refused as `unreadableText` with the 1-based
/// line of the first byte that does not decode, never read as empty or partial text. A UTF-8
/// byte-order mark is not part of the text. A line ends at a line feed, a carriage return, or both.
/// Pasted text longer than `maxByteCount` in UTF-8 is refused as `tooLarge` the same way, before
/// any line is parsed.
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
        guard let text = String(data: data, encoding: isUTF16 ? .utf16 : .utf8) else {
            throw .unreadableText(line: isUTF16 ? firstUnreadableUTF16Line(data) : firstUnreadableUTF8Line(data))
        }
        return text
    }

    /// `text` as pasted, refusing it as too large when its UTF-8 form passes `maxByteCount`.
    static func text(pasted text: String) throws(PoolDocumentError) -> String {
        guard text.utf8.count <= maxByteCount else { throw .tooLarge }
        return text
    }

    /// The line of the first byte in `data` that is not UTF-8, or the last line when none is found.
    private static func firstUnreadableUTF8Line(_ data: Data) -> Int {
        var bytes = data.makeIterator()
        var parser = Unicode.UTF8.ForwardParser()
        return firstUnreadableLine(&parser, &bytes) { Unicode.UTF8.decode($0).value }
    }

    /// The line of the first unit in `data`, after its byte-order mark, that is not UTF-16, or the last line.
    private static func firstUnreadableUTF16Line(_ data: Data) -> Int {
        let bigEndian = data.starts(with: [0xFE, 0xFF])
        let bytes = Array(data.dropFirst(2))
        var units = stride(from: 0, to: bytes.count, by: 2).lazy.map { index -> UInt16 in
            // An odd last byte stands alone as a unit no scalar starts with, so it reads as an error.
            guard index + 1 < bytes.count else { return 0xDC00 }
            return bigEndian
                ? UInt16(bytes[index]) << 8 | UInt16(bytes[index + 1])
                : UInt16(bytes[index + 1]) << 8 | UInt16(bytes[index])
        }.makeIterator()
        var parser = Unicode.UTF16.ForwardParser()
        return firstUnreadableLine(&parser, &units) { Unicode.UTF16.decode($0).value }
    }

    /// Counts lines through `units` until `parser` meets one that does not decode, and returns that line.
    private static func firstUnreadableLine<Parser: Unicode.Parser, Units: IteratorProtocol>(
        _ parser: inout Parser, _ units: inout Units, scalarValue: (Parser.Encoding.EncodedScalar) -> UInt32
    ) -> Int where Units.Element == Parser.Encoding.CodeUnit {
        var line = 1
        var afterCarriageReturn = false
        while true {
            switch parser.parseScalar(from: &units) {
            case .valid(let scalar):
                let value = scalarValue(scalar)
                if value == 0x0D || (value == 0x0A && !afterCarriageReturn) { line += 1 }
                afterCarriageReturn = value == 0x0D
            case .error:
                return line
            case .emptyInput:
                return line
            }
        }
    }
}
