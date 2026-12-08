import BerthCore
import Foundation
import Observation

@Observable
@MainActor
final class ScreenshotFolderSetting {
    private(set) var url: URL
    private(set) var isAvailable: Bool

    @ObservationIgnored private let configURL: URL
    @ObservationIgnored private let home: URL

    var displayPath: String {
        let path: String = url.path
        let homePath: String = home.path
        if path == homePath { return "~" }
        guard path.hasPrefix(homePath + "/") else { return path }
        return "~" + path.dropFirst(homePath.count)
    }

    init(configURL: URL = Paths.config, home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.configURL = configURL
        self.home = home
        url = Self.folder(for: nil, home: home)
        isAvailable = false
        read()
    }

    private static func folder(for stored: String?, home: URL) -> URL {
        guard let stored, !stored.isEmpty else { return home.appending(path: "Downloads", directoryHint: .isDirectory) }
        guard stored == "~" || stored.hasPrefix("~/") else { return URL(fileURLWithPath: stored, isDirectory: true) }
        return home.appending(path: String(stored.dropFirst(2)), directoryHint: .isDirectory)
    }

    func choose(_ folder: URL) {
        if isAvailable {
            try? Config.setScreenshotFolder(folder.path, at: configURL)
        }
        read()
    }

    func refresh() {
        read()
    }

    private func read() {
        let config: Config? = try? Config.load(from: configURL)
        url = Self.folder(for: config?.screenshotFolder, home: home)
        isAvailable = config != nil
    }
}
