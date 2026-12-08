import BerthCore
import Foundation

enum ScreenshotOutput {
    private struct Payload: Encodable {
        let path: String
        let format: String
        let width: Int
        let height: Int
        let deviceWidth: Int
        let deviceHeight: Int
        let scale: Double
        let rect: ScreenshotRect
        let bytes: Int
    }

    /// - Returns: the absolute path alone, or one JSON line with the capture details.
    static func render(_ report: ScreenshotReport, json: Bool) throws -> String {
        guard json else { return report.url.path }
        let result: ScreenshotResult = report.result
        let payload: Payload = .init(
            path: report.url.path,
            format: Self.name(of: result.format),
            width: result.width,
            height: result.height,
            deviceWidth: result.deviceWidth,
            deviceHeight: result.deviceHeight,
            scale: result.scale,
            rect: result.rect,
            bytes: result.bytes
        )
        let encoder: JSONEncoder = .init()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(payload), as: UTF8.self)
    }

    private static func name(of format: ScreenshotFormat) -> String {
        switch format {
        case .png: "png"
        case .jpeg: "jpeg"
        }
    }
}
