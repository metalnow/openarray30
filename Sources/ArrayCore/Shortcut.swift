import Foundation

/// 可自訂的快速鍵：組合鍵（⌥Z），或單獨按一下某個修飾鍵（右 Shift）。
public enum Shortcut: Equatable {
    case combination(keyCode: UInt16, modifiers: Modifiers)
    case modifierTap(ModifierKey)

    public static let `default` = Shortcut.combination(keyCode: 6, modifiers: .option)

    /// 不能單獨或只配 Shift 使用的組合會擋到正常打字；⌘ 則多半到不了輸入法。
    public var isUsable: Bool {
        guard case .combination(let keyCode, let modifiers) = self else { return true }
        if modifiers.contains(.command) { return false }
        if !modifiers.isDisjoint(with: [.control, .option]) { return true }
        if KeyNames.functionKeys[keyCode] != nil { return true }
        return keyCode == KeyNames.space && modifiers == .shift
    }

    public var displayName: String {
        switch self {
        case .combination(let keyCode, let modifiers):
            var text = ""
            if modifiers.contains(.control) { text += "⌃" }
            if modifiers.contains(.option) { text += "⌥" }
            if modifiers.contains(.shift) { text += "⇧" }
            if modifiers.contains(.command) { text += "⌘" }
            return text + KeyNames.name(of: keyCode)
        case .modifierTap(let key):
            return "單按\(key.displayName)"
        }
    }
}

/// 存進偏好設定用的文字格式：`key:6:2`、`tap:60`。
extension Shortcut: RawRepresentable {
    public init?(rawValue: String) {
        let parts = rawValue.split(separator: ":")
        if parts.count == 3, parts[0] == "key", let code = UInt16(parts[1]),
            let flags = Int(parts[2])
        {
            self = .combination(keyCode: code, modifiers: Modifiers(rawValue: flags))
        } else if parts.count == 2, parts[0] == "tap", let code = UInt16(parts[1]),
            let key = ModifierKey(rawValue: code)
        {
            self = .modifierTap(key)
        } else {
            return nil
        }
    }

    public var rawValue: String {
        switch self {
        case .combination(let keyCode, let modifiers): return "key:\(keyCode):\(modifiers.rawValue)"
        case .modifierTap(let key): return "tap:\(key.rawValue)"
        }
    }
}

/// 修飾鍵，rawValue 是 macOS 的 virtual key code。
public enum ModifierKey: UInt16, CaseIterable {
    case leftShift = 56
    case rightShift = 60
    case leftControl = 59
    case rightControl = 62
    case leftOption = 58
    case rightOption = 61

    public var modifier: Modifiers {
        switch self {
        case .leftShift, .rightShift: return .shift
        case .leftControl, .rightControl: return .control
        case .leftOption, .rightOption: return .option
        }
    }

    public var displayName: String {
        switch self {
        case .leftShift: return "左 Shift"
        case .rightShift: return "右 Shift"
        case .leftControl: return "左 Control"
        case .rightControl: return "右 Control"
        case .leftOption: return "左 Option"
        case .rightOption: return "右 Option"
        }
    }
}

/// 判斷修飾鍵是否被「單獨按一下」：按下到放開之間沒有其他按鍵，而且時間夠短。
public struct ModifierTapDetector {
    public static let maximumDuration: TimeInterval = 0.4
    private var pending: (key: ModifierKey, time: TimeInterval)?

    public init() {}

    /// 任何一般按鍵都會讓這次單按失效。
    public mutating func cancel() { pending = nil }

    /// - Parameter modifiers: 事件發生後仍按著的修飾鍵。
    /// - Returns: 完成單按時傳回該鍵。
    public mutating func modifiersChanged(
        keyCode: UInt16, modifiers: Modifiers, time: TimeInterval
    ) -> ModifierKey? {
        guard let key = ModifierKey(rawValue: keyCode) else {
            pending = nil
            return nil
        }
        if modifiers == key.modifier, pending == nil {
            pending = (key, time)
            return nil
        }
        defer { pending = nil }
        guard modifiers.isEmpty, let pending, pending.key == key,
            time - pending.time <= Self.maximumDuration
        else { return nil }
        return key
    }
}

/// macOS virtual key code 的顯示名稱。
public enum KeyNames {
    static let space: UInt16 = 49

    static let functionKeys: [UInt16: String] = [
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15",
        106: "F16", 64: "F17", 79: "F18", 80: "F19", 90: "F20",
    ]

    private static let others: [UInt16: String] = [
        0: "A", 11: "B", 8: "C", 2: "D", 14: "E", 3: "F", 5: "G", 4: "H", 34: "I", 38: "J",
        40: "K", 37: "L", 46: "M", 45: "N", 31: "O", 35: "P", 12: "Q", 15: "R", 1: "S",
        17: "T", 32: "U", 9: "V", 13: "W", 7: "X", 16: "Y", 6: "Z",
        29: "0", 18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9",
        27: "-", 24: "=", 33: "[", 30: "]", 42: "\\", 41: ";", 39: "'", 43: ",", 47: ".",
        44: "/", 50: "`", 49: "空白鍵", 36: "↩", 48: "⇥", 51: "⌫", 53: "⎋", 117: "⌦",
        123: "←", 124: "→", 125: "↓", 126: "↑", 115: "Home", 119: "End", 116: "PageUp",
        121: "PageDown",
    ]

    public static func name(of keyCode: UInt16) -> String {
        functionKeys[keyCode] ?? others[keyCode] ?? "鍵 \(keyCode)"
    }
}
