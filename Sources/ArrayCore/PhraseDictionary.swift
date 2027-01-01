import Foundation

/// 注音詞庫與轉換。輸入是沒有分隔的注音鍵，聲調可省略；有打聲調就必須相符。
///
/// 檔案格式見 Tools/build-phrases.py。內容保持原始位元組並以二分搜尋查詢，
/// 二十多萬個詞不必全部變成 Swift 物件。
public final class PhraseDictionary {
    public struct Conversion: Equatable {
        public var text: String
        /// 這個候選用掉開頭的幾個鍵。
        public var keyCount: Int
    }

    private struct Entry {
        var code: ArraySlice<UInt8>
        var text: String
        var score: Int
    }

    private static let tab = UInt8(ascii: "\t")
    private static let newline = UInt8(ascii: "\n")
    private static let tones = Set("3467".utf8)
    /// 單一音節沒打聲調時，比這個分數常用的一聲字排在最前面。
    private static let commonScore = 6500

    private let bytes: [UInt8]
    private let lineStarts: [Int]

    public init(data: Data) {
        bytes = [UInt8](data)
        var starts: [Int] = []
        var isLineStart = true
        for (index, byte) in bytes.enumerated() {
            if isLineStart, byte != UInt8(ascii: "#"), byte != Self.newline { starts.append(index) }
            isLineStart = byte == Self.newline
        }
        lineStarts = starts
    }

    /// 開頭可能的轉換，依建議順序排列：最佳整句，再來是由長到短的詞與單字。
    public func conversions(for keys: String) -> [Conversion] {
        let keys = Array(keys.utf8)
        let segments = segments(from: 0, in: keys)
        var result: [Conversion] = []
        if let best = bestConversion(of: keys) { result.append(best) }

        for (end, entries) in segments.reversed() {
            let isWhole = end == keys.count
            let ordered = isWhole && isSingleTonelessSyllable(keys) ? tone1First(entries) : entries
            if isWhole, isSingleTonelessSyllable(keys) { result.removeAll() }
            result += ordered.map { Conversion(text: $0.text, keyCount: end) }
        }
        var seen = Set<String>()
        return result.filter { seen.insert($0.text).inserted }
    }

    // MARK: 整句

    /// 以詞頻找出分數最好的斷詞。開頭能轉換多遠就轉換多遠，剩下的留給使用者繼續打。
    private func bestConversion(of keys: [UInt8]) -> Conversion? {
        var best: [(score: Int, text: String)?] = Array(repeating: nil, count: keys.count + 1)
        best[0] = (0, "")
        for start in keys.indices {
            guard let prefix = best[start] else { continue }
            for (end, entries) in segments(from: start, in: keys, onlyBest: true) {
                guard let top = entries.first else { continue }
                let score = prefix.score + top.score
                if best[end].map({ score < $0.score }) ?? true {
                    best[end] = (score, prefix.text + top.text)
                }
            }
        }
        guard let end = best.lastIndex(where: { $0 != nil }), end > 0, let found = best[end] else {
            return nil
        }
        return Conversion(text: found.text, keyCount: end)
    }

    // MARK: 單一音節

    private func isSingleTonelessSyllable(_ keys: [UInt8]) -> Bool {
        var reading = ZhuyinReading()
        for key in keys { reading.insert(Character(UnicodeScalar(key))) }
        return Array(reading.code.utf8) == keys && !keys.contains(where: Self.tones.contains)
    }

    /// 沒打聲調時先列常用的一聲字，其餘依常用度；兩個字以上的詞（ㄒㄧㄢ → 西安）排在第二。
    private func tone1First(_ entries: [Entry]) -> [Entry] {
        let words = entries.filter { $0.text.count > 1 }
        let characters = entries.filter { $0.text.count == 1 }
        let isFirst = { (entry: Entry) in
            entry.score < Self.commonScore && !entry.code.contains(where: Self.tones.contains)
        }
        let ordered = characters.filter(isFirst) + characters.filter { !isFirst($0) }
        return Array(ordered.prefix(1)) + words + Array(ordered.dropFirst())
    }

    // MARK: 查詢

    /// 從 `start` 開始的所有詞，依結束位置由短到長；每組依常用度排列。
    /// - Parameter onlyBest: 每組只取最常用的一個，計算整句時不必解析全部同音字。
    private func segments(
        from start: Int, in keys: [UInt8], onlyBest: Bool = false
    ) -> [(end: Int, entries: [Entry])] {
        var result: [(Int, [Entry])] = []
        var plain: [UInt8] = []
        var end = start
        while end < keys.count {
            if Self.tones.contains(keys[end]) {
                // 詞不會以聲調開頭。
                if plain.isEmpty { return result }
            } else {
                plain.append(keys[end])
            }
            end += 1
            let first = lowerBound(plain)
            guard first < lineStarts.count, line(first, hasPrefix: plain) else { return result }
            let entries = entries(
                plain, from: first, typed: keys[start..<end], limit: onlyBest ? 1 : .max)
            if !entries.isEmpty { result.append((end, entries)) }
        }
        return result
    }

    private func entries(
        _ plain: [UInt8], from first: Int, typed: ArraySlice<UInt8>, limit: Int
    ) -> [Entry] {
        var result: [Entry] = []
        for index in first..<lineStarts.count {
            if result.count == limit { break }
            let start = lineStarts[index]
            guard line(index, hasPrefix: plain), bytes[start + plain.count] == Self.tab else { break }
            let end = bytes[start...].firstIndex(of: Self.newline) ?? bytes.endIndex
            let fields = bytes[start..<end].split(separator: Self.tab)
            guard fields.count == 4, Self.matches(fields[1], typed: typed), let score = Int(String(decoding: fields[3], as: UTF8.self))
            else { continue }
            result.append(
                Entry(
                    code: fields[1], text: String(decoding: fields[2], as: UTF8.self), score: score))
        }
        return result
    }

    private func line(_ index: Int, hasPrefix prefix: [UInt8]) -> Bool {
        bytes[lineStarts[index]...].starts(with: prefix)
    }

    /// 第一個字碼不小於 `plain` 的行。
    private func lowerBound(_ plain: [UInt8]) -> Int {
        var low = 0
        var high = lineStarts.count
        while low < high {
            let middle = (low + high) / 2
            // 欄位以 tab 結尾，比任何鍵都小，所以可以直接比較位元組。
            if bytes[lineStarts[middle]...].lexicographicallyPrecedes(plain) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }

    /// 完整字碼是否符合打的鍵：省略的聲調可以是任何一聲，打出來的必須一致。
    static func matches(_ code: ArraySlice<UInt8>, typed: ArraySlice<UInt8>) -> Bool {
        var typed = typed
        for key in code {
            if typed.first == key {
                typed.removeFirst()
            } else if !tones.contains(key) || typed.first.map(tones.contains) == true {
                return false
            }
        }
        return typed.isEmpty
    }
}
