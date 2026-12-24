import Foundation

/// OpenVanilla `.cin` 格式的對照表。
public final class CinTable {
    /// 字根鍵 → 顯示名稱（例如 `c` → `3⇣`）。
    public private(set) var keyNames: [Character: String] = [:]
    /// 依檔案順序排列、不重複的字碼。
    public private(set) var codes: [String] = []
    private var values: [String: [String]] = [:]

    public init(data: Data) {
        enum Section { case none, keyName, charDef }
        var section = Section.none

        for lineBytes in data.split(whereSeparator: { $0 == 0x0A || $0 == 0x0D }) {
            guard let (key, value) = Self.fields(of: lineBytes) else { continue }

            if key == "%chardef" || key == "%keyname" {
                let opened: Section = key == "%chardef" ? .charDef : .keyName
                section = value == "begin" ? opened : .none
                continue
            }
            // `#` 開頭是註解，除非它正在定義 `#` 這個鍵（例如 `# ＃`）。
            if key.hasPrefix("#"), key.count > 1 || value.count > 1 { continue }

            switch section {
            case .none:
                break
            case .keyName:
                if let char = key.first, key.count == 1 { keyNames[char] = value }
            case .charDef:
                if values[key] == nil { codes.append(key) }
                values[key, default: []].append(value)
            }
        }
    }

    public convenience init(contentsOf url: URL) throws {
        self.init(data: try Data(contentsOf: url))
    }

    public func lookup(_ code: String) -> [String] {
        values[code] ?? []
    }

    /// 萬用字元查詢：`?` 代表一個鍵，`*` 代表零個以上的鍵。結果不重複。
    public func lookup(wildcard pattern: String, limit: Int = 500) -> [String] {
        let pattern = Array(pattern.utf8)
        var seen = Set<String>()
        var result: [String] = []
        for code in codes where Self.matches(Array(code.utf8), pattern) {
            for value in lookup(code) where seen.insert(value).inserted {
                result.append(value)
                if result.count == limit { return result }
            }
        }
        return result
    }

    public func displayName(of code: String) -> String {
        code.map { keyNames[$0] ?? String($0) }.joined()
    }

    private static func fields(of line: Data) -> (String, String)? {
        let isSpace = { (byte: UInt8) in byte == 0x20 || byte == 0x09 }
        guard let keyEnd = line.firstIndex(where: isSpace),
            let valueStart = line[keyEnd...].firstIndex(where: { !isSpace($0) }),
            let valueEnd = line.lastIndex(where: { !isSpace($0) }),
            keyEnd > line.startIndex
        else { return nil }
        return (
            String(decoding: line[..<keyEnd], as: UTF8.self),
            String(decoding: line[valueStart...valueEnd], as: UTF8.self)
        )
    }

    static func matches(_ text: [UInt8], _ pattern: [UInt8]) -> Bool {
        let any = UInt8(ascii: "*")
        let one = UInt8(ascii: "?")
        var t = 0
        var p = 0
        var star: (pattern: Int, text: Int)?
        while t < text.count {
            if p < pattern.count, pattern[p] == any {
                star = (p, t)
                p += 1
            } else if p < pattern.count, pattern[p] == one || pattern[p] == text[t] {
                t += 1
                p += 1
            } else if let last = star {
                star = (last.pattern, last.text + 1)
                p = last.pattern + 1
                t = last.text + 1
            } else {
                return false
            }
        }
        return pattern[p...].allSatisfy { $0 == any }
    }
}
