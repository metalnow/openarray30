import AppKit
import ArrayCore
import InputMethodKit

/// IMK 為每個輸入區建立一個 controller；按鍵邏輯都在 `InputSession`。
/// 類別名稱需與 Info.plist 的 InputMethodServerControllerClass 一致。
@objc(OA30InputController)
final class InputController: IMKInputController {
    /// 於 main.swift 啟動時載入。
    static var languageData: LanguageData!

    private static let keyboardLayout = "com.apple.keylayout.US"

    private lazy var session = InputSession(
        data: Self.languageData, mode: Preferences.mode, options: Preferences.sessionOptions)
    private var tapDetector = ModifierTapDetector()
    private var hasMarkedText = false
    private var lastCaret = NSRect.zero

    // MARK: IMKStateSetting

    override func activateServer(_ sender: Any!) {
        session.reset()
        session.options = Preferences.sessionOptions
        if session.mode != Preferences.mode {
            session.switchMode(to: Preferences.mode)
            session.reset()
        }
        tapDetector.cancel()
        hasMarkedText = false
        (sender as? IMKTextInput)?.overrideKeyboard(withKeyboardNamed: Self.keyboardLayout)
        Task { @MainActor in Updater.shared.checkIfNeeded() }
        CandidatePanel.shared.hide()
        CandidatePanel.shared.onSelect = { [weak self] index in
            guard let self, let client = self.client() else { return }
            _ = self.apply(self.session.selectCandidate(at: index), to: client)
        }
    }

    override func deactivateServer(_ sender: Any!) {
        discardComposition(client: sender as? IMKTextInput)
    }

    /// 系統要求結束輸入（例如使用者點了別處）；未完成的字根直接放棄。
    override func commitComposition(_ sender: Any!) {
        discardComposition(client: sender as? IMKTextInput)
    }

    private func discardComposition(client: IMKTextInput?) {
        session.reset()
        if let client { updateMarkedText(in: client) }
        CandidatePanel.shared.hide()
    }

    // MARK: 按鍵

    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask([.keyDown, .flagsChanged]).rawValue)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event, let client = sender as? IMKTextInput else { return false }
        let modifiers = Modifiers(event.modifierFlags)

        switch event.type {
        case .flagsChanged:
            let tapped = tapDetector.modifiersChanged(
                keyCode: event.keyCode, modifiers: modifiers, time: event.timestamp)
            if let tapped, Preferences.toggleShortcut == .modifierTap(tapped) {
                switchMode(to: session.mode.toggled, client: client)
            }
            return false

        case .keyDown:
            tapDetector.cancel()
            let pressed = Shortcut.combination(keyCode: event.keyCode, modifiers: modifiers)
            if pressed == Preferences.toggleShortcut {
                if !event.isARepeat { switchMode(to: session.mode.toggled, client: client) }
                return true
            }
            session.options = Preferences.sessionOptions
            let input = KeyInput(event)
            let result = session.handle(input)
            // 按住不放時不重複播放。
            if !event.isARepeat { SoundPlayer.shared.keyPressed(input, result: result) }
            return apply(result, to: client)

        default:
            return false
        }
    }

    private func switchMode(to mode: InputMode, client: IMKTextInput) {
        session.switchMode(to: mode)
        _ = apply(KeyResult(), to: client)
    }

    private func apply(_ result: KeyResult, to client: IMKTextInput) -> Bool {
        if !result.commit.isEmpty {
            client.insertText(result.commit, replacementRange: Self.noReplacement)
            hasMarkedText = false
        }
        updateMarkedText(in: client)
        if let panel = session.panel {
            CandidatePanel.shared.show(panel, caret: caretRect(in: client))
        } else {
            CandidatePanel.shared.hide()
        }
        if result.beep { NSSound.beep() }
        if session.mode != Preferences.mode { Preferences.mode = session.mode }
        return result.handled
    }

    // MARK: 與應用程式溝通

    private static let noReplacement = NSRange(location: NSNotFound, length: NSNotFound)

    private func updateMarkedText(in client: IMKTextInput) {
        let text = session.markedText
        guard hasMarkedText || !text.isEmpty else { return }
        let marked = NSAttributedString(
            string: text, attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue])
        client.setMarkedText(
            marked, selectionRange: NSRange(location: marked.length, length: 0),
            replacementRange: Self.noReplacement)
        hasMarkedText = !text.isEmpty
    }

    private func caretRect(in client: IMKTextInput) -> NSRect {
        let length = (session.markedText as NSString).length
        for index in Set([max(0, length - 1), 0]).sorted(by: >) {
            var rect = NSRect.zero
            _ = client.attributes(forCharacterIndex: index, lineHeightRectangle: &rect)
            if rect.origin != .zero {
                lastCaret = rect
                return rect
            }
        }
        // 有些程式偶爾不回報游標位置，沿用上次的。
        return lastCaret
    }

    // MARK: 輸入法選單

    override func menu() -> NSMenu! {
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector, checked: Bool = false) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = checked ? .on : .off
            menu.addItem(item)
        }
        let options = Preferences.sessionOptions
        let isArray = Preferences.mode == .array
        add("行列", #selector(useArray(_:)), checked: isArray)
        add("注音", #selector(useZhuyin(_:)), checked: !isArray)
        let hint = NSMenuItem(
            title: "切換快速鍵：\(Preferences.toggleShortcut.displayName)", action: nil,
            keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)
        menu.addItem(.separator())
        add(
            "行列模式顯示關聯詞", #selector(toggleArrayAssociation(_:)),
            checked: options.associatesInArray)
        add(
            "注音模式顯示關聯詞", #selector(toggleZhuyinAssociation(_:)),
            checked: options.associatesInZhuyin)
        add("注音連續輸入", #selector(toggleContinuous(_:)), checked: options.continuousZhuyin)
        add("注音模式顯示行列字根", #selector(toggleRoots(_:)), checked: options.showsRoots)
        add(
            "候選字橫列", #selector(toggleHorizontal(_:)), checked: options.horizontalCandidates)
        add("打字音效", #selector(toggleSounds(_:)), checked: Preferences.typingSounds)
        menu.addItem(.separator())
        add("偏好設定…", #selector(showPreferences(_:)))
        add("檢查更新…", #selector(checkForUpdates(_:)))
        add("關於 OpenArray30", #selector(showAbout(_:)))
        return menu
    }

    @objc private func useArray(_ sender: Any?) { menuSwitch(to: .array) }
    @objc private func useZhuyin(_ sender: Any?) { menuSwitch(to: .zhuyin) }

    private func menuSwitch(to mode: InputMode) {
        Preferences.mode = mode
        if let client = client() { switchMode(to: mode, client: client) }
    }

    @objc private func toggleArrayAssociation(_ sender: Any?) {
        Preferences.toggle(PreferenceKey.associatesInArray)
    }

    @objc private func toggleZhuyinAssociation(_ sender: Any?) {
        Preferences.toggle(PreferenceKey.associatesInZhuyin)
    }

    @objc private func toggleContinuous(_ sender: Any?) {
        Preferences.toggle(PreferenceKey.continuousZhuyin)
    }

    @objc private func toggleRoots(_ sender: Any?) {
        Preferences.toggle(PreferenceKey.showsRoots)
    }

    @objc private func toggleSounds(_ sender: Any?) {
        Preferences.toggle(PreferenceKey.typingSounds)
        if Preferences.typingSounds { SoundPlayer.shared.play(.meow1) }
    }

    @objc private func toggleHorizontal(_ sender: Any?) {
        Preferences.toggle(PreferenceKey.horizontalCandidates)
    }

    override func showPreferences(_ sender: Any!) {
        PreferencesWindow.show()
    }

    @objc private func checkForUpdates(_ sender: Any?) {
        Task { @MainActor in Updater.shared.checkNow() }
    }

    @objc private func showAbout(_ sender: Any?) {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(sender)
    }
}
