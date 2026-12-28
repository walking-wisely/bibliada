import Foundation

/// A feature's own set of localized strings, looked up with `AppLanguage.t(_:)`.
///
/// Lets each feature keep its strings in its own enum and file. Lookups fall back to English,
/// then to the raw key.
protocol LocalizedKeySet: RawRepresentable, Hashable, CaseIterable, Sendable where RawValue == String {
    /// Every key's text by language; a missing language falls back to English, a missing key to its raw value.
    static var table: [Self: [AppLanguage: String]] { get }
    /// The counted phrases of the set, each worded by a group of four keys.
    static var pluralGroups: [PluralKeys<Self>] { get }
}

extension LocalizedKeySet {
    /// No counted phrases unless a set declares some.
    static var pluralGroups: [PluralKeys<Self>] { [] }
}

/// String lookup for any `LocalizedKeySet`.
extension AppLanguage {
    /// The string for `key` in this language, else English, else the raw key.
    func t<Key: LocalizedKeySet>(_ key: Key) -> String {
        Key.table[key]?[self] ?? Key.table[key]?[.en] ?? key.rawValue
    }

    /// The string for `key` with `%@`-style placeholders filled in order.
    func t<Key: LocalizedKeySet>(_ key: Key, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }
}
