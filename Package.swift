// swift-tools-version: 5.9
import PackageDescription

// ArrayCore 是純 Swift 的輸入法邏輯，可在任何平台測試；
// OpenArray30 是 macOS 專用的 InputMethodKit 外殼。
var targets: [Target] = [
    .target(name: "ArrayCore"),
    .testTarget(name: "ArrayCoreTests", dependencies: ["ArrayCore"]),
]

#if os(macOS)
    targets.append(.executableTarget(name: "OpenArray30", dependencies: ["ArrayCore"]))
#endif

let package = Package(
    name: "OpenArray30",
    platforms: [.macOS(.v13)],
    targets: targets
)
