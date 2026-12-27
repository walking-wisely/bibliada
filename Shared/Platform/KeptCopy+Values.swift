import Foundation

extension KeptCopy {
    /// The copy among values already read: `backup`, else `stored` when part of it does not load;
    /// `nil` when neither. Does no I/O.
    static func find<Value>(stored: Any?, backup: Any?, read: (Any) -> JSONIngest.Read<Value>) -> KeptCopy? {
        if let backup {
            return KeptCopy(stored: backup, read: read(backup))
        }
        guard let stored else { return nil }
        let loaded = read(stored)
        return loaded.leftOut ? KeptCopy(stored: stored, read: loaded) : nil
    }
}

/// A kept copy holds an immutable property-list value read from a store, so it is safe to hand between actors.
extension KeptCopy: @unchecked Sendable {}
