import Foundation

/// The CLDR plural category a count falls in for a language.
enum PluralCategory: String, CaseIterable, Sendable {
    case one
    case few
    case many
    case other
}

extension AppLanguage {
    /// The category of the whole number `count` in this language: English has one and other, Ukrainian one, few and many.
    func pluralCategory(of count: Int) -> PluralCategory {
        let n = count.magnitude
        switch self {
        case .en:
            return n == 1 ? .one : .other
        case .uk:
            if n % 10 == 1 && n % 100 != 11 { return .one }
            if (2...4).contains(n % 10) && !(12...14).contains(n % 100) { return .few }
            return .many
        }
    }
}

/// The four keys that word one counted phrase, one per plural category.
struct PluralKeys<Key: LocalizedKeySet>: Sendable where Key: Sendable {
    /// The key for the `one` category.
    let one: Key
    /// The key for the `few` category.
    let few: Key
    /// The key for the `many` category.
    let many: Key
    /// The key for the `other` category.
    let other: Key

    /// Every key of the group.
    var all: [Key] { [one, few, many, other] }

    /// The key for `category`.
    func key(for category: PluralCategory) -> Key {
        switch category {
        case .one: one
        case .few: few
        case .many: many
        case .other: other
        }
    }
}

extension AppLanguage {
    /// The phrase worded for `count`, with `count` as the first format argument and `extra` after it.
    func t<Key: LocalizedKeySet>(_ keys: PluralKeys<Key>, count: Int, _ extra: CVarArg...) -> String {
        String(format: t(keys.key(for: pluralCategory(of: count))), arguments: [count] + extra)
    }
}
