public struct ScreenshotRect: Sendable, Equatable, Hashable, Codable {
    public let x: Int
    public let y: Int
    public let width: Int
    public let height: Int

    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public func padded(by padding: Int) -> ScreenshotRect {
        .init(x: x - padding, y: y - padding, width: width + 2 * padding, height: height + 2 * padding)
    }

    /// - Returns: the part of the rect inside a `width`×`height` screen, `nil` when nothing is left.
    public func clamped(toWidth screenWidth: Int, height screenHeight: Int) -> ScreenshotRect? {
        let minX: Int = max(x, 0)
        let minY: Int = max(y, 0)
        let maxX: Int = min(x + width, screenWidth)
        let maxY: Int = min(y + height, screenHeight)
        guard maxX > minX, maxY > minY else { return nil }
        return .init(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}
