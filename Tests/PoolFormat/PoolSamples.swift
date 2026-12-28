import Foundation
import Testing

/// Reads the `.bibliadapool` and plain-text sample files kept under `Tests/Samples/PoolFiles`.
enum PoolSamples {
    /// The bytes of a sample by file name and extension.
    static func data(_ name: String, _ fileExtension: String = "bibliadapool") throws -> Data {
        let url = try #require(Bundle(for: PoolSampleBundleMarker.self).url(forResource: name, withExtension: fileExtension))
        return try Data(contentsOf: url)
    }

    /// A sample as text.
    static func text(_ name: String, _ fileExtension: String) throws -> String {
        try #require(String(data: data(name, fileExtension), encoding: .utf8))
    }
}

/// Anchors `Bundle(for:)` to the test bundle that holds the samples.
private final class PoolSampleBundleMarker {}
