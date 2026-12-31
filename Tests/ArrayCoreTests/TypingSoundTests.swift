import XCTest

@testable import ArrayCore

final class TypingSoundTests: XCTestCase {
    private let letter = KeyInput(.character("a"))

    func testSpecialKeys() {
        var picker = TypingSoundPicker()
        XCTAssertEqual(picker.sounds(for: KeyInput(.space), result: KeyResult()), [.space])
        XCTAssertEqual(picker.sounds(for: KeyInput(.backspace), result: KeyResult()), [.backspace])
        XCTAssertEqual(picker.sounds(for: KeyInput(.enter), result: KeyResult()), [.enter])
        XCTAssertEqual(picker.sounds(for: KeyInput(.left), result: KeyResult()), [])
    }

    func testSilentForShortcutsAndBeeps() {
        var picker = TypingSoundPicker()
        let copy = KeyInput(.character("c"), modifiers: .command)
        XCTAssertEqual(picker.sounds(for: copy, result: KeyResult(handled: false)), [])
        XCTAssertEqual(picker.sounds(for: letter, result: KeyResult(beep: true)), [])
    }

    func testPawsNeverRepeatImmediately() {
        var picker = TypingSoundPicker()
        var last: [TypingSound] = []
        for _ in 0..<200 {
            let sounds = picker.sounds(for: letter, result: KeyResult())
            XCTAssertEqual(sounds.count, 1)
            XCTAssertNotEqual(sounds, last)
            last = sounds
        }
    }

    func testSurpriseEveryFifteenToTwentyFiveCharacters() {
        var picker = TypingSoundPicker()
        var gap = 0
        var surprises = 0
        for _ in 0..<500 {
            gap += 1
            if picker.sounds(for: letter, result: KeyResult(commit: "字")).count == 2 {
                XCTAssertTrue(TypingSoundPicker.surpriseInterval.contains(gap), "\(gap)")
                gap = 0
                surprises += 1
            }
        }
        XCTAssertGreaterThanOrEqual(surprises, 20)
    }

    func testEnterPostponesSurprise() {
        var picker = TypingSoundPicker()
        let long = KeyResult(commit: String(repeating: "字", count: 30))
        XCTAssertEqual(picker.sounds(for: KeyInput(.enter), result: long), [.enter])
        XCTAssertEqual(picker.sounds(for: letter, result: KeyResult()).count, 2)
    }
}
