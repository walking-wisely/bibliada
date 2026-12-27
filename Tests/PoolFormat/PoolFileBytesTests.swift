import Foundation
import Testing

/// Pins `PoolFileBytes.read`: an oversized file is never loaded whole.
struct PoolFileBytesTests {
    /// Writes `count` bytes to a fresh temporary file.
    static func file(of count: Int) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bibliada-poolbytes-\(UUID().uuidString)")
        try Data(repeating: 0x41, count: count).write(to: url)
        return url
    }

    @Test func readingStopsOneBytePastTheLimit() throws {
        let url = try Self.file(of: 100)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try PoolFileBytes.read(contentsOf: url, limit: 10).count == 11)
    }

    @Test func aFileWithinTheLimitIsReadWhole() throws {
        for count in [0, 10, 11] {
            let url = try Self.file(of: count)
            defer { try? FileManager.default.removeItem(at: url) }
            #expect(try PoolFileBytes.read(contentsOf: url, limit: 11).count == count, "count \(count)")
        }
    }

    @Test func aMissingFileThrows() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bibliada-missing-\(UUID().uuidString)")
        #expect(throws: (any Error).self) { try PoolFileBytes.read(contentsOf: url) }
    }
}
