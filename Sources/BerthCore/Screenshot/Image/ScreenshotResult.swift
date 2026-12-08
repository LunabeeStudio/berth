import Foundation

public struct ScreenshotResult: Sendable {
    public let data: Data
    public let format: ScreenshotFormat
    public let width: Int
    public let height: Int
    public let deviceWidth: Int
    public let deviceHeight: Int
    /// Output pixels per device pixel.
    public let scale: Double
    /// Device pixels, after clamping.
    public let rect: ScreenshotRect

    public var bytes: Int { data.count }
}
