enum AdbServerError: Error, CustomStringConvertible, Equatable {
    case timedOut
    case failed(line: String)

    var description: String {
        switch self {
        case .timedOut: "adb restart timed out"
        case let .failed(line): line
        }
    }
}
