import Synchronization

@testable import BerthCore

final class StubCommandRunner: CommandRunner {
    private let result: ShellResult
    private let recorded: Mutex<[String]> = .init([])

    var arguments: [String] { recorded.withLock { $0 } }

    init(_ result: ShellResult) {
        self.result = result
    }

    func run(_ executable: String, _ arguments: [String], timeout: Duration) async throws -> ShellResult {
        recorded.withLock { $0 = arguments }
        return result
    }
}
