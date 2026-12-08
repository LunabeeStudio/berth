import BerthCore
import Foundation
import Testing

@testable import berth

@Suite
struct ScreenshotDestinationTests {
    private static let name: ScreenshotName = .init(label: "BERTH-26", model: "Pixel_9", instance: 1, date: .init(timeIntervalSince1970: 0))

    private static func scratch() throws -> URL {
        let folder: URL = FileManager.default.temporaryDirectory.appending(path: "berth-test-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.standardizedFileURL
    }

    @Test
    func `without output the default folder is created and gets the generated name`() throws {
        let root: URL = try Self.scratch()
        defer { try? FileManager.default.removeItem(at: root) }
        let folder: URL = root.appending(path: "berth/screenshots", directoryHint: .isDirectory)

        let url: URL = try ScreenshotDestination(output: nil, defaultFolder: folder).url(for: Self.name)

        #expect(url.deletingLastPathComponent().path == folder.path)
        #expect(url.lastPathComponent == Self.name.fileName)
        #expect(FileManager.default.fileExists(atPath: folder.path))
    }

    @Test
    func `an existing folder receives the generated name`() throws {
        let root: URL = try Self.scratch()
        defer { try? FileManager.default.removeItem(at: root) }

        let url: URL = try ScreenshotDestination(output: root.path).url(for: Self.name)

        #expect(url.path == root.appending(path: Self.name.fileName).path)
    }

    @Test
    func `a path ending in a slash is a folder, created when missing`() throws {
        let root: URL = try Self.scratch()
        defer { try? FileManager.default.removeItem(at: root) }

        let url: URL = try ScreenshotDestination(output: root.path + "/new/").url(for: Self.name)

        #expect(url.path == root.appending(path: "new/\(Self.name.fileName)").path)
        #expect(FileManager.default.fileExists(atPath: root.appending(path: "new").path))
    }

    @Test
    func `any other path is the file itself`() throws {
        let root: URL = try Self.scratch()
        defer { try? FileManager.default.removeItem(at: root) }
        let file: URL = root.appending(path: "deep/shot.png")

        let url: URL = try ScreenshotDestination(output: file.path).url(for: Self.name)

        #expect(url.path == file.path)
        #expect(FileManager.default.fileExists(atPath: root.appending(path: "deep").path))
    }

    @Test
    func `a taken generated name gets a numeric suffix`() throws {
        let root: URL = try Self.scratch()
        defer { try? FileManager.default.removeItem(at: root) }
        FileManager.default.createFile(atPath: root.appending(path: Self.name.fileName).path, contents: Data())

        let url: URL = try ScreenshotDestination(output: root.path).url(for: Self.name)

        #expect(url.lastPathComponent == Self.name.fileName.replacingOccurrences(of: ".png", with: "-2.png"))
    }
}
