import BerthCore

struct SdkAdbServer: AdbServer {
    private let adb: String

    init(adb: String = Config.defaultADBPath()) {
        self.adb = adb
    }

    func kill() async throws {
        let result: ShellResult = try await run("kill-server", timeout: .seconds(15))
        if AdbOutput.reportsNoServer(stdout: result.stdout, stderr: result.stderr) { return }
        try expectSuccess(result)
    }

    func start() async throws {
        try expectSuccess(await run("start-server", timeout: .seconds(30)))
    }

    private func run(_ command: String, timeout: Duration) async throws -> ShellResult {
        let result: ShellResult = try await Shell.run(adb, [command], timeout: timeout)
        if result.timedOut { throw AdbServerError.timedOut }
        return result
    }

    private func expectSuccess(_ result: ShellResult) throws {
        if let line = AdbOutput.failureLine(result) { throw AdbServerError.failed(line: line) }
    }
}
