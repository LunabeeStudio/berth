import Foundation

public struct SimulatorScreenCapture: ScreenCapture {
    private let udid: String
    private let runner: any CommandRunner

    public init(udid: String, runner: any CommandRunner = SystemCommandRunner()) {
        self.udid = udid
        self.runner = runner
    }

    public func capturePNG() async throws -> Data {
        let file: URL = FileManager.default.temporaryDirectory.appending(path: "berth-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: file) }
        let result: ShellResult = try await runner.run("/usr/bin/xcrun", Self.arguments(udid: udid, file: file), timeout: Self.timeout)
        try ScreenCaptureError.check(result, tool: "simctl")
        guard let data = try? Data(contentsOf: file), !data.isEmpty else { throw ScreenCaptureError.empty(tool: "simctl") }
        return data
    }

    static func arguments(udid: String, file: URL) -> [String] {
        ["simctl", "io", udid, "screenshot", file.path]
    }
}
