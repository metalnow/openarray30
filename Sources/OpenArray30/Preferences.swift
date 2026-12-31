import ArrayCore
import Foundation

/// 偏好設定的鍵值。SwiftUI 端以 `@AppStorage` 使用同樣的鍵。
enum PreferenceKey {
    static let mode = "InputMode"
    static let toggleShortcut = "ToggleShortcut"
    static let associatesInArray = "AssociatedPhrasesInArray"
    static let associatesInZhuyin = "AssociatedPhrasesInZhuyin"
    static let showsRoots = "ShowArrayRootsInZhuyin"
    static let showsRootsInArray = "ShowArrayRootsAfterSelection"
    static let rootStyle = "ArrayRootStyle"
    static let hintsSpecialCode = "SpecialCodeHint"
    static let continuousZhuyin = "ContinuousZhuyin"
    static let returnsToArray = "ReturnToArrayAfterZhuyin"
    static let fontSize = "CandidateFontSize"
    static let horizontalCandidates = "HorizontalCandidates"
    static let typingSounds = "TypingSounds"
    static let soundVolume = "TypingSoundVolume"
    static let checksForUpdates = "CheckForUpdates"
    static let lastUpdateCheck = "LastUpdateCheck"
}

enum Preferences {
    static let defaultFontSize = 18.0
    static let defaultSoundVolume = 0.5
    private static let store = UserDefaults.standard

    static func registerDefaults() {
        let options = SessionOptions()
        store.register(defaults: [
            PreferenceKey.associatesInArray: options.associatesInArray,
            PreferenceKey.associatesInZhuyin: options.associatesInZhuyin,
            PreferenceKey.showsRoots: options.showsRoots,
            PreferenceKey.showsRootsInArray: options.showsRootsInArray,
            PreferenceKey.hintsSpecialCode: options.hintsSpecialCode,
            PreferenceKey.returnsToArray: options.returnsToArray,
            PreferenceKey.continuousZhuyin: options.continuousZhuyin,
            PreferenceKey.fontSize: defaultFontSize,
            PreferenceKey.horizontalCandidates: options.horizontalCandidates,
            PreferenceKey.checksForUpdates: true,
            PreferenceKey.typingSounds: false,
            PreferenceKey.soundVolume: defaultSoundVolume,
        ])
    }

    static var mode: InputMode {
        get { store.string(forKey: PreferenceKey.mode).flatMap(InputMode.init) ?? .array }
        set { store.set(newValue.rawValue, forKey: PreferenceKey.mode) }
    }

    static var toggleShortcut: Shortcut {
        store.string(forKey: PreferenceKey.toggleShortcut).flatMap(Shortcut.init) ?? .default
    }

    static var fontSize: Double { store.double(forKey: PreferenceKey.fontSize) }

    static var typingSounds: Bool { store.bool(forKey: PreferenceKey.typingSounds) }
    static var soundVolume: Double { store.double(forKey: PreferenceKey.soundVolume) }

    static var sessionOptions: SessionOptions {
        var options = SessionOptions()
        options.associatesInArray = store.bool(forKey: PreferenceKey.associatesInArray)
        options.associatesInZhuyin = store.bool(forKey: PreferenceKey.associatesInZhuyin)
        options.showsRoots = store.bool(forKey: PreferenceKey.showsRoots)
        options.showsRootsInArray = store.bool(forKey: PreferenceKey.showsRootsInArray)
        options.rootStyle =
            store.string(forKey: PreferenceKey.rootStyle).flatMap(RootStyle.init) ?? .both
        options.hintsSpecialCode = store.bool(forKey: PreferenceKey.hintsSpecialCode)
        options.returnsToArray = store.bool(forKey: PreferenceKey.returnsToArray)
        options.continuousZhuyin = store.bool(forKey: PreferenceKey.continuousZhuyin)
        options.horizontalCandidates = store.bool(forKey: PreferenceKey.horizontalCandidates)
        return options
    }

    static func toggle(_ key: String) {
        store.set(!store.bool(forKey: key), forKey: key)
    }
}
