public enum ScreenshotImageError: Error, CustomStringConvertible, Equatable {
    case undecodable
    case emptyRect
    case encodingFailed

    public var description: String {
        switch self {
        case .undecodable: "capture is not a readable image"
        case .emptyRect: "rect is outside the screen"
        case .encodingFailed: "cannot encode the image"
        }
    }
}
