import Foundation

/// A stored value a store keeps unchanged because this version could not read all of it, or would
/// lose part of it if it wrote it back (`docs/compatibility.md`, "Kept copies"): the value under the
/// store's backup key, else the value under its own key while part of it does not load.
///
/// A snapshot taken when asked for: it never writes, and it does not follow later changes to the
/// store. `find` and `discard` are the only ways stores reach a kept copy, so the rule for which
/// value is the copy, and that discarding is the only way to remove it, lives here.
struct KeptCopy {
    /// How much of a kept value this version reads.
    enum Extent: Hashable, Sendable {
        /// None of it: it is not in the expected form, such as a top level that is not a JSON object
        /// for settings or an array for pools, or not JSON at all.
        case nothing
        /// Some of it: a field fell back or an item was left out.
        case part
        /// Everything it knows: the value also holds data this version does not keep, such as keys a
        /// newer version added.
        case all
    }

    /// The value exactly as stored in defaults; usually `Data`, but another program can store any
    /// property-list value.
    let stored: Any
    /// How much of `stored` this version reads.
    let extent: Extent

    /// The kept copy of `stored`, judged by how `read` read it.
    init<Value>(stored: Any, read: JSONIngest.Read<Value>) {
        self.stored = stored
        extent = read.value == nil ? .nothing : read.leftOut ? .part : .all
    }

    /// The bytes to save: `stored` itself when it is `Data`, else its XML property list; `nil` when
    /// it cannot be written as one.
    var bytes: Data? {
        if let data = stored as? Data { return data }
        return try? PropertyListSerialization.data(fromPropertyList: stored, format: .xml, options: 0)
    }

    /// Whether `bytes` are the stored bytes themselves rather than a property list of the value.
    var isStoredBytes: Bool { stored is Data }
}
