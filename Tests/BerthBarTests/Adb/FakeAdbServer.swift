import Synchronization

@testable import BerthBar

final class FakeAdbServer: AdbServer {
    struct Script: Sendable {
        var killFailure: AdbServerError?
        var startFailure: AdbServerError?
    }

    private struct State {
        var script: Script
        var calls: [String] = []
    }

    private let state: Mutex<State>
    private let gate: AsyncStream<Void>?

    init(_ script: Script = .init(), gate: AsyncStream<Void>? = nil) {
        state = .init(State(script: script))
        self.gate = gate
    }

    var calls: [String] { state.withLock { $0.calls } }

    func update(_ change: (inout Script) -> Void) {
        state.withLock { change(&$0.script) }
    }

    func kill() async throws {
        state.withLock { $0.calls.append("kill") }
        if let gate {
            for await _ in gate { break }
        }
        if let failure = state.withLock({ $0.script.killFailure }) { throw failure }
    }

    func start() async throws {
        state.withLock { $0.calls.append("start") }
        if let failure = state.withLock({ $0.script.startFailure }) { throw failure }
    }
}
