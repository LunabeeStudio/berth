import Foundation
import Synchronization
import Testing

@testable import BerthCore

@Suite
struct SimulatorScreenCaptureTests {
    @Test
    func `captures with simctl io screenshot into a temp file and removes it`() async throws {
        let written: Mutex<String?> = .init(nil)
        let runner: FakeCommandRunner = .init { _, arguments in
            let path: String = arguments.last ?? ""
            FileManager.default.createFile(atPath: path, contents: Data([9, 8, 7]))
            written.withLock { $0 = path }
            return FakeCommandRunner.ok()
        }
        let capture: SimulatorScreenCapture = .init(udid: "UDID-1", runner: runner)

        let data: Data = try await capture.capturePNG()

        let call: FakeCommandRunner.Call = try #require(runner.calls.first)
        let path: String = try #require(written.withLock { $0 })
        #expect(data == Data([9, 8, 7]))
        #expect(call.executable == "/usr/bin/xcrun")
        #expect(call.arguments.dropLast() == ["simctl", "io", "UDID-1", "screenshot"])
        #expect(path.hasSuffix(".png"))
        #expect(call.timeout == .seconds(15))
        #expect(!FileManager.default.fileExists(atPath: path))
    }

    @Test
    func `failure carries simctl's own error line`() async {
        let runner: FakeCommandRunner = .init { _, _ in FakeCommandRunner.failure(stderr: "Invalid device: UDID-1\n") }
        let capture: SimulatorScreenCapture = .init(udid: "UDID-1", runner: runner)

        await #expect(throws: ScreenCaptureError.failed(tool: "simctl", line: "Invalid device: UDID-1")) {
            try await capture.capturePNG()
        }
    }

    @Test
    func `a hung capture times out`() async {
        let runner: FakeCommandRunner = .init { _, _ in FakeCommandRunner.hung() }
        let capture: SimulatorScreenCapture = .init(udid: "UDID-1", runner: runner)

        await #expect(throws: ScreenCaptureError.timedOut(tool: "simctl")) {
            try await capture.capturePNG()
        }
    }

    @Test
    func `no file written is an error`() async {
        let runner: FakeCommandRunner = .init { _, _ in FakeCommandRunner.ok() }
        let capture: SimulatorScreenCapture = .init(udid: "UDID-1", runner: runner)

        await #expect(throws: ScreenCaptureError.empty(tool: "simctl")) {
            try await capture.capturePNG()
        }
    }
}
