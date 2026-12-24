import XCTest

@testable import ArrayCore

final class ReleaseTests: XCTestCase {
    func testVersionOrdering() {
        XCTAssertLessThan(Version("0.9.0")!, Version("v0.10")!)
        XCTAssertLessThan(Version("1.2.3")!, Version("2")!)
        XCTAssertEqual(Version("v1.2")!, Version("1.2.0")!)
        XCTAssertEqual(Version("v1.2")!.description, "1.2.0")
        for bad in ["", "v", "1..2", "1.2.3.4", "1.0-beta", "-1"] {
            XCTAssertNil(Version(bad), bad)
        }
    }

    private func response(asset: String = "OpenArray30.zip", digest: String = "\"sha256:ABC1\"")
        -> Data
    {
        Data(
            """
            {"tag_name": "v1.2.0", "body": "notes", "html_url": "https://example.com/r",
             "assets": [
               {"name": "OpenArray30-1.2.0.pkg", "browser_download_url": "https://example.com/p",
                "digest": null},
               {"name": "\(asset)", "browser_download_url": "https://example.com/z",
                "digest": \(digest)}]}
            """.utf8)
    }

    func testParsesGitHubResponse() throws {
        let release = try Release(gitHubResponse: response())
        XCTAssertEqual(release.version, Version("1.2"))
        XCTAssertEqual(release.downloadURL.absoluteString, "https://example.com/z")
        XCTAssertEqual(release.sha256, "abc1")
    }

    func testRejectsReleaseThatCannotBeVerified() {
        XCTAssertThrowsError(try Release(gitHubResponse: response(digest: "null")))
        XCTAssertThrowsError(try Release(gitHubResponse: response(asset: "other.zip")))
        XCTAssertThrowsError(try Release(gitHubResponse: Data("{}".utf8)))
    }
}
