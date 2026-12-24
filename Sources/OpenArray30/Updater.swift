import AppKit
import ArrayCore
import SwiftUI

/// 檢查 GitHub Releases，有新版時請使用者按一下更新。
@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    enum State {
        case idle
        case checking
        case upToDate
        case available(Release)
        case installing(Release)
        case failed(String)
    }

    @Published private(set) var state = State.idle

    private static let feed = URL(
        string: "https://api.github.com/repos/metalnow/openarray30/releases/latest")!
    private static let interval: TimeInterval = 24 * 60 * 60
    private var window: NSWindow?

    /// 每天最多檢查一次。只有找到新版才會打擾使用者。
    func checkIfNeeded() {
        let defaults = UserDefaults.standard
        let last = defaults.double(forKey: PreferenceKey.lastUpdateCheck)
        let now = Date().timeIntervalSince1970
        // 系統時間往回調時（now < last）也重新檢查。
        guard defaults.bool(forKey: PreferenceKey.checksForUpdates), !isBusy,
            now < last || now - last >= Self.interval
        else { return }
        defaults.set(now, forKey: PreferenceKey.lastUpdateCheck)
        Task {
            guard let release = try? await fetchLatest(), !isBusy, isNewer(release) else { return }
            state = .available(release)
            // 不搶焦點，以免打斷正在輸入的文字。
            showWindow(activate: false)
        }
    }

    func checkNow() {
        showWindow(activate: true)
        guard !isBusy else { return }
        state = .checking
        Task {
            do {
                let release = try await fetchLatest()
                state = isNewer(release) ? .available(release) : .upToDate
            } catch {
                state = .failed("無法檢查更新：\(error.localizedDescription)")
            }
        }
    }

    func install(_ release: Release) {
        state = .installing(release)
        Task {
            do {
                let (file, response) = try await URLSession.shared.download(from: release.downloadURL)
                try Self.checkStatus(response)
                try await Task.detached {
                    defer { try? FileManager.default.removeItem(at: file) }
                    try UpdateInstaller.install(
                        archive: file, expected: (release.sha256, release.version))
                }.value
                // 結束舊版；下次使用輸入法時，系統會啟動新版。
                NSApp.terminate(nil)
            } catch {
                state = .failed("更新失敗：\(error.localizedDescription)")
            }
        }
    }

    func closeWindow() { window?.close() }

    private var isBusy: Bool {
        switch state {
        case .checking, .installing: return true
        default: return false
        }
    }

    private func isNewer(_ release: Release) -> Bool {
        guard let current = Bundle.main.version else { return false }
        return release.version > current
    }

    private func fetchLatest() async throws -> Release {
        var request = URLRequest(url: Self.feed, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        try Self.checkStatus(response)
        return try Release(gitHubResponse: data)
    }

    private static func checkStatus(_ response: URLResponse) throws {
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 404 { throw UpdateError("還沒有釋出任何版本") }
        guard status == 200 else { throw UpdateError("伺服器回應 \(status)") }
    }

    private func showWindow(activate: Bool) {
        let window = window ?? makeWindow()
        self.window = window
        if !window.isVisible { window.center() }
        if activate {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        } else {
            window.orderFrontRegardless()
        }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentViewController: NSHostingController(rootView: UpdateView(updater: self)))
        window.title = "OpenArray30 軟體更新"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        return window
    }
}

struct UpdateView: View {
    @ObservedObject var updater: Updater

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch updater.state {
            case .idle, .checking:
                progress("正在檢查更新…")
            case .upToDate:
                Text("目前已是最新版本（\(currentVersion)）。")
                closeButton("好")
            case .available(let release):
                Text("有新版本 \(release.version.description)").font(.headline)
                Text("目前版本是 \(currentVersion)。更新只需幾秒，完成後輸入法會自動重新啟動。")
                    .fixedSize(horizontal: false, vertical: true)
                if !release.notes.isEmpty {
                    ScrollView {
                        Text(release.notes)
                            .font(.callout)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(height: 120)
                }
                HStack {
                    Link("在 GitHub 上查看", destination: release.pageURL)
                    Spacer()
                    Button("稍後") { updater.closeWindow() }
                    Button("立即更新") { updater.install(release) }
                        .keyboardShortcut(.defaultAction)
                }
            case .installing(let release):
                progress("正在下載並安裝 \(release.version.description)…")
            case .failed(let message):
                Text(message).fixedSize(horizontal: false, vertical: true)
                closeButton("關閉")
            }
        }
        .padding(20)
        .frame(width: 420, alignment: .leading)
    }

    private var currentVersion: String { Bundle.main.version?.description ?? "未知" }

    private func progress(_ text: String) -> some View {
        HStack {
            ProgressView().controlSize(.small)
            Text(text)
        }
    }

    private func closeButton(_ title: String) -> some View {
        HStack {
            Spacer()
            Button(title) { updater.closeWindow() }.keyboardShortcut(.defaultAction)
        }
    }
}
