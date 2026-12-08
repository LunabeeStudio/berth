import Foundation
import Testing

@testable import BerthCore

@Suite
struct ScreenshotNameTests {
    private static let date: Date = {
        var components: DateComponents = .init(year: 2026, month: 12, day: 8, hour: 8, minute: 15, second: 2)
        components.calendar = .current
        return components.date!
    }()

    @Test
    func `lease label wins over the device name`() {
        let name: ScreenshotName = .init(label: "BERTH-26", model: "Pixel_9", instance: 2, date: Self.date)

        #expect(name.fileName == "BERTH-26-20261208-081502.png")
    }

    @Test
    func `device name is the model with the instance`() {
        let name: ScreenshotName = .init(label: nil, model: "Pixel_9", instance: 2, date: Self.date)

        #expect(name.fileName == "Pixel_9-2-20261208-081502.png")
    }

    @Test
    func `device name has no instance when the slot has none`() {
        let name: ScreenshotName = .init(label: nil, model: "iPhone_17", instance: nil, date: Self.date)

        #expect(name.fileName == "iPhone_17-20261208-081502.png")
    }

    @Test
    func `empty label falls back to the device name`() {
        let name: ScreenshotName = .init(label: "", model: "iPhone_17", instance: nil, date: Self.date)

        #expect(name.fileName == "iPhone_17-20261208-081502.png")
    }

    @Test
    func `characters outside the allowed set become underscores`() {
        let name: ScreenshotName = .init(label: "fix login/flow v1.2 é", model: "Pixel_9", instance: nil, date: Self.date)

        #expect(name.fileName == "fix_login_flow_v1.2__-20261208-081502.png")
    }

    @Test
    func `element tag uses the part after id slash`() {
        let name: ScreenshotName = .init(label: "BERTH-26", model: "Pixel_9", instance: nil, date: Self.date, tag: .element(id: "com.app:id/login"))

        #expect(name.fileName == "BERTH-26-20261208-081502-login.png")
    }

    @Test
    func `element tag keeps a bare id and sanitizes it`() {
        let name: ScreenshotName = .init(label: nil, model: "Pixel_9", instance: nil, date: Self.date, tag: .element(id: "login button"))

        #expect(name.fileName == "Pixel_9-20261208-081502-login_button.png")
    }

    @Test
    func `area tag adds rect`() {
        let name: ScreenshotName = .init(label: nil, model: "Pixel_9", instance: nil, date: Self.date, tag: .area)

        #expect(name.fileName == "Pixel_9-20261208-081502-rect.png")
    }

    @Test
    func `jpeg format uses the jpg extension`() {
        let name: ScreenshotName = .init(label: nil, model: "Pixel_9", instance: nil, date: Self.date, format: .jpeg(quality: 80))

        #expect(name.fileName == "Pixel_9-20261208-081502.jpg")
    }

    @Test
    func `taken names get a numeric suffix before the extension`() {
        let folder: URL = .init(fileURLWithPath: "/shots")
        let name: ScreenshotName = .init(label: "BERTH-26", model: "Pixel_9", instance: nil, date: Self.date, tag: .area)
        let taken: Set<String> = ["BERTH-26-20261208-081502-rect.png", "BERTH-26-20261208-081502-rect-2.png"]

        let url: URL = name.url(in: folder) { taken.contains($0.lastPathComponent) }

        #expect(url.path == "/shots/BERTH-26-20261208-081502-rect-3.png")
    }

    @Test
    func `free name is used as is`() {
        let folder: URL = .init(fileURLWithPath: "/shots")
        let name: ScreenshotName = .init(label: nil, model: "Pixel_9", instance: 2, date: Self.date)

        #expect(name.url(in: folder) { _ in false }.path == "/shots/Pixel_9-2-20261208-081502.png")
    }
}
