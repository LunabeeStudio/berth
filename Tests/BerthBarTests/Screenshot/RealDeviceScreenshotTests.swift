import Foundation
import Testing

@testable import BerthBar
@testable import BerthCore

@MainActor
@Suite(.serialized)
struct RealDeviceScreenshotTests {
    nonisolated private static let serial: String? = ProcessInfo.processInfo.environment["BERTH_SCREENSHOT_SERIAL"]
    nonisolated private static let platform: Platform = ProcessInfo.processInfo.environment["BERTH_SCREENSHOT_PLATFORM"].flatMap(Platform.init) ?? .android

    @Test(.enabled(if: serial != nil, "set BERTH_SCREENSHOT_SERIAL=<serial or udid> (and BERTH_SCREENSHOT_PLATFORM=ios for a simulator) to capture a real device"))
    func `a click on a real device saves a picture in a temporary folder and fills a fake pasteboard`() async throws {
        let serial: String = try #require(Self.serial)
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        let pasteboard: FakeMacPasteboard = .init()
        let actions: ScreenshotActions = .init(folder: .init(configURL: sandbox.configURL, home: sandbox.root), pasteboard: pasteboard)

        await actions.capture(.init(platform: Self.platform, serial: serial, model: "Proof", instance: 1)).value

        let name: String = try #require(sandbox.files.first)
        let saved: Data = try Data(contentsOf: sandbox.folder.appending(path: name))
        let image: ScreenshotImage = try .init(png: saved)
        print("[screenshot-proof] caption: \(actions.caption ?? "nil") file: \(name) \(saved.count) bytes \(image.width)x\(image.height) pasteboard: \(pasteboard.png?.count ?? 0) bytes")
        #expect(sandbox.files.count == 1)
        #expect(actions.caption == "Saved \(name), copied")
        #expect(pasteboard.png == saved)
    }
}
