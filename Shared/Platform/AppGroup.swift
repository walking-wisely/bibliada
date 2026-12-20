import Foundation
import Security

/// Resolves the App Group suite name at runtime.
///
/// The entitlements declare `$(TeamIdentifierPrefix)group.com.bibliada.shared`, which Xcode
/// expands only in the signed entitlements, so the team prefix is read back from this
/// process's code signature.
enum AppGroup {
    /// The team-prefixed group name, or the bare name for an unsigned build.
    static let suiteName: String = {
        let prefix = teamIdentifierPrefix.map { "\($0)." } ?? ""
        return "\(prefix)group.com.bibliada.shared"
    }()

    /// The team identifier from this process's signature, or `nil` when unsigned.
    private static let teamIdentifierPrefix: String? = {
        guard let task = SecTaskCreateFromSelf(nil) else { return nil }
        guard let value = SecTaskCopyValueForEntitlement(
            task,
            "com.apple.developer.team-identifier" as CFString,
            nil
        ) else { return nil }
        return value as? String
    }()
}
