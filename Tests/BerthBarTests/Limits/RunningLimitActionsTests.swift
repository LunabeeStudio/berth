import Testing

@testable import BerthBar
@testable import BerthCore

@MainActor
@Suite
struct RunningLimitActionsTests {
    private static let limits: RunningLimits = .init(android: 4, ios: 2)

    @Test
    func `quick clicks show and end on the last value`() async {
        let stub: StubActions = .init(failure: nil)
        let actions: RunningLimitActions = .init(actions: stub)

        actions.set(5, for: .android)
        actions.set(6, for: .android)
        let last: Task<Void, Never> = actions.set(7, for: .android)
        #expect(actions.limit(for: .android, in: Self.limits) == 7)
        #expect(actions.limit(for: .ios, in: Self.limits) == 2)
        await last.value

        #expect(stub.limits.last == 7)
        #expect(actions.limit(for: .android, in: Self.limits) == 7)
        actions.snapshotChanged(for: .android)
        #expect(actions.limit(for: .android, in: Self.limits) == 4)
    }

    @Test
    func `a click made while a request fails is still sent`() async throws {
        let stub: StubActions = .init(failure: "connection cut")
        let actions: RunningLimitActions = .init(actions: stub)
        stub.onSetLimit = { @MainActor limit in
            guard limit == 5 else { return }
            actions.set(6, for: .android)
            stub.failure = nil
            throw StubActions.StubError(description: "connection cut")
        }

        await actions.set(5, for: .android).value

        #expect(stub.limits == [5, 6])
        #expect(actions.caption == nil)
        #expect(actions.limit(for: .android, in: Self.limits) == 6)
    }

    @Test
    func `a refused change shows its reason and goes back to the daemon value`() async {
        let actions: RunningLimitActions = .init(actions: StubActions(failure: "disk full"))

        await actions.set(5, for: .ios).value

        #expect(actions.caption == "disk full")
        #expect(actions.limit(for: .ios, in: Self.limits) == 2)
    }
}
