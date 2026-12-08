import Foundation

public struct AndroidScreenCapture: ScreenCapture {
    private let serial: String
    private let adb: String
    private let runner: any CommandRunner

    public init(serial: String, adb: String = Config.defaultADBPath(), runner: any CommandRunner = SystemCommandRunner()) {
        self.serial = serial
        self.adb = adb
        self.runner = runner
    }

    public func capturePNG() async throws -> Data {
        let result: ShellResult = try await runner.run(adb, Self.arguments(serial: serial), timeout: Self.timeout)
        try ScreenCaptureError.check(result, tool: "adb")
        guard !result.stdoutData.isEmpty else { throw ScreenCaptureError.empty(tool: "adb") }
        return result.stdoutData
    }

    static func arguments(serial: String) -> [String] {
        ["-s", serial, "exec-out", "screencap", "-p"]
    }
}
