import AppKit
import ArrayCore
import InputMethodKit

let arguments = CommandLine.arguments

if arguments.dropFirst().first == "install" {
    exit(InputSourceInstaller.install())
}

let app = NSApplication.shared
Preferences.registerDefaults()

do {
    guard let resources = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
    InputController.languageData = try LanguageData(
        directory: resources.appendingPathComponent("DataTables"))
    if arguments.count == 3, arguments[1] == "render-preview" {
        try PreviewRenderer.render(
            to: URL(fileURLWithPath: arguments[2]), data: InputController.languageData)
        exit(0)
    }
} catch {
    NSLog("OpenArray30: cannot start: \(error)")
    exit(1)
}

guard
    let connection = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String,
    let server = IMKServer(name: connection, bundleIdentifier: Bundle.main.bundleIdentifier)
else {
    NSLog("OpenArray30: cannot create the input method server")
    exit(1)
}

withExtendedLifetime(server) { app.run() }
