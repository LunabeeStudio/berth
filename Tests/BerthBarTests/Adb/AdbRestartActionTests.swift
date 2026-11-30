import Testing

@testable import BerthBar

@MainActor
@Suite
struct AdbRestartActionTests {
    @Test
    func `a restart kills the server, then starts it, and shows no caption`() async {
        let server: FakeAdbServer = .init()
        let action: AdbRestartAction = .init(server: server)

        await action.restart().value

        #expect(server.calls == ["kill", "start"])
        #expect(action.caption == nil)
        #expect(!action.isRestarting)
    }

    @Test
    func `a failed start shows adb's error line`() async {
        let server: FakeAdbServer = .init(.init(startFailure: .failed(line: "error: could not install *smartsocket* listener")))
        let action: AdbRestartAction = .init(server: server)

        await action.restart().value

        #expect(action.caption == "error: could not install *smartsocket* listener")
        #expect(!action.isRestarting)
    }

    @Test
    func `a timeout shows adb restart timed out and skips the start`() async {
        let server: FakeAdbServer = .init(.init(killFailure: .timedOut))
        let action: AdbRestartAction = .init(server: server)

        await action.restart().value

        #expect(server.calls == ["kill"])
        #expect(action.caption == "adb restart timed out")
    }

    @Test
    func `a second restart while one runs starts nothing`() async {
        let (gate, release) = AsyncStream.makeStream(of: Void.self)
        let server: FakeAdbServer = .init(gate: gate)
        let action: AdbRestartAction = .init(server: server)

        let first: Task<Void, Never> = action.restart()
        #expect(action.isRestarting)
        await action.restart().value
        release.yield()
        await first.value

        #expect(server.calls == ["kill", "start"])
        #expect(!action.isRestarting)
    }

    @Test
    func `the next restart clears the previous caption`() async {
        let server: FakeAdbServer = .init(.init(startFailure: .failed(line: "error: boom")))
        let action: AdbRestartAction = .init(server: server)
        await action.restart().value
        #expect(action.caption == "error: boom")

        server.update { $0.startFailure = nil }
        await action.restart().value

        #expect(action.caption == nil)
    }
}
