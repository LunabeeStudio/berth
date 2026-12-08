import Foundation

public protocol ScreenCapture: Sendable {
    /// - Returns: the full-resolution screen as PNG data.
    /// - Throws: ``ScreenCaptureError`` when the capture tool fails, hangs or returns nothing.
    func capturePNG() async throws -> Data
}

extension ScreenCapture {
    static var timeout: Duration { .seconds(15) }
}
