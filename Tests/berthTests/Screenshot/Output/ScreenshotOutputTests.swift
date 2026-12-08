import Foundation
import Testing

@testable import BerthCore
@testable import berth

@Suite
struct ScreenshotOutputTests {
    private static func report() throws -> ScreenshotReport {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 100, height: 200))
        let result: ScreenshotResult = try image.render(rect: .init(x: 0, y: 0, width: 50, height: 100), maxSize: 50)
        return .init(url: URL(fileURLWithPath: "/tmp/berth/screenshots/shot.png"), result: result, notices: [])
    }

    @Test
    func `text output is the absolute path alone`() throws {
        #expect(try ScreenshotOutput.render(Self.report(), json: false) == "/tmp/berth/screenshots/shot.png")
    }

    @Test
    func `json output is one object with every field`() throws {
        let report: ScreenshotReport = try Self.report()

        let line: String = try ScreenshotOutput.render(report, json: true)
        let object: [String: Any] = try #require(JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])

        #expect(!line.contains("\n"))
        #expect(Set(object.keys) == ["path", "format", "width", "height", "deviceWidth", "deviceHeight", "scale", "rect", "bytes"])
        #expect(object["path"] as? String == "/tmp/berth/screenshots/shot.png")
        #expect(object["format"] as? String == "png")
        #expect(object["width"] as? Int == 25)
        #expect(object["height"] as? Int == 50)
        #expect(object["deviceWidth"] as? Int == 100)
        #expect(object["deviceHeight"] as? Int == 200)
        #expect(object["scale"] as? Double == 0.5)
        #expect(object["bytes"] as? Int == report.result.bytes)
        #expect(object["rect"] as? [String: Int] == ["x": 0, "y": 0, "width": 50, "height": 100])
    }
}
