import Testing

@testable import BerthCore
@testable import berth

@Suite
struct AndroidUIHierarchySourceTests {
    private static func source(_ result: ShellResult) -> AndroidUIHierarchySource {
        .init(serial: "emulator-5554", adb: "/sdk/adb", runner: StubCommandRunner(result))
    }

    @Test
    func `stops the android layout server, dumps the hierarchy to the tty and drops adb's trailing line`() async throws {
        let output: String = "<?xml version='1.0'?><hierarchy rotation=\"0\"></hierarchy>UI hierarchy dumped to: /dev/tty"
        let runner: StubCommandRunner = .init(.init(status: 0, stdout: output, stderr: "", timedOut: false))
        let source: AndroidUIHierarchySource = .init(serial: "emulator-5554", adb: "/sdk/adb", runner: runner)

        let xml: String = try await source.xml()

        #expect(xml == "<?xml version='1.0'?><hierarchy rotation=\"0\"></hierarchy>")
        #expect(runner.calls == [
            ["-s", "emulator-5554", "shell", "am", "force-stop", "com.android.cli.interact.instrumentation"],
            ["-s", "emulator-5554", "exec-out", "uiautomator", "dump", "/dev/tty"]
        ])
    }

    @Test
    func `a failed dump carries adb's own line`() async {
        let source: AndroidUIHierarchySource = Self.source(.init(status: 1, stdout: "", stderr: "error: device offline\n", timedOut: false))

        await #expect(throws: ScreenshotError.dumpFailed("error: device offline")) {
            try await source.xml()
        }
    }

    @Test
    func `uiautomator error text on a zero exit is a failure`() async {
        let source: AndroidUIHierarchySource = Self.source(.init(status: 0, stdout: "ERROR: could not get idle state.\n", stderr: "", timedOut: false))

        await #expect(throws: ScreenshotError.dumpFailed("ERROR: could not get idle state.")) {
            try await source.xml()
        }
    }

    @Test
    func `a hung dump times out`() async {
        let source: AndroidUIHierarchySource = Self.source(.init(status: 15, stdout: "", stderr: "", timedOut: true))

        await #expect(throws: ScreenshotError.dumpFailed("adb timed out")) {
            try await source.xml()
        }
    }
}
