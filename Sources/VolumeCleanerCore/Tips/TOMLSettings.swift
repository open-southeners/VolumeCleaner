/// The plain `key = value` settings of a TOML file, by table. Enough to tell
/// whether a setting is in place; not a TOML parser. Arrays of tables, inline
/// tables and multi-line values are skipped.
struct TOMLSettings: Sendable, Equatable {
    /// Table name (`""` for the top) → key → value, quotes removed.
    private(set) var tables: [String: [String: String]] = [:]

    init(_ text: String) {
        var table = ""
        var skipping = false
        for rawLine in text.split(omittingEmptySubsequences: true, whereSeparator: \.isNewline) {
            let line = Self.withoutComment(rawLine).trimmingWhitespace()
            if line.isEmpty { continue }
            if line.hasPrefix("[[") {
                skipping = true
            } else if line.hasPrefix("["), line.hasSuffix("]") {
                table = Self.unquotedKey(String(line.dropFirst().dropLast()))
                skipping = false
            } else if !skipping, let equals = line.firstIndex(of: "=") {
                var key = Self.unquotedKey(String(line[..<equals]))
                let value = Self.unquotedValue(String(line[line.index(after: equals)...]))
                // A dotted key such as `install.globalStore` belongs to its table.
                var keyTable = table
                if let dot = key.lastIndex(of: ".") {
                    let prefix = String(key[..<dot])
                    keyTable = table.isEmpty ? prefix : table + "." + prefix
                    key = String(key[key.index(after: dot)...])
                }
                tables[keyTable, default: [:]][key] = value
            }
        }
    }

    func value(_ key: String, in table: String = "") -> String? {
        tables[table]?[key]
    }

    /// `true` or `false`, also when written as a string; `nil` otherwise.
    func bool(_ key: String, in table: String = "") -> Bool? {
        switch value(key, in: table)?.lowercased() {
        case "true": true
        case "false": false
        default: nil
        }
    }

    func hasTable(_ table: String) -> Bool {
        tables[table] != nil
    }

    // MARK: - Lines

    /// The line up to a `#` that is not inside a string.
    private static func withoutComment(_ line: Substring) -> Substring {
        var quote: Character?
        for index in line.indices {
            let character = line[index]
            if let open = quote {
                if character == open { quote = nil }
            } else if character == "\"" || character == "'" {
                quote = character
            } else if character == "#" {
                return line[..<index]
            }
        }
        return line
    }

    /// A key or table name without spaces around its parts or quotes.
    private static func unquotedKey(_ key: String) -> String {
        key.split(separator: ".", omittingEmptySubsequences: false)
            .map { unquoted($0.trimmingWhitespace()) }
            .joined(separator: ".")
    }

    private static func unquotedValue(_ value: String) -> String {
        unquoted(value.trimmingWhitespace())
    }

    private static func unquoted(_ text: Substring) -> String {
        if text.count >= 2, let first = text.first, first == "\"" || first == "'", text.last == first {
            return String(text.dropFirst().dropLast())
        }
        return String(text)
    }
}

extension StringProtocol where SubSequence == Substring {
    func trimmingWhitespace() -> Substring {
        let start = firstIndex { !$0.isWhitespace } ?? endIndex
        let end = lastIndex { !$0.isWhitespace }.map(index(after:)) ?? start
        return self[start..<Swift.max(start, end)]
    }
}
