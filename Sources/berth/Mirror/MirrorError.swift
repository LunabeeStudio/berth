import BerthCore

enum MirrorError: Error, Equatable, CustomStringConvertible {
    case scrcpyNotFound
    case deviceHubNotFound
    case failed(serial: String, reason: String)

    var description: String {
        switch self {
        case .scrcpyNotFound: ScrcpyMirror.notFoundMessage
        case .deviceHubNotFound: "DeviceHub not found: needs Xcode 27"
        case let .failed(serial, reason): "mirror \(serial) failed: \(reason)"
        }
    }
}
