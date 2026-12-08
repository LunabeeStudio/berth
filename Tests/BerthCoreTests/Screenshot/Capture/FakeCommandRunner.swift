import Foundation
import Synchronization

@testable import BerthCore

final class FakeCommandRunner: CommandRunner {
    typealias Handler = @Sendable (_ executable: String, _ arguments: [String]) -> ShellResult
    typealias Call = (executable: String, arguments: [String], timeout: Duration)

    private let handler: Handler
    private let recorded: Mutex<[Call]> = .init([])

    var calls: [Call] { recorded.withLock { $0 } }

    init(_ handler: @escaping Handler) {
        self.handler = handler
    }

    func run(_ executable: String, _ arguments: [String], timeout: Duration) async throws -> ShellResult {
        recorded.withLock { $0.append((executable, arguments, timeout)) }
        return handler(executable, arguments)
    }

    static func ok(_ data: Data = .init()) -> ShellResult {
        .init(status: 0, stdout: "", stderr: "", timedOut: false, stdoutData: data)
    }

    static func failure(stderr: String, status: Int32 = 1) -> ShellResult {
        .init(status: status, stdout: "", stderr: stderr, timedOut: false)
    }

    static func hung() -> ShellResult {
        .init(status: 15, stdout: "", stderr: "", timedOut: true)
    }
}
