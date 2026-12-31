import XCTest

@testable import ArrayCore

final class InputSessionTests: XCTestCase {
    static let data: LanguageData = {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try! LanguageData(directory: root.appendingPathComponent("DataTables"))
    }()

    private func session(_ mode: InputMode, _ configure: (inout SessionOptions) -> Void = { _ in })
        -> InputSession
    {
        var options = SessionOptions()
        options.continuousZhuyin = false
        configure(&options)
        return InputSession(data: Self.data, mode: mode, options: options)
    }

    /// 逐鍵輸入；空白字元代表空白鍵。傳回送出的文字。
    @discardableResult
    private func type(_ keys: String, into session: InputSession) -> String {
        keys.map { char in
            session.handle(KeyInput(char == " " ? .space : .character(char))).commit
        }.joined()
    }

    private func shiftDigit(_ digit: Int) -> KeyInput {
        KeyInput(.character(Array(")!@#$%^&*(")[digit]), modifiers: .shift, digit: digit)
    }

    // MARK: 行列

    func testArraySingleMatchCommitsOnSpace() {
        let s = session(.array)
        XCTAssertEqual(type("lplh", into: s), "")
        XCTAssertEqual(s.markedText, "9-0⇡9-6-")
        XCTAssertEqual(type(" ", into: s), "的")
        XCTAssertEqual(s.markedText, "")
    }

    func testArrayShortCodeSelectedByDigit() {
        let s = session(.array)
        type("c/", into: s)
        let index = s.panel!.candidates.firstIndex { $0.text == "溫" }!
        XCTAssertEqual(type(String((index + 1) % 10), into: s), "溫")
    }

    func testArrayEmptyShortCodeSlotCannotBeSelected() {
        let s = session(.array)
        type("cp", into: s)
        let result = s.handle(KeyInput(.character("5")))
        XCTAssertTrue(result.beep)
        XCTAssertEqual(result.commit, "")
        XCTAssertEqual(s.markedText, "3⇣0⇡")
    }

    func testArraySymbolTable() {
        let s = session(.array)
        type("w0", into: s)
        XCTAssertEqual(s.markedText, "ㄅ")
        XCTAssertEqual(type("3", into: s), "ㄇ")
    }

    func testArrayPhrase() {
        XCTAssertEqual(type(",,,'", into: session(.array)), "米糕")
    }

    func testArrayWildcardShowsRoots() {
        let s = session(.array)
        type("lp?h ", into: s)
        XCTAssertTrue(s.panel!.candidates.contains { $0.text == "的" && $0.annotation != nil })
    }

    func testArrayLoneQuestionMarkIsPunctuation() {
        XCTAssertEqual(type("? ", into: session(.array)), "？")
    }

    func testArrayNoMatch() {
        let s = session(.array)
        type("zzz/", into: s)
        let result = s.handle(KeyInput(.space))
        XCTAssertTrue(result.beep)
        XCTAssertEqual(s.panel?.header, "無此字")
        XCTAssertEqual(s.markedText, "")
    }

    func testArraySpecialCodeHint() {
        let s = session(.array) {
            $0.associatesInArray = false
            $0.showsRootsInArray = false
        }
        XCTAssertEqual(type("cpu  ", into: s), "溫")
        XCTAssertEqual(s.panel?.header, "溫　特別碼 7⇡3⇣ UC")
        XCTAssertEqual(type("uc ", into: s), "溫")
        XCTAssertNil(s.panel)
    }

    func testArrayShowsRootsAfterChoosingCandidate() {
        let s = session(.array)
        XCTAssertEqual(type("c/7", into: s), "溫")
        XCTAssertTrue(s.panel!.header!.hasPrefix("溫　3⇣0⇡7⇡ CPU"))
        // 打完整字根自動送出時不顯示。
        XCTAssertEqual(type("lplh ", into: s), "的")
        XCTAssertNil(s.panel?.header)
    }

    func testArrayShowsRootsAfterChoosingAssociatedPhrase() {
        let s = session(.array)
        type("lplh ", into: s)
        let phrase = s.handle(shiftDigit(1)).commit
        XCTAssertFalse(phrase.isEmpty)
        XCTAssertTrue(s.panel!.header!.hasPrefix("\(phrase)　"))
    }

    func testArrayRootsAfterChoosingCanBeHidden() {
        let s = session(.array) {
            $0.showsRootsInArray = false
            $0.hintsSpecialCode = false
            $0.associatesInArray = false
        }
        XCTAssertEqual(type("c/7", into: s), "溫")
        XCTAssertNil(s.panel)
    }

    func testArrayBackspace() {
        let s = session(.array)
        type("cp", into: s)
        _ = s.handle(KeyInput(.backspace))
        XCTAssertEqual(s.markedText, "3⇣")
        _ = s.handle(KeyInput(.backspace))
        XCTAssertNil(s.panel)
        XCTAssertFalse(s.handle(KeyInput(.backspace)).handled)
    }

    func testNextKeyCommitsHighlightedCandidate() {
        let s = session(.array)
        type("w0", into: s)
        XCTAssertEqual(type("l", into: s), "ㄅ")
        XCTAssertEqual(s.markedText, "9-")
    }

    // MARK: 注音

    func testZhuyinShowsRootsBesideCandidates() {
        let s = session(.zhuyin)
        type("jp", into: s)
        XCTAssertEqual(s.markedText, "ㄨㄣ")
        type(" ", into: s)
        XCTAssertEqual(s.panel?.candidates.first { $0.text == "溫" }?.annotation, "3⇣0⇡7⇡ CPU")
    }

    func testZhuyinExplainsRootsAfterCommit() {
        let s = session(.zhuyin)
        type("jp ", into: s)
        let index = s.panel!.candidates.firstIndex { $0.text == "溫" }!
        XCTAssertEqual(type(String(index + 1), into: s), "溫")
        let header = s.panel!.header!
        XCTAssertTrue(header.hasPrefix("溫　3⇣0⇡7⇡ CPU"), header)
        XCTAssertTrue(header.contains("簡碼 3⇣0⇣ C/+"), header)
        XCTAssertTrue(header.contains("特別碼 7⇡3⇣ UC"), header)
        XCTAssertTrue(s.panel!.candidates.contains { $0.text == "度" && $0.annotation != nil })
    }

    func testZhuyinRootsCanBeHidden() {
        let s = session(.zhuyin) { $0.showsRoots = false }
        type("jp ", into: s)
        XCTAssertNil(s.panel?.candidates.first?.annotation)
        type("1", into: s)
        XCTAssertNil(s.panel?.header)
    }

    func testZhuyinKeyOrderDoesNotMatter() {
        let s = session(.zhuyin)
        type("/j5 ", into: s)
        XCTAssertEqual(s.markedText, "中")
    }

    func testZhuyinBackspaceReturnsToReading() {
        let s = session(.zhuyin)
        type("j4", into: s)
        XCTAssertEqual(s.markedText, "勿")
        _ = s.handle(KeyInput(.backspace))
        XCTAssertEqual(s.markedText, "ㄨ")
        type("3", into: s)
        XCTAssertEqual(s.markedText, "五")
    }

    func testZhuyinNoMatchKeepsReading() {
        let s = session(.zhuyin)
        XCTAssertTrue(s.handle(KeyInput(.character("3"))).beep)
        type("1j,", into: s)
        XCTAssertTrue(s.handle(KeyInput(.character("4"))).beep)
        XCTAssertEqual(s.markedText, "ㄅㄨㄝ")
    }

    func testZhuyinPunctuation() {
        let s = session(.zhuyin)
        XCTAssertEqual(s.handle(KeyInput(.character("<"), modifiers: .shift)).commit, "，")
        XCTAssertEqual(type("[", into: s), "「")
    }

    func testZhuyinPagingAndArrows() {
        let s = session(.zhuyin)
        type("u4", into: s)
        let first = s.panel!.candidates
        XCTAssertEqual(first.count, 9)
        type(" ", into: s)
        XCTAssertEqual(s.panel?.page, 1)
        _ = s.handle(KeyInput(.up))
        XCTAssertEqual(s.panel?.page, 0)
        XCTAssertEqual(s.panel?.highlighted, 8)
        XCTAssertEqual(s.handle(KeyInput(.enter)).commit, first[8].text)
    }

    func testHorizontalCandidatesSwapArrowKeys() {
        let s = session(.zhuyin) { $0.horizontalCandidates = true }
        type("u4", into: s)
        _ = s.handle(KeyInput(.right))
        XCTAssertEqual(s.panel?.highlighted, 1)
        _ = s.handle(KeyInput(.left))
        XCTAssertEqual(s.panel?.highlighted, 0)
        _ = s.handle(KeyInput(.down))
        XCTAssertEqual(s.panel?.page, 1)
        _ = s.handle(KeyInput(.up))
        XCTAssertEqual(s.panel?.page, 0)
    }

    func testVerticalArrowKeys() {
        let s = session(.zhuyin)
        type("u4", into: s)
        _ = s.handle(KeyInput(.down))
        XCTAssertEqual(s.panel?.highlighted, 1)
        _ = s.handle(KeyInput(.right))
        XCTAssertEqual(s.panel?.page, 1)
    }

    func testReturnsToArrayAfterOneCharacter() {
        let s = session(.zhuyin) { $0.returnsToArray = true }
        type("jp 1", into: s)
        XCTAssertEqual(s.mode, .array)
        XCTAssertNotNil(s.panel?.header)
        type("cpu", into: s)
        XCTAssertEqual(s.markedText, "3⇣0⇡7⇡")
    }

    // MARK: 注音連續輸入

    private func continuousSession() -> InputSession {
        session(.zhuyin) { $0.continuousZhuyin = true }
    }

    private func texts(_ s: InputSession) -> [String] { s.panel?.candidates.map(\.text) ?? [] }

    func testContinuousTonelessPhrase() {
        let s = continuousSession()
        type("28vul", into: s)
        XCTAssertEqual(s.markedText, "ㄉㄚㄒㄧㄠ")
        XCTAssertTrue(texts(s).contains("大小"), "\(texts(s))")
        XCTAssertEqual(s.panel?.keyLabels.first, "⇧1")
        XCTAssertNotNil(s.panel?.candidates.first?.annotation)
        let index = texts(s).firstIndex(of: "大小")!
        XCTAssertEqual(s.handle(shiftDigit(index + 1)).commit, "大小")
        XCTAssertTrue(s.panel!.header!.hasPrefix("大小　"))
        XCTAssertEqual(s.markedText, "")
    }

    func testContinuousTonesNarrowCandidates() {
        let s = continuousSession()
        type("284vul3", into: s)
        XCTAssertEqual(texts(s).first, "大小")
    }

    func testContinuousSentence() {
        for keys in ["ji3ap6rupwu0", "jiaprupwu0"] {
            let s = continuousSession()
            type(keys, into: s)
            XCTAssertEqual(texts(s).first, "我們今天", keys)
            XCTAssertEqual(s.handle(KeyInput(.enter)).commit, "我們今天")
        }
    }

    func testContinuousPartialSelectionKeepsRest() {
        let s = continuousSession()
        type("284vul3 ", into: s)
        let index = texts(s).firstIndex(of: "大")!
        XCTAssertEqual(type(String(index + 1), into: s), "大")
        XCTAssertEqual(s.panel?.header?.hasPrefix("大　"), true)
        XCTAssertEqual(s.markedText, "小")
        XCTAssertEqual(type("1", into: s), "小")
        XCTAssertEqual(s.markedText, "")
    }

    func testContinuousAmbiguousSyllable() {
        let s = continuousSession()
        type("vu0", into: s)
        XCTAssertEqual(texts(s).first, "先")
        XCTAssertTrue(texts(s).prefix(4).contains("西安"), "\(texts(s))")
    }

    func testContinuousSingleSyllablePrefersFirstTone() {
        let s = continuousSession()
        type("jp", into: s)
        XCTAssertEqual(texts(s).first, "溫")
        XCTAssertTrue(texts(s).contains("問"))
        type("4", into: s)
        XCTAssertEqual(texts(s).first, "問")
    }

    func testContinuousTypingWhileSelecting() {
        let s = continuousSession()
        type("284vul3 ", into: s)
        XCTAssertEqual(type("j", into: s), "大小")
        XCTAssertEqual(s.markedText, "ㄨ")
    }

    func testContinuousEditing() {
        let s = continuousSession()
        type("28vul ", into: s)
        _ = s.handle(KeyInput(.escape))
        XCTAssertEqual(s.markedText, "ㄉㄚㄒㄧㄠ")
        type(" ", into: s)
        _ = s.handle(KeyInput(.backspace))
        XCTAssertEqual(s.markedText, "ㄉㄚㄒㄧ")
        type("34", into: s)
        XCTAssertEqual(s.markedText, "ㄉㄚㄒㄧˋ")
        _ = s.handle(KeyInput(.escape))
        XCTAssertNil(s.panel)
    }

    func testContinuousPunctuationCommitsText() {
        let s = continuousSession()
        type("284vul3", into: s)
        XCTAssertEqual(s.handle(KeyInput(.character("<"), modifiers: .shift)).commit, "大小，")
        XCTAssertEqual(s.markedText, "")
    }

    func testContinuousNoMatch() {
        let s = continuousSession()
        type("ppp", into: s)
        XCTAssertFalse(s.markedText.isEmpty)
        for key in [KeyInput.Key.enter, .space] where s.panel?.candidates.isEmpty ?? true {
            XCTAssertTrue(s.handle(KeyInput(key)).beep)
        }
    }

    func testContinuousReturnsToArrayOnlyAfterEverythingIsConverted() {
        let s = continuousSession()
        s.options.returnsToArray = true
        type("284vul3 ", into: s)
        type(String(texts(s).firstIndex(of: "大")! + 1), into: s)
        XCTAssertEqual(s.mode, .zhuyin)
        type("1", into: s)
        XCTAssertEqual(s.mode, .array)
    }

    func testPhraseToneMatching() {
        func matches(_ code: String, _ typed: String) -> Bool {
            PhraseDictionary.matches(Array(code.utf8)[...], typed: Array(typed.utf8)[...])
        }
        XCTAssertTrue(matches("284vul3", "28vul"))
        XCTAssertTrue(matches("284vul3", "284vul"))
        XCTAssertTrue(matches("284vul3", "28vul3"))
        XCTAssertFalse(matches("284vul3", "283vul3"))
        XCTAssertFalse(matches("jp", "jp4"))
        XCTAssertFalse(matches("284vul3", "284"))
    }

    /// 最長的輸入每按一鍵也要夠快（debug 版放寬）。
    func testContinuousConversionSpeed() {
        let keys = String(String(repeating: "jiaprupwu0", count: 7).prefix(60))
        let start = Date()
        _ = Self.data.zhuyinPhrases.conversions(for: keys)
        let elapsed = Date().timeIntervalSince(start)
        print("conversion of 60 keys: \(elapsed)s")
        XCTAssertLessThan(elapsed, 1)
    }

    // MARK: 關聯詞

    func testAssociatedPhraseContinues() {
        let s = session(.array)
        type("lplh ", into: s)
        XCTAssertEqual(s.panel?.keyLabels.first, "⇧1")
        let phrase = s.panel!.candidates[0].text
        XCTAssertEqual(s.handle(shiftDigit(1)).commit, phrase)
    }

    func testPlainKeysDismissAssociation() {
        let s = session(.array)
        type("lplh ", into: s)
        XCTAssertFalse(s.handle(KeyInput(.character("1"), digit: 1)).handled)
        XCTAssertNil(s.panel)
        type("lplh ", into: s)
        XCTAssertFalse(s.handle(KeyInput(.enter)).handled)
        type("lplh ", into: s)
        XCTAssertTrue(s.handle(KeyInput(.escape)).handled)
        XCTAssertNil(s.panel)
    }

    func testAssociationCanBeDisabledPerMode() {
        let s = session(.array) { $0.associatesInArray = false }
        type("lplh ", into: s)
        XCTAssertNil(s.panel)
    }

    // MARK: 其他

    func testSwitchModeDiscardsComposition() {
        let s = session(.array)
        type("cp", into: s)
        s.switchMode(to: .zhuyin)
        XCTAssertEqual(s.markedText, "")
        XCTAssertEqual(s.panel?.header, "注音")
        type("jp", into: s)
        XCTAssertEqual(s.markedText, "ㄨㄣ")
    }

    func testIdlePassThrough() {
        for mode in [InputMode.array, .zhuyin] {
            let s = session(mode)
            for key in [KeyInput.Key.space, .enter, .left, .other] {
                XCTAssertFalse(s.handle(KeyInput(key)).handled)
            }
            XCTAssertFalse(s.handle(KeyInput(.character("c"), modifiers: .control)).handled)
            XCTAssertFalse(s.handle(KeyInput(.character("A"), capsLock: true)).handled)
            XCTAssertFalse(s.handle(KeyInput(.character(","), capsLock: true)).handled)
            XCTAssertFalse(s.handle(KeyInput(.character("1"), digit: nil, isKeypad: true)).handled)
            XCTAssertEqual(s.handle(KeyInput(.character("A"), modifiers: .shift)).commit, "a")
        }
    }

    func testEveryCommonZhuyinCharacterHasRoots() {
        let roots = Self.data.roots
        let missing = Set(
            Self.data.zhuyin.codes.flatMap { Self.data.zhuyin.lookup($0).prefix(5) }
                .filter { roots.fullCodes(of: $0).isEmpty })
        XCTAssertLessThan(missing.count, 10, "\(missing)")
    }

    /// 隨機亂打不應當掉，而且每一步的顯示狀態都要合理。
    func testRandomKeysNeverBreakInvariants() {
        for continuous in [false, true] {
            pressRandomKeys(session(.array) { $0.continuousZhuyin = continuous })
        }
    }

    private func pressRandomKeys(_ s: InputSession) {
        var random = SystemRandomNumberGenerator()
        let keys = Array("abcdefghijklmnopqrstuvwxyz,./;1234567890-'?*[")
        let special: [KeyInput.Key] = [
            .space, .space, .enter, .backspace, .escape, .left, .right, .up, .down, .pageUp,
            .pageDown, .other,
        ]
        for step in 0..<10_000 {
            if step % 97 == 0 { s.switchMode(to: s.mode.toggled) }
            let roll = Int.random(in: 0..<10, using: &random)
            let input: KeyInput
            if roll < 7 {
                input = KeyInput(.character(keys.randomElement(using: &random)!))
            } else if roll < 9 {
                input = KeyInput(special.randomElement(using: &random)!)
            } else {
                input = shiftDigit(Int.random(in: 0...9, using: &random))
            }
            let result = s.handle(input)
            XCTAssertFalse(result.commit.contains("⎔"))
            XCTAssertFalse(s.markedText.contains("⎔"))
            if let panel = s.panel {
                XCTAssertEqual(panel.candidates.count, panel.keyLabels.count)
                XCTAssertLessThan(panel.page, panel.pageCount)
                if let index = panel.highlighted {
                    XCTAssertTrue(panel.candidates.indices.contains(index))
                }
            }
        }
    }
}
