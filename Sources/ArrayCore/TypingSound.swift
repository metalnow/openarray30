/// 打字音效，rawValue 是 Resources/Sounds 裡的檔名。
public enum TypingSound: String, CaseIterable {
    case paw1 = "paw_01"
    case paw2 = "paw_02"
    case paw3 = "paw_03"
    case paw4 = "paw_04"
    case space = "paw_space"
    case backspace = "paw_backspace"
    case enter = "meow_enter"
    case meow1 = "meow_short_01"
    case meow2 = "meow_short_02"
    case meow3 = "meow_short_03"
    case trill = "meow_trill"

    static let paws: [TypingSound] = [.paw1, .paw2, .paw3, .paw4]
    static let surprises: [TypingSound] = [.meow1, .meow2, .meow3, .trill]
}

/// 決定每個按鍵要播放什麼：肉球是主聲，每送出一段文字才喵一聲。
public struct TypingSoundPicker {
    static let surpriseInterval = 15...25

    private var lastPaw: TypingSound?
    private var charactersUntilSurprise = Int.random(in: Self.surpriseInterval)

    public init() {}

    public mutating func sounds(for input: KeyInput, result: KeyResult) -> [TypingSound] {
        // 快速鍵不算打字；系統提示音響起時也不再疊加。
        guard input.modifiers.isDisjoint(with: [.command, .control, .option]), !result.beep else {
            return []
        }
        charactersUntilSurprise -= result.commit.count

        var sounds: [TypingSound]
        switch input.key {
        case .character:
            let paw = TypingSound.paws.filter { $0 != lastPaw }.randomElement()!
            lastPaw = paw
            sounds = [paw]
        case .space: sounds = [.space]
        case .backspace: sounds = [.backspace]
        case .enter: return [.enter]  // 已經是喵聲，驚喜留到下一鍵。
        default: return []
        }
        if charactersUntilSurprise <= 0 {
            charactersUntilSurprise = Int.random(in: Self.surpriseInterval)
            sounds.append(TypingSound.surprises.randomElement()!)
        }
        return sounds
    }
}
