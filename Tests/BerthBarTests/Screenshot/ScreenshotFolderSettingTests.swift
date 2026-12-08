import BerthCore
import Foundation
import Testing

@testable import BerthBar

@MainActor
@Suite
struct ScreenshotFolderSettingTests {
    private let home: URL = .init(fileURLWithPath: "/Users/ada", isDirectory: true)

    private static func temporaryURL() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "berth-folder-\(UUID().uuidString).json")
    }

    @Test
    func `a missing key means Downloads in the home folder`() throws {
        let url: URL = Self.temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(#"{"maxRunning": 2}"#.utf8).write(to: url)

        let setting: ScreenshotFolderSetting = .init(configURL: url, home: home)

        #expect(setting.url.path == "/Users/ada/Downloads")
        #expect(setting.displayPath == "~/Downloads")
    }

    @Test
    func `a missing config file also means Downloads`() {
        let setting: ScreenshotFolderSetting = .init(configURL: Self.temporaryURL(), home: home)

        #expect(setting.url.path == "/Users/ada/Downloads")
    }

    @Test
    func `the stored folder reads back`() throws {
        let url: URL = Self.temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try Config(screenshotFolder: "/Volumes/Work/Shots").save(to: url)

        let setting: ScreenshotFolderSetting = .init(configURL: url, home: home)

        #expect(setting.url.path == "/Volumes/Work/Shots")
        #expect(setting.displayPath == "/Volumes/Work/Shots")
    }

    @Test
    func `a stored tilde path resolves against the home folder`() throws {
        let url: URL = Self.temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try Config(screenshotFolder: "~/Pictures/Shots").save(to: url)

        let setting: ScreenshotFolderSetting = .init(configURL: url, home: home)

        #expect(setting.url.path == "/Users/ada/Pictures/Shots")
    }

    @Test
    func `the display form shortens only the home folder`() throws {
        let url: URL = Self.temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try Config().save(to: url)
        let setting: ScreenshotFolderSetting = .init(configURL: url, home: home)

        setting.choose(.init(fileURLWithPath: "/Users/ada", isDirectory: true))
        #expect(setting.displayPath == "~")

        setting.choose(.init(fileURLWithPath: "/Users/adam/Shots", isDirectory: true))
        #expect(setting.displayPath == "/Users/adam/Shots")
    }

    @Test
    func `choosing a folder writes screenshotFolder and keeps every other key`() throws {
        let url: URL = Self.temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(#"{"maxRunning": 7, "future": {"a": [1, 2]}}"#.utf8).write(to: url)
        let setting: ScreenshotFolderSetting = .init(configURL: url, home: home)

        setting.choose(.init(fileURLWithPath: "/Users/ada/Pictures", isDirectory: true))

        let object: [String: Any] = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let expected: [String: Any] = ["maxRunning": 7, "future": ["a": [1, 2]], "screenshotFolder": "/Users/ada/Pictures"]
        #expect(NSDictionary(dictionary: object).isEqual(to: expected))
        #expect(setting.url.path == "/Users/ada/Pictures")
        #expect(setting.displayPath == "~/Pictures")
    }

    @Test
    func `a missing config file is unavailable, choosing changes nothing and creates nothing`() {
        let url: URL = Self.temporaryURL()
        let setting: ScreenshotFolderSetting = .init(configURL: url, home: home)

        setting.choose(.init(fileURLWithPath: "/Users/ada/Pictures", isDirectory: true))

        #expect(!setting.isAvailable)
        #expect(setting.url.path == "/Users/ada/Downloads")
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test
    func `a malformed config file is unavailable and left untouched`() throws {
        let url: URL = Self.temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("{ nope".utf8).write(to: url)
        let setting: ScreenshotFolderSetting = .init(configURL: url, home: home)

        setting.choose(.init(fileURLWithPath: "/Users/ada/Pictures", isDirectory: true))

        #expect(!setting.isAvailable)
        #expect(try Data(contentsOf: url) == Data("{ nope".utf8))
    }

    @Test
    func `a readable config file is available and refresh follows its creation`() throws {
        let url: URL = Self.temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let setting: ScreenshotFolderSetting = .init(configURL: url, home: home)
        #expect(!setting.isAvailable)

        try Config().save(to: url)
        setting.refresh()

        #expect(setting.isAvailable)
    }

    @Test
    func `refresh picks up a hand edit`() throws {
        let url: URL = Self.temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try Config().save(to: url)
        let setting: ScreenshotFolderSetting = .init(configURL: url, home: home)

        try Config(screenshotFolder: "/Users/ada/Desktop").save(to: url)
        setting.refresh()

        #expect(setting.displayPath == "~/Desktop")
    }
}
