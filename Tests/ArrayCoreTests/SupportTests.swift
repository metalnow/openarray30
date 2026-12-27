import XCTest

@testable import ArrayCore

final class SupportTests: XCTestCase {
    func testCinParsing() {
        let source = """
            %ename test
            %keyname begin
            a 1-
            %keyname end
            # comment
            %chardef begin
            # Begin of section
            a\t甲
            a 乙
            #\t＃
            bb  丙
            %chardef end
            """
        let table = CinTable(data: Data(source.utf8))
        XCTAssertEqual(table.keyNames, ["a": "1-"])
        XCTAssertEqual(table.codes, ["a", "#", "bb"])
        XCTAssertEqual(table.lookup("a"), ["甲", "乙"])
        XCTAssertEqual(table.lookup("bb"), ["丙"])
    }

    func testWildcard() {
        func matches(_ text: String, _ pattern: String) -> Bool {
            CinTable.matches(Array(text.utf8), Array(pattern.utf8))
        }
        XCTAssertTrue(matches("cpu", "c?u"))
        XCTAssertTrue(matches("cpu", "*u"))
        XCTAssertTrue(matches("cu", "c*u"))
        XCTAssertFalse(matches("cu", "c?u"))
        XCTAssertFalse(matches("cpux", "c*u"))
    }

    func testFlowLayoutWraps() {
        let flow = FlowLayout.arrange(widths: [40, 50, 30, 200, 10], maximumWidth: 100)
        XCTAssertEqual(flow.positions.map(\.x), [0, 40, 0, 0, 0])
        XCTAssertEqual(flow.positions.map(\.line), [0, 0, 1, 2, 3])
        XCTAssertEqual(flow.width, 200)
    }

    func testShortcutRoundTrip() {
        let shortcuts: [Shortcut] = [
            .default, .modifierTap(.rightShift),
            .combination(keyCode: 49, modifiers: [.control, .shift]),
        ]
        for shortcut in shortcuts {
            XCTAssertEqual(Shortcut(rawValue: shortcut.rawValue), shortcut)
        }
        XCTAssertNil(Shortcut(rawValue: "garbage"))
        XCTAssertNil(Shortcut(rawValue: "tap:1"))
        XCTAssertEqual(Shortcut.default.displayName, "⌥Z")
    }

    func testShortcutUsability() {
        XCTAssertFalse(Shortcut.combination(keyCode: 6, modifiers: []).isUsable)
        XCTAssertFalse(Shortcut.combination(keyCode: 6, modifiers: .shift).isUsable)
        XCTAssertFalse(Shortcut.combination(keyCode: 6, modifiers: [.command, .option]).isUsable)
        XCTAssertTrue(Shortcut.combination(keyCode: 49, modifiers: .shift).isUsable)
        XCTAssertTrue(Shortcut.combination(keyCode: 122, modifiers: []).isUsable)
    }

    func testModifierTap() {
        var detector = ModifierTapDetector()
        XCTAssertNil(detector.modifiersChanged(keyCode: 60, modifiers: .shift, time: 0))
        XCTAssertEqual(
            detector.modifiersChanged(keyCode: 60, modifiers: [], time: 0.1), .rightShift)

        // 按著時打了別的鍵
        _ = detector.modifiersChanged(keyCode: 60, modifiers: .shift, time: 1)
        detector.cancel()
        XCTAssertNil(detector.modifiersChanged(keyCode: 60, modifiers: [], time: 1.1))

        // 按太久
        _ = detector.modifiersChanged(keyCode: 60, modifiers: .shift, time: 2)
        XCTAssertNil(detector.modifiersChanged(keyCode: 60, modifiers: [], time: 3))

        // 同時按兩個修飾鍵
        _ = detector.modifiersChanged(keyCode: 60, modifiers: .shift, time: 4)
        _ = detector.modifiersChanged(keyCode: 59, modifiers: [.shift, .control], time: 4.1)
        _ = detector.modifiersChanged(keyCode: 59, modifiers: .shift, time: 4.2)
        XCTAssertNil(detector.modifiersChanged(keyCode: 60, modifiers: [], time: 4.3))
    }
}
