import Foundation

/// The names a pool goes by outside its stored `name`: the label in lists and menus, the name an
/// exported document carries, and the file name the save panel suggests.
///
/// The curated pool is labelled with its localized name and a name that is blank after trimming
/// with the localized untitled name; every other name is used as stored. An exported document
/// never carries a blank name, because import refuses one, so a pool always exports to a file the
/// app can import again under the same label. A suggested file name is never blank, never hidden
/// by a leading dot, holds no path separator, colon or control character, and ends with the
/// format's extension. Nothing here changes what is stored.
enum PoolNaming {
    /// The longest suggested file name before its extension, in UTF-8 bytes, well inside the
    /// 255-byte limit of APFS.
    static let maxFileNameBytes = 200

    /// The label lists, menus and the editor title show for `pool`.
    static func displayName(of pool: VersePool, in language: AppLanguage) -> String {
        if pool.isBuiltIn { return language.t(PoolLoc.curatedPoolName) }
        return exportedName(of: pool, in: language)
    }

    /// The name an exported document carries: the stored name, or the untitled name when it is blank.
    static func exportedName(of pool: VersePool, in language: AppLanguage) -> String {
        pool.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? language.t(PoolLoc.untitledPoolName)
            : pool.name
    }

    /// The file name the save panel suggests for exporting `pool` as `format`, extension included.
    static func suggestedFileName(for pool: VersePool, as format: PoolExportFormat, in language: AppLanguage) -> String {
        let base = safeFileBase(exportedName(of: pool, in: language))
        return "\(base.isEmpty ? safeFileBase(language.t(PoolLoc.untitledPoolName)) : base).\(format.fileExtension)"
    }

    /// `name` with separators, colons and control characters replaced, leading dots and outer
    /// whitespace dropped, and cut to `maxFileNameBytes`.
    private static func safeFileBase(_ name: String) -> String {
        let replaced = String(name.unicodeScalars.map { scalar -> Character in
            if scalar == "/" || scalar == ":" { return "-" }
            if CharacterSet.controlCharacters.contains(scalar) || CharacterSet.newlines.contains(scalar) { return " " }
            return Character(scalar)
        })
        var base = Substring(replaced.trimmingCharacters(in: .whitespacesAndNewlines))
        base = base.drop { $0 == "." }
        var cut = ""
        for character in base {
            guard cut.utf8.count + String(character).utf8.count <= maxFileNameBytes else { break }
            cut.append(character)
        }
        return cut.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension PoolExportFormat {
    /// The file extension, without the dot, that this format is written with.
    var fileExtension: String {
        switch self {
        case .bibliadaPoolDocument: "bibliadapool"
        case .plainText: "txt"
        }
    }
}
