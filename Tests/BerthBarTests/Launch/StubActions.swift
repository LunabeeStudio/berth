import BerthCore
import Synchronization

@testable import BerthBar

final class StubActions: DaemonActions {
    struct StubError: Error, CustomStringConvertible {
        let description: String
    }

    private let state: Mutex<State>

    private struct State {
        var failure: String?
        var releases: [String] = []
        var prepares: [PrepareRequest] = []
        var limits: [Int] = []
        var onSetLimit: (@Sendable (Int) async throws -> Void)?
    }

    init(failure: String?) {
        state = .init(State(failure: failure))
    }

    var failure: String? {
        get { state.withLock { $0.failure } }
        set { state.withLock { $0.failure = newValue } }
    }

    var releases: [String] { state.withLock { $0.releases } }

    var prepares: [PrepareRequest] { state.withLock { $0.prepares } }

    var onSetLimit: (@Sendable (Int) async throws -> Void)? {
        get { state.withLock { $0.onSetLimit } }
        set { state.withLock { $0.onSetLimit = newValue } }
    }

    var limits: [Int] { state.withLock { $0.limits } }

    func setLimit(_ limit: Int, for platform: Platform) async throws {
        state.withLock { $0.limits.append(limit) }
        try await onSetLimit?(limit)
        if let failure { throw StubError(description: failure) }
    }

    func prepare(_ request: PrepareRequest) async throws {
        state.withLock { $0.prepares.append(request) }
        if let failure { throw StubError(description: failure) }
    }

    func claim(_ request: ClaimRequest) async throws {
        if let failure { throw StubError(description: failure) }
    }

    func release(serial: String) async throws {
        state.withLock { $0.releases.append(serial) }
        if let failure { throw StubError(description: failure) }
    }
}
