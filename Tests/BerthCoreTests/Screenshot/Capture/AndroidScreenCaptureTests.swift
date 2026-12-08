import Foundation
import Testing

@testable import BerthCore

@Suite
struct AndroidScreenCaptureTests {
    @Test
    func `captures with adb exec-out screencap on the serial, bounded by 15 seconds`() async throws {
        let runner: FakeCommandRunner = .init { _, _ in FakeCommandRunner.ok(Data([1, 2, 3])) }
        let capture: AndroidScreenCapture = .init(serial: "emulator-5554", adb: "/sdk/adb", runner: runner)

        let data: Data = try await capture.capturePNG()

        let call: FakeCommandRunner.Call = try #require(runner.calls.first)
        #expect(data == Data([1, 2, 3]))
        #expect(call.executable == "/sdk/adb")
        #expect(call.arguments == ["-s", "emulator-5554", "exec-out", "screencap", "-p"])
        #expect(call.timeout == .seconds(15))
    }

    @Test
    func `failure carries adb's own error line`() async {
        let runner: FakeCommandRunner = .init { _, _ in FakeCommandRunner.failure(stderr: "\nerror: device offline\nmore\n") }
        let capture: AndroidScreenCapture = .init(serial: "emulator-5554", adb: "/sdk/adb", runner: runner)

        await #expect(throws: ScreenCaptureError.failed(tool: "adb", line: "error: device offline")) {
            try await capture.capturePNG()
        }
    }

    @Test
    func `failure without output reports the exit status`() async {
        let runner: FakeCommandRunner = .init { _, _ in FakeCommandRunner.failure(stderr: "", status: 7) }
        let capture: AndroidScreenCapture = .init(serial: "emulator-5554", adb: "/sdk/adb", runner: runner)

        await #expect(throws: ScreenCaptureError.failed(tool: "adb", line: "exited with status 7")) {
            try await capture.capturePNG()
        }
    }

    @Test
    func `a hung capture times out`() async {
        let runner: FakeCommandRunner = .init { _, _ in FakeCommandRunner.hung() }
        let capture: AndroidScreenCapture = .init(serial: "emulator-5554", adb: "/sdk/adb", runner: runner)

        await #expect(throws: ScreenCaptureError.timedOut(tool: "adb")) {
            try await capture.capturePNG()
        }
    }

    @Test
    func `empty output is an error`() async {
        let runner: FakeCommandRunner = .init { _, _ in FakeCommandRunner.ok() }
        let capture: AndroidScreenCapture = .init(serial: "emulator-5554", adb: "/sdk/adb", runner: runner)

        await #expect(throws: ScreenCaptureError.empty(tool: "adb")) {
            try await capture.capturePNG()
        }
    }
}
