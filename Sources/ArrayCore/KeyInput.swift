public struct Modifiers: OptionSet, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let control = Modifiers(rawValue: 1)
    public static let option = Modifiers(rawValue: 2)
    public static let shift = Modifiers(rawValue: 4)
    public static let command = Modifiers(rawValue: 8)
}

/// 與平台無關的按鍵事件。
public struct KeyInput {
    public enum Key: Equatable {
        case character(Character)
        case space, enter, backspace, escape
        case left, right, up, down, pageUp, pageDown
        case other
    }

    public var key: Key
    public var modifiers: Modifiers
    public var capsLock: Bool
    /// 主鍵盤數字列的數字；按住 Shift 時也有值。
    public var digit: Int?
    public var isKeypad: Bool

    public init(
        _ key: Key, modifiers: Modifiers = [], capsLock: Bool = false, digit: Int? = nil,
        isKeypad: Bool = false
    ) {
        self.key = key
        self.modifiers = modifiers
        self.capsLock = capsLock
        self.digit = digit
        self.isKeypad = isKeypad
    }
}
