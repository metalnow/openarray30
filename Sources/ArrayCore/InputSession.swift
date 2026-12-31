public enum InputMode: String {
    case array
    case zhuyin

    public var displayName: String { self == .array ? "行列" : "注音" }
    public var toggled: InputMode { self == .array ? .zhuyin : .array }
}

public struct SessionOptions {
    public var associatesInArray = true
    public var associatesInZhuyin = true
    /// 注音模式中，在候選字旁及送字後顯示行列字根。
    public var showsRoots = true
    /// 行列模式中，從候選字或關聯詞選字後顯示字根。
    public var showsRootsInArray = true
    public var rootStyle = RootStyle.both
    /// 行列模式中，送出的字若有特別碼而沒用到，就提示。
    public var hintsSpecialCode = true
    /// 注音打完一個字後自動切回行列。
    public var returnsToArray = false
    /// 注音可連續輸入多個字，聲調可省略；關閉時為逐字輸入。
    public var continuousZhuyin = true
    /// 候選字橫列：左右鍵移動、上下鍵翻頁，與直列相反。
    public var horizontalCandidates = false

    public init() {}
}

public struct Candidate: Equatable {
    public var text: String
    public var annotation: String?
}

/// 候選字視窗要顯示的內容。`candidates` 只含目前這一頁。
public struct Panel: Equatable {
    public var header: String?
    public var candidates: [Candidate] = []
    public var keyLabels: [String] = []
    /// 沒有值代表目前沒有預選的字，例如行列輸入途中的簡碼提示。
    public var highlighted: Int?
    public var page = 0
    public var pageCount = 1

    public init(header: String? = nil) {
        self.header = header
    }
}

/// 處理一個按鍵後，外殼要做的事。
public struct KeyResult: Equatable {
    /// 為 false 時，按鍵交還給應用程式。
    public var handled = true
    public var commit = ""
    public var beep = false

    public init(handled: Bool = true, commit: String = "", beep: Bool = false) {
        self.handled = handled
        self.commit = commit
        self.beep = beep
    }
}

/// 一個輸入區的完整狀態機。
public final class InputSession {
    private enum Phase {
        case idle
        case composing
        case selecting
        case associating
    }

    private static let maximumArrayKeys = 4
    private static let maximumPhraseKeys = 60
    /// 候選字旁最多標註幾個字的字根，再長會太寬。
    private static let maximumAnnotatedLength = 4

    public private(set) var mode: InputMode
    public var options: SessionOptions

    private let data: LanguageData
    private var phase = Phase.idle
    private var arrayKeys = ""
    private var reading = ZhuyinReading()
    /// 注音連續輸入中的鍵，聲調也在內。
    private var phraseKeys = ""
    private var header: String?

    private var candidates: [String] = []
    /// 注音連續輸入時，每個候選用掉的鍵數。
    private var candidateKeyCounts: [Int] = []
    private var annotatesCandidates = false
    private var page = 0
    private var highlighted = 0

    public init(data: LanguageData, mode: InputMode, options: SessionOptions = SessionOptions()) {
        self.data = data
        self.mode = mode
        self.options = options
    }

    // MARK: 顯示狀態

    /// 尚未送出、要在應用程式裡加底線顯示的文字。
    public var markedText: String {
        switch phase {
        case .idle, .associating:
            return ""
        case .selecting:
            return candidates[selectedIndex]
                + data.zhuyin.displayName(of: remainingKeys(after: selectedIndex))
        case .composing:
            if isContinuous { return data.zhuyin.displayName(of: phraseKeys) }
            return mode == .array
                ? data.array.displayName(of: arrayKeys) : data.zhuyin.displayName(of: reading.code)
        }
    }

    /// 沒有東西可顯示時為 nil。
    public var panel: Panel? {
        guard !candidates.isEmpty || header != nil else { return nil }
        var panel = Panel(header: header)
        guard !candidates.isEmpty else { return panel }

        panel.candidates = pageCandidates.map { text in
            Candidate(
                text: text,
                annotation: annotatesCandidates && text.count <= Self.maximumAnnotatedLength
                    ? data.roots.annotation(for: text, style: options.rootStyle) : nil)
        }
        let labels = panel.candidates.indices.map { String(($0 + 1) % 10) }
        // 連續輸入途中數字鍵是注音，所以跟關聯詞一樣用 Shift 選字。
        let isPhrasePreview = isContinuous && phase == .composing
        panel.keyLabels =
            phase == .associating || isPhrasePreview ? labels.map { "⇧\($0)" } : labels
        panel.highlighted = phase == .selecting || isPhrasePreview ? highlighted : nil
        panel.page = page
        panel.pageCount = pageCount
        return panel
    }

    // MARK: 操作

    public func reset() {
        phase = .idle
        arrayKeys = ""
        reading = ZhuyinReading()
        phraseKeys = ""
        header = nil
        clearCandidates()
    }

    /// 切換模式會放棄輸入到一半的內容。
    public func switchMode(to newMode: InputMode) {
        reset()
        mode = newMode
        header = newMode.displayName
    }

    /// 以滑鼠選取目前頁的第 `index` 個候選字。
    public func selectCandidate(at index: Int) -> KeyResult {
        select(index)
    }

    public func handle(_ input: KeyInput) -> KeyResult {
        header = nil

        if !input.modifiers.isDisjoint(with: [.command, .control, .option]) {
            reset()
            return KeyResult(handled: false)
        }

        if phase == .associating {
            if let result = handleAssociation(input) { return result }
            reset()
        }
        if phase == .selecting {
            if let result = handleSelection(input) { return result }
            // 不是選字鍵：送出目前的字，並把這個鍵當成下一個字的開頭。
            let text = candidates[selectedIndex]
            _ = commit(text, chosen: false, remaining: remainingKeys(after: selectedIndex))
            var result: KeyResult
            if isContinuous {
                phase = .composing
                header = nil
                result = handlePhrase(input)
            } else {
                reset()
                result = handleIdle(input)
            }
            result.commit = text + result.commit
            return result
        }
        return phase == .composing ? handleComposing(input) : handleIdle(input)
    }

    // MARK: 各階段的按鍵

    private func handleAssociation(_ input: KeyInput) -> KeyResult? {
        switch input.key {
        case .pageUp: return movePage(-1)
        case .pageDown: return movePage(1)
        case .escape:
            reset()
            return KeyResult()
        default:
            guard input.modifiers.contains(.shift), let index = candidateIndex(of: input) else {
                return nil
            }
            return select(index)
        }
    }

    private func handleSelection(_ input: KeyInput) -> KeyResult? {
        switch input.key {
        case .escape:
            if isContinuous {
                phase = .composing
                updatePhrasePreview()
            } else {
                reset()
            }
            return KeyResult()
        case .backspace:
            phase = .composing
            if isContinuous {
                removeLastPhraseKey()
            } else if mode == .array {
                removeLastArrayKey()
            } else {
                reading.removeTone()
                clearCandidates()
            }
            return KeyResult()
        case .enter:
            return select(highlighted)
        case .space:
            return pageCount > 1 ? movePage(1) : select(highlighted)
        case .up, .left:
            let moves = (input.key == .left) == options.horizontalCandidates
            return moves ? moveHighlight(-1) : movePage(-1)
        case .down, .right:
            let moves = (input.key == .right) == options.horizontalCandidates
            return moves ? moveHighlight(1) : movePage(1)
        case .pageUp: return movePage(-1)
        case .pageDown: return movePage(1)
        case .other:
            return KeyResult(beep: true)
        case .character:
            guard input.modifiers.isEmpty, let index = candidateIndex(of: input) else { return nil }
            return select(index)
        }
    }

    private func handleIdle(_ input: KeyInput) -> KeyResult {
        // Caps Lock 開啟時等同英數模式。
        guard case .character(let raw) = input.key, !input.isKeypad, !input.capsLock else {
            return KeyResult(handled: false)
        }
        let isLetter = raw.isASCII && raw.isLetter
        // 跟 OpenVanilla 一樣，按住 Shift 可直接打小寫英文。
        if input.modifiers.contains(.shift), isLetter { return KeyResult(commit: raw.lowercased()) }

        switch mode {
        case .array:
            guard isArrayKey(raw) else { return KeyResult(handled: false) }
            phase = .composing
            arrayKeys = String(raw)
            updateArrayPreview()
            return KeyResult()

        case .zhuyin:
            if ZhuyinReading.isToneKey(raw) { return KeyResult(beep: true) }
            if ZhuyinReading.isZhuyinKey(raw) {
                phase = .composing
                if options.continuousZhuyin {
                    phraseKeys = String(raw)
                    updatePhrasePreview()
                } else {
                    reading.insert(raw)
                }
                return KeyResult()
            }
            if let mark = data.zhuyinPunctuation.lookup(String(raw)).first {
                return KeyResult(commit: mark)
            }
            return KeyResult(handled: false)
        }
    }

    private func handleComposing(_ input: KeyInput) -> KeyResult {
        if isContinuous { return handlePhrase(input) }
        switch input.key {
        case .escape:
            reset()
            return KeyResult()
        case .backspace:
            if mode == .array {
                removeLastArrayKey()
            } else {
                reading.removeLast()
                if reading.isEmpty { reset() }
            }
            return KeyResult()
        case .left, .pageUp: return movePage(-1)
        case .right, .pageDown: return movePage(1)
        case .up where options.horizontalCandidates: return movePage(-1)
        case .down where options.horizontalCandidates: return movePage(1)
        case .space:
            return mode == .array ? finishArray(table: data.array) : finishZhuyin()
        case .character(let raw):
            return mode == .array
                ? composeArray(raw, input: input) : composeZhuyin(raw, input: input)
        default:
            return KeyResult(beep: true)
        }
    }

    // MARK: 行列

    private var hasWildcard: Bool { arrayKeys.contains { $0 == "?" || $0 == "*" } }

    private func isArrayKey(_ key: Character) -> Bool {
        data.array.keyNames[key] != nil
    }

    /// `w` 與 `hg` 之後的數字是符號表的編號，不是選字鍵。
    private var isSymbolPrefix: Bool { arrayKeys == "w" || arrayKeys == "hg" }

    private func composeArray(_ raw: Character, input: KeyInput) -> KeyResult {
        let key = Character(raw.lowercased())

        if key == "'" { return finishArray(table: data.arrayPhrase) }
        if isSymbolPrefix, let digit = digit(of: input), input.modifiers.isEmpty {
            arrayKeys += String(digit)
            return finishArray(table: data.array)
        }
        if input.modifiers.isEmpty, let index = candidateIndex(of: input), !candidates.isEmpty {
            return select(index)
        }
        guard isArrayKey(key) else { return KeyResult(beep: true) }
        // 第五鍵只能是罕用字的 `i`。
        guard
            arrayKeys.count < Self.maximumArrayKeys
                || (arrayKeys.count == Self.maximumArrayKeys && key == "i")
        else { return KeyResult(beep: true) }
        arrayKeys.append(key)
        updateArrayPreview()
        return KeyResult()
    }

    /// 兩鍵以內提示簡碼，三鍵以上提示完整字碼。
    private func updateArrayPreview() {
        clearCandidates()
        guard !hasWildcard else { return }
        setCandidates(
            (arrayKeys.count <= 2 ? data.arrayShortCode : data.array).lookup(arrayKeys))
    }

    private func removeLastArrayKey() {
        arrayKeys.removeLast()
        if arrayKeys.isEmpty { reset() } else { updateArrayPreview() }
    }

    private func finishArray(table: CinTable) -> KeyResult {
        // 單獨的 ? 或 * 就是要打這個標點。
        if arrayKeys == "?" || arrayKeys == "*" {
            let mark = data.array.displayName(of: arrayKeys)
            reset()
            return KeyResult(commit: mark)
        }
        if hasWildcard, arrayKeys.allSatisfy({ $0 == "?" || $0 == "*" }) {
            reset()
            return KeyResult(beep: true)
        }
        let found =
            hasWildcard ? table.lookup(wildcard: arrayKeys) : table.lookup(arrayKeys)
        guard !found.isEmpty else {
            reset()
            header = table === data.arrayPhrase ? "無此詞彙" : "無此字"
            return KeyResult(beep: true)
        }
        return present(found, annotated: hasWildcard)
    }

    // MARK: 注音

    private func composeZhuyin(_ raw: Character, input: KeyInput) -> KeyResult {
        let key = Character(raw.lowercased())
        guard ZhuyinReading.isZhuyinKey(key), !input.isKeypad else { return KeyResult(beep: true) }
        reading.insert(key)
        return ZhuyinReading.isToneKey(key) ? finishZhuyin() : KeyResult()
    }

    private func finishZhuyin() -> KeyResult {
        let found = data.zhuyin.lookup(reading.code)
        guard !found.isEmpty else {
            reading.removeTone()
            header = "無此字"
            return KeyResult(beep: true)
        }
        return present(found, annotated: options.showsRoots)
    }

    // MARK: 注音連續輸入

    private var isContinuous: Bool { !phraseKeys.isEmpty }

    private func handlePhrase(_ input: KeyInput) -> KeyResult {
        switch input.key {
        case .escape:
            reset()
            return KeyResult()
        case .backspace:
            removeLastPhraseKey()
            return KeyResult()
        case .enter:
            return select(highlighted)
        case .space:
            guard !candidates.isEmpty else {
                header = "無此字"
                return KeyResult(beep: true)
            }
            if candidates.count == 1 { return select(0) }
            phase = .selecting
            return KeyResult()
        case .left, .right, .up, .down, .pageUp, .pageDown:
            guard !candidates.isEmpty else { return KeyResult(beep: true) }
            phase = .selecting
            return KeyResult()
        case .other:
            return KeyResult(beep: true)
        case .character(let raw):
            return composePhrase(raw, input: input)
        }
    }

    private func composePhrase(_ raw: Character, input: KeyInput) -> KeyResult {
        if input.modifiers.contains(.shift), let index = candidateIndex(of: input) {
            return select(index)
        }
        let key = Character(raw.lowercased())
        guard !input.isKeypad else { return KeyResult(beep: true) }

        if ZhuyinReading.isZhuyinKey(key) {
            if ZhuyinReading.isToneKey(key), let last = phraseKeys.last,
                ZhuyinReading.isToneKey(last)
            {
                phraseKeys.removeLast()
            }
            guard phraseKeys.count < Self.maximumPhraseKeys else { return KeyResult(beep: true) }
            phraseKeys.append(key)
            updatePhrasePreview()
            return KeyResult()
        }
        // 標點：全部都能轉換時，連同第一個候選一起送出。
        guard let mark = data.zhuyinPunctuation.lookup(String(raw)).first,
            let text = candidates.first, remainingKeys(after: 0).isEmpty
        else { return KeyResult(beep: true) }
        _ = commit(text, chosen: false)
        let explanation = header
        reset()
        header = explanation
        return KeyResult(commit: text + mark)
    }

    private func removeLastPhraseKey() {
        phraseKeys.removeLast()
        if phraseKeys.isEmpty { reset() } else { updatePhrasePreview() }
    }

    private func updatePhrasePreview() {
        let conversions = data.zhuyinPhrases.conversions(for: phraseKeys)
        setCandidates(conversions.map(\.text), annotated: options.showsRoots)
        candidateKeyCounts = conversions.map(\.keyCount)
    }

    private func remainingKeys(after index: Int) -> String {
        guard isContinuous, candidateKeyCounts.indices.contains(index) else { return "" }
        return String(phraseKeys.dropFirst(candidateKeyCounts[index]))
    }

    // MARK: 候選字

    private var pageSize: Int { mode == .array && phase != .associating ? 10 : 9 }
    private var pageCount: Int { max(1, (candidates.count + pageSize - 1) / pageSize) }
    private var selectedIndex: Int { page * pageSize + highlighted }
    private var pageCandidates: ArraySlice<String> {
        candidates.dropFirst(page * pageSize).prefix(pageSize)
    }

    private func setCandidates(_ list: [String], annotated: Bool = false) {
        candidates = list
        candidateKeyCounts = []
        annotatesCandidates = annotated
        page = 0
        highlighted = 0
    }

    private func clearCandidates() { setCandidates([]) }

    private func present(_ list: [String], annotated: Bool) -> KeyResult {
        phase = .selecting
        setCandidates(list, annotated: annotated)
        return list.count == 1 ? select(0, chosen: false) : KeyResult()
    }

    private func movePage(_ offset: Int) -> KeyResult {
        page = (page + offset + pageCount) % pageCount
        highlighted = 0
        return KeyResult()
    }

    private func moveHighlight(_ offset: Int) -> KeyResult {
        let index = (selectedIndex + offset + candidates.count) % candidates.count
        (page, highlighted) = index.quotientAndRemainder(dividingBy: pageSize)
        return KeyResult()
    }

    private func digit(of input: KeyInput) -> Int? {
        if let digit = input.digit { return digit }
        guard case .character(let raw) = input.key, raw.isASCII else { return nil }
        return raw.wholeNumberValue
    }

    /// 數字鍵對應的候選字位置：1–9 是前九個，0 是第十個。
    private func candidateIndex(of input: KeyInput) -> Int? {
        digit(of: input).map { ($0 + 9) % 10 }
    }

    /// - Parameter chosen: 是否由使用者從清單挑選；唯一的字自動送出時為 false。
    private func select(_ index: Int, chosen: Bool = true) -> KeyResult {
        let current = Array(pageCandidates)
        guard current.indices.contains(index), current[index] != ArrayRoots.emptySlot else {
            return KeyResult(beep: true)
        }
        return commit(
            current[index], chosen: chosen,
            remaining: remainingKeys(after: page * pageSize + index))
    }

    // MARK: 送字

    /// - Parameter remaining: 注音連續輸入中還沒轉換的鍵，會留著繼續選字。
    private func commit(_ text: String, chosen: Bool, remaining: String = "") -> KeyResult {
        let previousPhase = phase
        let explanation = explanation(for: text, chosen: chosen)
        let associates = mode == .array ? options.associatesInArray : options.associatesInZhuyin
        let annotated = mode == .zhuyin && options.showsRoots

        reset()
        header = explanation
        if !remaining.isEmpty {
            phraseKeys = remaining
            updatePhrasePreview()
            phase = candidates.isEmpty ? .composing : previousPhase
            return KeyResult(commit: text)
        }
        if associates, let last = text.last {
            let phrases = data.associatedPhrases.lookup(String(last))
            if !phrases.isEmpty {
                phase = .associating
                setCandidates(phrases, annotated: annotated)
            }
        }
        if mode == .zhuyin, options.returnsToArray { mode = .array }
        return KeyResult(commit: text)
    }

    private func explanation(for text: String, chosen: Bool) -> String? {
        switch mode {
        case .zhuyin:
            return options.showsRoots ? rootExplanation(for: text) : nil
        case .array:
            // 打完整字根送出的字不必提示；用選的才顯示。
            if chosen, options.showsRootsInArray, let roots = rootExplanation(for: text) {
                return roots
            }
            guard options.hintsSpecialCode, !arrayKeys.isEmpty,
                let special = data.roots.specialCode(of: text), special != arrayKeys
            else { return nil }
            return "\(text)　特別碼 \(data.roots.format(special, style: options.rootStyle))"
        }
    }

    private func rootExplanation(for text: String) -> String? {
        text.count == 1
            ? data.roots.explanation(for: text, style: options.rootStyle)
            : data.roots.phraseExplanation(for: text, style: options.rootStyle)
    }
}
