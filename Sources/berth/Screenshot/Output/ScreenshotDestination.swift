import BerthCore
import Foundation

struct ScreenshotDestination {
    static var defaultFolder: URL {
        FileManager.default.temporaryDirectory.appending(path: "berth/screenshots", directoryHint: .isDirectory)
    }

    let output: String?
    let defaultFolder: URL

    init(output: String?, defaultFolder: URL = Self.defaultFolder) {
        self.output = output
        self.defaultFolder = defaultFolder
    }

    /// - Returns: the file to write, with its folder created. A folder gets `name` (first free variant), a file path is used as is.
    func url(for name: ScreenshotName) throws -> URL {
        let folder: URL
        if let output {
            let target: URL = .init(fileURLWithPath: (output as NSString).expandingTildeInPath)
            guard output.hasSuffix("/") || Self.isDirectory(target) else {
                try Self.createDirectory(target.deletingLastPathComponent())
                return target.standardizedFileURL
            }
            folder = target
        } else {
            folder = defaultFolder
        }
        try Self.createDirectory(folder)
        return name.url(in: folder).standardizedFileURL
    }

    private static func isDirectory(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
    }

    private static func createDirectory(_ url: URL) throws {
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        } catch {
            throw ScreenshotError.cannotWrite(path: url.path, reason: error.localizedDescription)
        }
    }
}
