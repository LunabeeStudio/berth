import Foundation

struct ScreenshotSandbox {
    let root: URL
    let folder: URL
    let configURL: URL

    var files: [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
    }

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "berth-screenshots-\(UUID().uuidString)", directoryHint: .isDirectory)
        folder = root.appending(path: "Shots", directoryHint: .isDirectory)
        configURL = root.appending(path: "config.json")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(#"{"screenshotFolder": "\#(folder.path)"}"#.utf8).write(to: configURL)
    }

    func remove() {
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        try? FileManager.default.removeItem(at: root)
    }
}
