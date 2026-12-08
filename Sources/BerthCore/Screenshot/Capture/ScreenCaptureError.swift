public enum ScreenCaptureError: Error, CustomStringConvertible, Equatable {
    case failed(tool: String, line: String)
    case timedOut(tool: String)
    case empty(tool: String)

    public var description: String {
        switch self {
        case let .failed(tool, line): "\(tool): \(line)"
        case let .timedOut(tool): "\(tool) timed out"
        case let .empty(tool): "\(tool) returned no image"
        }
    }

    static func check(_ result: ShellResult, tool: String) throws {
        if result.timedOut { throw ScreenCaptureError.timedOut(tool: tool) }
        guard result.status == 0 else {
            throw ScreenCaptureError.failed(tool: tool, line: result.firstOutputLine ?? "exited with status \(result.status)")
        }
    }
}
