import Foundation

/// `1.2.3` 形式的版本號；標籤開頭的 `v` 會忽略。
public struct Version: Comparable, CustomStringConvertible {
    private let parts: [Int]

    public init?(_ text: String) {
        let fields = (text.hasPrefix("v") ? String(text.dropFirst()) : text)
            .split(separator: ".", omittingEmptySubsequences: false)
        let parts = fields.compactMap { field in
            field.allSatisfy { $0.isASCII && $0.isNumber } ? Int(field) : nil
        }
        guard parts.count == fields.count, (1...3).contains(parts.count) else { return nil }
        self.parts = parts + Array(repeating: 0, count: 3 - parts.count)
    }

    public var description: String { parts.map(String.init).joined(separator: ".") }

    public static func < (a: Version, b: Version) -> Bool {
        a.parts.lexicographicallyPrecedes(b.parts)
    }
}

/// GitHub 上的一個釋出版本，以及自動更新要用的檔案。
public struct Release: Equatable {
    public static let updateAssetName = "OpenArray30.zip"

    public let version: Version
    public let notes: String
    public let pageURL: URL
    public let downloadURL: URL
    /// 下載檔的 SHA-256，小寫十六進位。
    public let sha256: String

    /// 解析 GitHub `releases/latest` API 的回應。缺少更新檔或雜湊值時丟出錯誤。
    public init(gitHubResponse data: Data) throws {
        struct Response: Decodable {
            struct Asset: Decodable {
                let name: String
                let browser_download_url: URL
                let digest: String?
            }
            let tag_name: String
            let body: String?
            let html_url: URL
            let assets: [Asset]
        }
        let response = try JSONDecoder().decode(Response.self, from: data)
        let prefix = "sha256:"
        guard let version = Version(response.tag_name),
            let asset = response.assets.first(where: { $0.name == Self.updateAssetName }),
            asset.browser_download_url.scheme == "https",
            let digest = asset.digest, digest.hasPrefix(prefix)
        else { throw CocoaError(.coderInvalidValue) }

        self.version = version
        notes = response.body ?? ""
        pageURL = response.html_url
        downloadURL = asset.browser_download_url
        sha256 = digest.dropFirst(prefix.count).lowercased()
    }
}
