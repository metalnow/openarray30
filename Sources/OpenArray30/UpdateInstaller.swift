import ArrayCore
import CryptoKit
import Foundation
import Security

struct UpdateError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// 驗證下載的更新檔，並換掉目前安裝的版本。
enum UpdateInstaller {
    /// - Parameter expected: GitHub 公布的 SHA-256 與版本。
    static func install(
        archive: URL, expected: (sha256: String, version: Version), replacing current: Bundle = .main
    ) throws {
        let digest = SHA256.hash(data: try Data(contentsOf: archive))
            .map { String(format: "%02x", $0) }.joined()
        guard digest == expected.sha256 else { throw UpdateError("下載的檔案與 GitHub 公布的雜湊值不符") }

        let files = FileManager.default
        // 與安裝位置同一個磁碟，才能一次換掉。
        let work = try files.url(
            for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: current.bundleURL,
            create: true)
        defer { try? files.removeItem(at: work) }

        try run("/usr/bin/ditto", "-x", "-k", archive.path, work.path)
        let app = work.appendingPathComponent("OpenArray30.app")
        try verify(app, version: expected.version, bundleID: current.bundleIdentifier)

        _ = try files.replaceItemAt(current.bundleURL, withItemAt: app)
        // 讓系統重新讀取輸入法資訊。新版已就位，失敗也不影響使用。
        try? run(current.bundleURL.appendingPathComponent("Contents/MacOS/OpenArray30").path, "install")
    }

    private static func verify(_ app: URL, version: Version, bundleID: String?) throws {
        guard let new = Bundle(url: app), new.bundleIdentifier == bundleID,
            new.version == version
        else { throw UpdateError("更新檔的內容不正確") }

        var code: SecStaticCode?
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
            SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess
        else { throw UpdateError("更新檔已損毀（程式碼簽章無效）") }
    }

    private static func run(_ tool: String, _ arguments: String...) throws {
        let process = try Process.run(URL(fileURLWithPath: tool), arguments: arguments)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw UpdateError("\((tool as NSString).lastPathComponent) 執行失敗")
        }
    }
}

extension Bundle {
    var version: Version? {
        (infoDictionary?["CFBundleShortVersionString"] as? String).flatMap(Version.init)
    }
}
