import Foundation
import Testing

@testable import BerthBar
@testable import BerthCore

@MainActor
@Suite
struct ScreenshotActionsTests {
    nonisolated private static let date: Date = {
        var components: DateComponents = .init(year: 2026, month: 12, day: 8, hour: 8, minute: 15, second: 2)
        components.calendar = .current
        return components.date!
    }()

    nonisolated private static let png: Data = ScreenshotImage.mockPNG(width: 1080, height: 2400)

    private let pixel: ScreenshotTarget = .init(platform: .android, serial: "emulator-5554", model: "Pixel_9", instance: 2)

    private func actions(
        _ sandbox: ScreenshotSandbox,
        pasteboard: FakeMacPasteboard,
        capture: any ScreenCapture
    ) -> ScreenshotActions {
        .init(
            folder: .init(configURL: sandbox.configURL, home: sandbox.root),
            pasteboard: pasteboard,
            screenCapture: { _ in capture },
            now: { Self.date }
        )
    }

    @Test
    func `a capture saves the device resolution picture, copies it and says so`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        let pasteboard: FakeMacPasteboard = .init()
        let actions: ScreenshotActions = actions(sandbox, pasteboard: pasteboard, capture: FakeScreenCapture(result: .success(Self.png)))

        await actions.capture(pixel).value

        #expect(actions.caption == "Saved Pixel_9-2-20261208-081502.png, copied")
        #expect(sandbox.files == ["Pixel_9-2-20261208-081502.png"])
        let saved: Data = try Data(contentsOf: sandbox.folder.appending(path: "Pixel_9-2-20261208-081502.png"))
        #expect(saved == Self.png)
        let image: ScreenshotImage = try .init(png: saved)
        #expect(image.width == 1080)
        #expect(image.height == 2400)
        #expect(pasteboard.png == Self.png)
    }

    @Test
    func `a failed capture shows the tool line, saves nothing and keeps the pasteboard`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        let pasteboard: FakeMacPasteboard = .init(content: "keep me")
        let failure: ScreenCaptureError = .failed(tool: "adb", line: "error: device offline")
        let actions: ScreenshotActions = actions(sandbox, pasteboard: pasteboard, capture: FakeScreenCapture(result: .failure(failure)))

        await actions.capture(pixel).value

        #expect(actions.caption == "adb: error: device offline")
        #expect(sandbox.files.isEmpty)
        #expect(pasteboard.content == "keep me")
        #expect(pasteboard.writes == 0)
    }

    @Test
    func `a missing folder is named in the caption and the picture is still copied`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        try FileManager.default.removeItem(at: sandbox.folder)
        let pasteboard: FakeMacPasteboard = .init()
        let actions: ScreenshotActions = actions(sandbox, pasteboard: pasteboard, capture: FakeScreenCapture(result: .success(Self.png)))

        await actions.capture(pixel).value

        #expect(actions.caption == "Screenshot folder missing: ~/Shots")
        #expect(pasteboard.png == Self.png)
        #expect(!FileManager.default.fileExists(atPath: sandbox.folder.path))
    }

    @Test
    func `a file in place of the folder counts as a missing folder`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        try FileManager.default.removeItem(at: sandbox.folder)
        try Data().write(to: sandbox.folder)
        let pasteboard: FakeMacPasteboard = .init()
        let actions: ScreenshotActions = actions(sandbox, pasteboard: pasteboard, capture: FakeScreenCapture(result: .success(Self.png)))

        await actions.capture(pixel).value

        #expect(actions.caption == "Screenshot folder missing: ~/Shots")
        #expect(pasteboard.png == Self.png)
    }

    @Test
    func `a folder that refuses the write shows why and the picture is still copied`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: sandbox.folder.path)
        let pasteboard: FakeMacPasteboard = .init()
        let actions: ScreenshotActions = actions(sandbox, pasteboard: pasteboard, capture: FakeScreenCapture(result: .success(Self.png)))

        await actions.capture(pixel).value

        #expect(actions.caption?.hasPrefix("Cannot save to ~/Shots: ") == true)
        #expect(pasteboard.png == Self.png)
    }

    @Test
    func `a click shows that the capture is running and the result replaces it`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        let capture: GatedScreenCapture = .init(png: Self.png)
        let actions: ScreenshotActions = actions(sandbox, pasteboard: FakeMacPasteboard(), capture: capture)

        let task: Task<Void, Never> = actions.capture(pixel)
        #expect(actions.caption == "Capturing emulator-5554…")

        capture.open()
        await task.value

        #expect(actions.caption == "Saved Pixel_9-2-20261208-081502.png, copied")
    }

    @Test
    func `a click on a serial that is still being captured starts no second capture`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        let capture: GatedScreenCapture = .init(png: Self.png)
        let pasteboard: FakeMacPasteboard = .init()
        let actions: ScreenshotActions = actions(sandbox, pasteboard: pasteboard, capture: capture)

        let first: Task<Void, Never> = actions.capture(pixel)
        let second: Task<Void, Never> = actions.capture(pixel)
        capture.open()
        await first.value
        await second.value

        #expect(capture.captures == 1)
        #expect(pasteboard.writes == 1)
        #expect(sandbox.files.count == 1)
    }

    @Test
    func `once a capture ended the same serial can be captured again and the file is not overwritten`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        let actions: ScreenshotActions = actions(sandbox, pasteboard: FakeMacPasteboard(), capture: FakeScreenCapture(result: .success(Self.png)))

        await actions.capture(pixel).value
        await actions.capture(pixel).value

        #expect(sandbox.files == ["Pixel_9-2-20261208-081502-2.png", "Pixel_9-2-20261208-081502.png"])
        #expect(actions.caption == "Saved Pixel_9-2-20261208-081502-2.png, copied")
    }

    @Test
    func `the file is named after the device, never the lease label`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        let slot: Slot = .mock(serial: "emulator-5556", model: "Pixel_9", state: .leased, lease: .mock(label: "you"), windowed: true, instance: 3)
        let actions: ScreenshotActions = actions(sandbox, pasteboard: FakeMacPasteboard(), capture: FakeScreenCapture(result: .success(Self.png)))

        await actions.capture(.init(slot: slot, pool: [])).value

        #expect(sandbox.files == ["Pixel_9-3-20261208-081502.png"])
    }

    @Test
    func `a device row without a model is named after its serial`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        let actions: ScreenshotActions = actions(sandbox, pasteboard: FakeMacPasteboard(), capture: FakeScreenCapture(result: .success(Self.png)))

        await actions.capture(.init(device: .mock(serial: "192.168.1.20:5555", model: nil))).value

        #expect(sandbox.files == ["192.168.1.20_5555-20261208-081502.png"])
    }

    @Test
    func `the next click replaces the previous caption`() async throws {
        let sandbox: ScreenshotSandbox = try .init()
        defer { sandbox.remove() }
        let failure: ScreenCaptureError = .timedOut(tool: "adb")
        let actions: ScreenshotActions = actions(sandbox, pasteboard: FakeMacPasteboard(), capture: FakeScreenCapture(result: .failure(failure)))
        await actions.capture(pixel).value
        #expect(actions.caption == "adb timed out")

        let task: Task<Void, Never> = actions.capture(.init(device: .mock(serial: "b")))
        #expect(actions.caption == "Capturing b…")
        await task.value
    }
}
