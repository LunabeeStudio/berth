enum ScreenshotError: Error, Equatable, CustomStringConvertible {
    case idIsAndroidOnly
    case noElement(String)
    case dumpFailed(String)
    case cannotWrite(path: String, reason: String)

    var description: String {
        switch self {
        case .idIsAndroidOnly: "--id is Android only"
        case let .noElement(id): "no element \(id) on screen"
        case let .dumpFailed(line): line
        case let .cannotWrite(path, reason): "cannot write \(path): \(reason)"
        }
    }
}
