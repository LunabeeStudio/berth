import BerthCore
import Foundation

struct AndroidUIHierarchySource: UIHierarchySource {
    private static let closingTag: String = "</hierarchy>"

    private let serial: String
    private let adb: String
    private let runner: any CommandRunner

    init(serial: String, adb: String = Config.defaultADBPath(), runner: any CommandRunner = SystemCommandRunner()) {
        self.serial = serial
        self.adb = adb
        self.runner = runner
    }

    func xml() async throws -> String {
        let result: ShellResult = try await runner.run(adb, Self.arguments(serial: serial), timeout: .seconds(15))
        if result.timedOut { throw ScreenshotError.dumpFailed("adb timed out") }
        guard
            result.status == 0,
            let end = result.stdout.range(of: Self.closingTag)
        else {
            throw ScreenshotError.dumpFailed(result.firstOutputLine ?? "adb exited with status \(result.status)")
        }
        return String(result.stdout[..<end.upperBound])
    }

    static func arguments(serial: String) -> [String] {
        ["-s", serial, "exec-out", "uiautomator", "dump", "/dev/tty"]
    }
}
