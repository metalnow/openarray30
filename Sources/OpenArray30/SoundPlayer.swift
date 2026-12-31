import AVFoundation
import ArrayCore

/// 播放打字音效。第一次使用時才載入，關閉音效就不佔資源。
final class SoundPlayer {
    static let shared = SoundPlayer()

    private var picker = TypingSoundPicker()
    private lazy var players: [TypingSound: AVAudioPlayer] = {
        do {
            return try Self.loadAll()
        } catch {
            NSLog("OpenArray30: cannot load typing sounds: \(error)")
            return [:]
        }
    }()

    static func loadAll() throws -> [TypingSound: AVAudioPlayer] {
        var players: [TypingSound: AVAudioPlayer] = [:]
        for sound in TypingSound.allCases {
            guard
                let url = Bundle.main.url(
                    forResource: sound.rawValue, withExtension: "wav", subdirectory: "Sounds")
            else { throw CocoaError(.fileNoSuchFile) }
            players[sound] = try AVAudioPlayer(contentsOf: url)
        }
        return players
    }

    func keyPressed(_ input: KeyInput, result: KeyResult) {
        guard Preferences.typingSounds else { return }
        picker.sounds(for: input, result: result).forEach(play)
    }

    func play(_ sound: TypingSound) {
        guard let player = players[sound] else { return }
        player.volume = Float(Preferences.soundVolume)
        player.currentTime = 0
        player.play()
    }
}
