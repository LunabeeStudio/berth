import Foundation
import Testing

@testable import BerthCore
@testable import berth

@Suite
struct ScreenshotFlowTests {
    private static let moment: Date = .init(timeIntervalSince1970: 1_796_716_502)

    private static func flow(
        width: Int = 1080,
        height: Int = 2400,
        xml: String = UIAutomatorDumpTests.sample
    ) -> ScreenshotFlow {
        .init(
            capture: { _ in FakeScreenCapture(png: ScreenshotImage.mockPNG(width: width, height: height)) },
            hierarchy: { _ in FakeUIHierarchySource(result: .success(xml)) },
            now: { moment }
        )
    }

    private static func leased(_ model: String = "Pixel_9", label: String? = "BERTH-26") throws -> LeasedSlot {
        let serial: String = model == "Pixel_9" ? "emulator-5554" : "UDID-1"
        let snapshot: StateSnapshot = .single(serial: serial, model: model, state: .leased, label: label)
        return try LeasedSlotResolver.resolve(serial: serial, in: snapshot)
    }

    private static func folder() throws -> URL {
        let url: URL = FileManager.default.temporaryDirectory.appending(path: "berth-flow-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url.standardizedFileURL
    }

    private static func run(
        _ flow: ScreenshotFlow,
        _ leased: LeasedSlot,
        area: ScreenshotArea = .full,
        maxSize: Int = 1568,
        format: ScreenshotFormat = .png,
        into folder: URL
    ) async throws -> ScreenshotReport {
        try await flow.run(leased, area: area, maxSize: maxSize, format: format, destination: .init(output: folder.path))
    }

    @Test
    func `full screen is scaled to the agent limit and written under the lease label`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let report: ScreenshotReport = try await Self.run(Self.flow(), Self.leased(), into: folder)

        #expect(report.url.deletingLastPathComponent().path == folder.path)
        #expect(report.url.lastPathComponent.hasPrefix("BERTH-26-"))
        #expect(report.url.pathExtension == "png")
        #expect(report.result.width == 706)
        #expect(report.result.height == 1568)
        #expect(try Data(contentsOf: report.url) == report.result.data)
        #expect(report.notices.isEmpty)
    }

    @Test
    func `without a lease label the file is named after the device`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let report: ScreenshotReport = try await Self.run(Self.flow(), Self.leased(label: nil), into: folder)

        #expect(report.url.lastPathComponent.hasPrefix("Pixel_9-1-"))
    }

    @Test
    func `two captures in the same second get different names`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let leased: LeasedSlot = try Self.leased()

        let first: ScreenshotReport = try await Self.run(Self.flow(), leased, into: folder)
        let second: ScreenshotReport = try await Self.run(Self.flow(), leased, into: folder)

        #expect(first.url != second.url)
        #expect(second.url.lastPathComponent.hasSuffix("-2.png"))
    }

    @Test
    func `rect crops device pixels and tags the name`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let report: ScreenshotReport = try await Self.run(
            Self.flow(),
            Self.leased(),
            area: .rect(.init(x: 0, y: 0, width: 540, height: 1200)),
            maxSize: 0,
            into: folder
        )

        #expect(report.result.width == 540)
        #expect(report.result.height == 1200)
        #expect(report.url.lastPathComponent.hasSuffix("-rect.png"))
    }

    @Test
    func `rect fully outside the screen fails`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        await #expect(throws: ScreenshotImageError.emptyRect) {
            try await Self.run(Self.flow(), Self.leased(), area: .rect(.init(x: 2000, y: 0, width: 10, height: 10)), into: folder)
        }
    }

    @Test
    func `element crops to its bounds and tags the name with the id`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let report: ScreenshotReport = try await Self.run(
            Self.flow(),
            Self.leased(),
            area: .element(id: "com.app:id/login", padding: 0),
            maxSize: 0,
            into: folder
        )

        #expect(report.result.rect == ScreenshotRect(x: 108, y: 1200, width: 864, height: 156))
        #expect(report.url.lastPathComponent.hasSuffix("-login.png"))
    }

    @Test
    func `padding grows the element box and is clamped to the screen`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let report: ScreenshotReport = try await Self.run(
            Self.flow(),
            Self.leased(),
            area: .element(id: "content", padding: 100),
            maxSize: 0,
            into: folder
        )

        #expect(report.result.rect == ScreenshotRect(x: 0, y: 0, width: 1080, height: 2400))
    }

    @Test
    func `several matches use the first and say so`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let report: ScreenshotReport = try await Self.run(Self.flow(), Self.leased(), area: .element(id: "login", padding: 0), maxSize: 0, into: folder)

        #expect(report.result.rect.y == 1200)
        #expect(report.notices == ["2 matches for login, used the first"])
    }

    @Test
    func `a missing element fails without writing a file`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        await #expect(throws: ScreenshotError.noElement("nope")) {
            try await Self.run(Self.flow(), Self.leased(), area: .element(id: "nope", padding: 0), into: folder)
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test
    func `a failed dump surfaces its line`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let flow: ScreenshotFlow = .init(
            capture: { _ in FakeScreenCapture(png: ScreenshotImage.mockPNG(width: 10, height: 10)) },
            hierarchy: { _ in FakeUIHierarchySource(result: .failure(.dumpFailed("ERROR: could not get idle state."))) }
        )

        await #expect(throws: ScreenshotError.dumpFailed("ERROR: could not get idle state.")) {
            try await Self.run(flow, Self.leased(), area: .element(id: "login", padding: 0), into: folder)
        }
    }

    @Test
    func `id on a simulator is refused`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        await #expect(throws: ScreenshotError.idIsAndroidOnly) {
            try await Self.run(Self.flow(), Self.leased("iPhone 17"), area: .element(id: "login", padding: 0), into: folder)
        }
    }

    @Test
    func `jpeg is written with the jpg extension`() async throws {
        let folder: URL = try Self.folder()
        defer { try? FileManager.default.removeItem(at: folder) }

        let report: ScreenshotReport = try await Self.run(Self.flow(), Self.leased(), format: .jpeg(quality: 60), into: folder)

        #expect(report.url.pathExtension == "jpg")
        #expect(report.result.data.starts(with: [0xFF, 0xD8]))
    }
}
