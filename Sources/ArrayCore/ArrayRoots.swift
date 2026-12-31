import Foundation

/// 行列字根的顯示方式。
public enum RootStyle: String, CaseIterable {
    /// `3⇣0⇡7⇡`
    case position
    /// `CPU`
    case letter
    /// `3⇣0⇡7⇡ CPU`
    case both
}

/// 反查：由字找出行列的拆碼、簡碼與特別碼。
public final class ArrayRoots {
    static let emptySlot = "⎔"
    static let selectionKeys = Array("1234567890")

    private let main: CinTable
    private var codes: [String: [String]] = [:]
    private var shortCodes: [String: [(code: String, key: Character)]] = [:]
    private var specialCodes: [String: String] = [:]

    public init(main: CinTable, shortCode: CinTable, special: CinTable) {
        self.main = main
        for code in special.codes {
            for char in special.lookup(code) where specialCodes[char] == nil {
                specialCodes[char] = code
            }
        }
        for code in main.codes where code.last?.isNumber != true {
            for char in main.lookup(code) { codes[char, default: []].append(code) }
        }
        for code in shortCode.codes {
            for (key, char) in zip(Self.selectionKeys, shortCode.lookup(code))
            where char != Self.emptySlot {
                shortCodes[char, default: []].append((code, key))
            }
        }
    }

    /// 完整拆碼（不含特別碼）。多種拆法時，最完整的（最長的）排在最前面。
    public func fullCodes(of char: String) -> [String] {
        let all = codes[char] ?? []
        let regular = all.filter { $0 != specialCodes[char] }
        return (regular.isEmpty ? all : regular)
            .enumerated()
            .sorted { ($1.element.count, $0.offset) < ($0.element.count, $1.offset) }
            .map(\.element)
    }

    public func specialCode(of char: String) -> String? {
        specialCodes[char]
    }

    public func format(_ code: String, style: RootStyle) -> String {
        switch style {
        case .position: return main.displayName(of: code)
        case .letter: return code.uppercased()
        case .both: return "\(main.displayName(of: code)) \(code.uppercased())"
        }
    }

    /// 候選字旁的簡短註記。詞會逐字列出，查不到的字以 `—` 表示。
    public func annotation(for text: String, style: RootStyle) -> String? {
        // 詞裡若同時顯示兩種寫法會太長，只留鍵位。
        let style = text.count > 1 && style == .both ? .position : style
        let parts = text.map { char in
            fullCodes(of: String(char)).first.map { format($0, style: style) }
        }
        guard parts.contains(where: { $0 != nil }) else { return nil }
        return parts.map { $0 ?? "—" }.joined(separator: " · ")
    }

    /// 詞的字根提示，每六個字一行，例如 `大小　1- · 4⇣`。
    public func phraseExplanation(for text: String, style: RootStyle) -> String? {
        let characters = Array(text)
        let lines = stride(from: 0, to: characters.count, by: 6).compactMap { start in
            let part = String(characters[start..<min(start + 6, characters.count)])
            return annotation(for: part, style: style).map { "\(part)　\($0)" }
        }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    /// 送字後的學習提示，例如 `溫　3⇣0⇡7⇡ CPU　簡碼 C/ 1　特別碼 UC`。
    public func explanation(for char: String, style: RootStyle) -> String? {
        let full = fullCodes(of: char)
        guard !full.isEmpty else { return nil }
        var parts = [char, full.map { format($0, style: style) }.joined(separator: "、")]
        if let short = shortCodes[char]?.first {
            parts.append("簡碼 \(format(short.code, style: style))+\(short.key)")
        }
        if let special = specialCodes[char] {
            parts.append("特別碼 \(format(special, style: style))")
        }
        return parts.joined(separator: "　")
    }
}
