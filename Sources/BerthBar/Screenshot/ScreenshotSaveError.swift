enum ScreenshotSaveError: Error, CustomStringConvertible, Equatable {
    case folderMissing(path: String)
    case writeFailed(path: String, reason: String)

    var description: String {
        switch self {
        case let .folderMissing(path): "Screenshot folder missing: \(path)"
        case let .writeFailed(path, reason): "Cannot save to \(path): \(reason)"
        }
    }
}
