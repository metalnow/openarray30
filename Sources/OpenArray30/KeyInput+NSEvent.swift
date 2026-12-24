import AppKit
import ArrayCore

extension Modifiers {
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.control) { insert(.control) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.command) { insert(.command) }
    }
}

extension KeyInput {
    private static let keys: [UInt16: Key] = [
        49: .space, 36: .enter, 76: .enter, 51: .backspace, 53: .escape,
        123: .left, 124: .right, 125: .down, 126: .up, 116: .pageUp, 121: .pageDown,
    ]
    private static let digits: [UInt16: Int] = [
        18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9, 29: 0,
    ]
    private static let keypad: Set<UInt16> = [
        65, 67, 69, 75, 78, 81, 82, 83, 84, 85, 86, 87, 88, 89, 91, 92,
    ]

    init(_ event: NSEvent) {
        let key: Key
        if let named = Self.keys[event.keyCode] {
            key = named
        } else if let char = event.characters?.first, let ascii = char.asciiValue,
            (0x21...0x7E).contains(ascii)
        {
            key = .character(char)
        } else {
            key = .other
        }
        self.init(
            key,
            modifiers: Modifiers(event.modifierFlags),
            capsLock: event.modifierFlags.contains(.capsLock),
            digit: Self.digits[event.keyCode],
            isKeypad: Self.keypad.contains(event.keyCode))
    }
}
