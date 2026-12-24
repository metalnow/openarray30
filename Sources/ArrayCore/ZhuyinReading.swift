/// 一個音節的注音，採標準（大千）鍵盤。後打的同類符號會取代先打的。
public struct ZhuyinReading {
    private static let slotKeys = ["1qaz2wsxedcrfv5tgbyhn", "ujm", "8ik,9ol.0p;/-", "3467"]
    private static let slotOf: [Character: Int] = {
        var result: [Character: Int] = [:]
        for (slot, keys) in slotKeys.enumerated() {
            for key in keys { result[key] = slot }
        }
        return result
    }()
    private static let toneSlot = 3

    private var slots: [Character?] = [nil, nil, nil, nil]

    public init() {}

    public static func isZhuyinKey(_ key: Character) -> Bool { slotOf[key] != nil }
    public static func isToneKey(_ key: Character) -> Bool { slotOf[key] == toneSlot }

    /// 依聲母、介音、韻母、聲調排列的字碼。
    public var code: String { String(slots.compactMap { $0 }) }
    public var isEmpty: Bool { slots.allSatisfy { $0 == nil } }

    public mutating func insert(_ key: Character) {
        if let slot = Self.slotOf[key] { slots[slot] = key }
    }

    public mutating func removeLast() {
        if let last = slots.lastIndex(where: { $0 != nil }) { slots[last] = nil }
    }

    public mutating func removeTone() { slots[Self.toneSlot] = nil }
}
