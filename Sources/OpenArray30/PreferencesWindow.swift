import AppKit
import ArrayCore
import SwiftUI

enum PreferencesWindow {
    private static var window: NSWindow?

    static func show() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private static func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: PreferencesView()))
        window.title = "OpenArray30 偏好設定"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}

struct PreferencesView: View {
    @AppStorage(PreferenceKey.toggleShortcut) private var shortcut = Shortcut.default
    @AppStorage(PreferenceKey.returnsToArray) private var returnsToArray = false
    @AppStorage(PreferenceKey.continuousZhuyin) private var continuousZhuyin = true
    @AppStorage(PreferenceKey.showsRoots) private var showsRoots = true
    @AppStorage(PreferenceKey.showsRootsInArray) private var showsRootsInArray = true
    @AppStorage(PreferenceKey.rootStyle) private var rootStyle = RootStyle.both
    @AppStorage(PreferenceKey.associatesInArray) private var associatesInArray = true
    @AppStorage(PreferenceKey.associatesInZhuyin) private var associatesInZhuyin = true
    @AppStorage(PreferenceKey.hintsSpecialCode) private var hintsSpecialCode = true
    @AppStorage(PreferenceKey.fontSize) private var fontSize = Preferences.defaultFontSize
    @AppStorage(PreferenceKey.horizontalCandidates) private var horizontalCandidates = false
    @AppStorage(PreferenceKey.typingSounds) private var typingSounds = false
    @AppStorage(PreferenceKey.soundVolume) private var soundVolume = Preferences.defaultSoundVolume
    @AppStorage(PreferenceKey.checksForUpdates) private var checksForUpdates = true

    var body: some View {
        Form {
            Section("行列／注音切換") {
                LabeledContent("快速鍵") {
                    ShortcutRecorder(shortcut: $shortcut)
                        .frame(width: 180, height: 26)
                    Button("還原預設") { shortcut = .default }
                }
                Text("點一下欄位後按下想用的組合鍵；也可以單獨按一下左右 Shift、Control 或 Option。按 Esc 取消。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Toggle("注音送字後自動切回行列", isOn: $returnsToArray)
            }
            Section("注音") {
                Toggle("連續輸入（可打整個詞或句子，聲調可省略）", isOn: $continuousZhuyin)
            }
            Section("字根學習") {
                Toggle("注音模式顯示行列字根", isOn: $showsRoots)
                Toggle("行列模式選字或選關聯詞後顯示字根", isOn: $showsRootsInArray)
                Picker("字根顯示方式", selection: $rootStyle) {
                    Text("鍵位（3⇣0⇡7⇡）").tag(RootStyle.position)
                    Text("英文字母（CPU）").tag(RootStyle.letter)
                    Text("兩者都顯示").tag(RootStyle.both)
                }
                Toggle("行列模式提示特別碼", isOn: $hintsSpecialCode)
            }
            Section("關聯詞（按 Shift＋數字鍵選取）") {
                Toggle("行列模式顯示關聯詞", isOn: $associatesInArray)
                Toggle("注音模式顯示關聯詞", isOn: $associatesInZhuyin)
            }
            Section("外觀") {
                Picker("候選字排列", selection: $horizontalCandidates) {
                    Text("直列").tag(false)
                    Text("橫列").tag(true)
                }
                .pickerStyle(.segmented)
                Picker("候選字大小", selection: $fontSize) {
                    ForEach([14.0, 16, 18, 20, 24, 28, 32], id: \.self) {
                        Text("\(Int($0))").tag($0)
                    }
                }
            }
            Section("打字音效") {
                Toggle("播放貓咪打字音效", isOn: $typingSounds)
                Slider(value: $soundVolume, in: 0.05...1) {
                    Text("音量")
                } onEditingChanged: { isEditing in
                    // 放開滑桿時試聽。
                    if !isEditing { SoundPlayer.shared.play(.meow1) }
                }
                .disabled(!typingSounds)
            }
            Section("軟體更新") {
                Toggle("每天自動檢查新版本", isOn: $checksForUpdates)
                LabeledContent("目前版本 \(Bundle.main.version?.description ?? "未知")") {
                    Button("立即檢查") { Updater.shared.checkNow() }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize()
    }
}

struct ShortcutRecorder: NSViewRepresentable {
    @Binding var shortcut: Shortcut

    func makeNSView(context: Context) -> RecorderField {
        RecorderField()
    }

    func updateNSView(_ view: RecorderField, context: Context) {
        view.shortcut = shortcut
        view.onChange = { shortcut = $0 }
    }
}

/// 取得焦點後，把接下來的按鍵錄成快速鍵。
final class RecorderField: NSView {
    var onChange: ((Shortcut) -> Void)?
    var shortcut = Shortcut.default {
        didSet { needsDisplay = true }
    }

    private static let escapeKeyCode: UInt16 = 53
    private var tapDetector = ModifierTapDetector()
    private var isRecording = false {
        didSet { needsDisplay = true }
    }

    override var acceptsFirstResponder: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: 180, height: 26) }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        tapDetector.cancel()
        isRecording = true
    }

    override func resignFirstResponder() -> Bool {
        isRecording = false
        return super.resignFirstResponder()
    }

    override func keyDown(with event: NSEvent) {
        if !record(event) { super.keyDown(with: event) }
    }

    /// 含 Control 等修飾鍵的按鍵可能先走這條路。
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        event.type == .keyDown && record(event)
    }

    private func record(_ event: NSEvent) -> Bool {
        guard isRecording else { return false }
        tapDetector.cancel()
        let modifiers = Modifiers(event.modifierFlags)
        if event.keyCode == Self.escapeKeyCode, modifiers.isEmpty {
            isRecording = false
            return true
        }
        finish(.combination(keyCode: event.keyCode, modifiers: modifiers))
        return true
    }

    override func flagsChanged(with event: NSEvent) {
        guard isRecording else { return super.flagsChanged(with: event) }
        let tapped = tapDetector.modifiersChanged(
            keyCode: event.keyCode, modifiers: Modifiers(event.modifierFlags),
            time: event.timestamp)
        if let tapped { finish(.modifierTap(tapped)) }
    }

    private func finish(_ new: Shortcut) {
        guard new.isUsable else {
            NSSound.beep()
            return
        }
        isRecording = false
        shortcut = new
        onChange?(new)
    }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 6, yRadius: 6)
        NSColor.controlBackgroundColor.setFill()
        path.fill()
        (isRecording ? NSColor.controlAccentColor : .separatorColor).setStroke()
        path.lineWidth = isRecording ? 2 : 1
        path.stroke()

        let text = NSAttributedString(
            string: isRecording ? "請按下快速鍵…" : shortcut.displayName,
            attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.systemFontSize),
                .foregroundColor: isRecording ? NSColor.secondaryLabelColor : .labelColor,
            ])
        let size = text.size()
        text.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2))
    }
}
