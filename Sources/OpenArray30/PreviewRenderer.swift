import AppKit
import ArrayCore
import SwiftUI

/// 開發用：`OpenArray30 render-preview <目錄>` 把候選字視窗與偏好設定畫成 PNG，
/// 不必安裝輸入法就能檢查外觀。
enum PreviewRenderer {
    static func render(to directory: URL, data: LanguageData) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let scenes: [(name: String, mode: InputMode, keys: String)] = [
            ("array-preview", .array, "c/"),
            ("array-wildcard", .array, "cp? "),
            ("zhuyin-candidates", .zhuyin, "jp "),
            ("zhuyin-phrase", .zhuyin, "28vul"),
            ("zhuyin-associated", .zhuyin, "jp 1"),
        ]
        for scene in scenes {
            for horizontal in [false, true] {
                var options = SessionOptions()
                options.horizontalCandidates = horizontal
                let session = InputSession(data: data, mode: scene.mode, options: options)
                for key in scene.keys {
                    _ = session.handle(KeyInput(key == " " ? .space : .character(key)))
                }
                let view = CandidateView()
                view.isHorizontal = horizontal
                view.panel = session.panel ?? Panel()
                view.setFrameSize(view.fittingSize)
                let suffix = horizontal ? "-horizontal" : ""
                try write(view, to: directory.appendingPathComponent("\(scene.name)\(suffix).png"))
            }
        }
        // 順便確認音效檔都在，而且能解碼。
        _ = try SoundPlayer.loadAll()
        let preferences = NSHostingView(rootView: PreferencesView())
        preferences.setFrameSize(preferences.fittingSize)
        try write(preferences, to: directory.appendingPathComponent("preferences.png"))
    }

    private static func write(_ view: NSView, to url: URL) throws {
        let window = NSWindow(
            contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try bitmap.representation(using: .png, properties: [:])?.write(to: url)
    }
}
