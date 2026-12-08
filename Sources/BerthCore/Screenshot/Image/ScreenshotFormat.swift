public enum ScreenshotFormat: Sendable, Equatable {
    case png
    case jpeg(quality: Int)

    public static let defaultJPEGQuality: Int = 80

    public var fileExtension: String {
        switch self {
        case .png: "png"
        case .jpeg: "jpg"
        }
    }
}
