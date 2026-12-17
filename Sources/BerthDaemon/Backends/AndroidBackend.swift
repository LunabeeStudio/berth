import BerthCore
import Foundation

public enum BackendError: Error, CustomStringConvertible {
    case exited(String)
    case bootTimeout(String)
    case command(String, String)

    public var description: String {
        switch self {
        case let .exited(serial): "\(serial): emulator process exited during boot"
        case let .bootTimeout(serial): "\(serial): boot timed out"
        case let .command(command, output):
            [command + " failed", output.trimmingCharacters(in: .whitespacesAndNewlines)].filter { !$0.isEmpty }.joined(separator: ": ")
        }
    }
}

public final class AndroidBackend: DeviceBackend {
    public let adb: String
    public let emulator: String
    public let snapshotName: String
    let bootTimeout: Duration

    public static let firstPort = 5554
    public static let lastPort = 5680

    public init(config: Config) {
        let sdk = config.resolvedSDKRoot
        adb = "\(sdk)/platform-tools/adb"
        emulator = config.emulatorPath
        snapshotName = config.snapshotName
        bootTimeout = .seconds(config.bootTimeoutSeconds)
    }

    public static func port(of serial: String) -> Int? {
        serial.split(separator: "-").last.flatMap { Int($0) }
    }

    public func nextSerial(model: String, taken: Set<String>) -> String? {
        stride(from: Self.firstPort, through: Self.lastPort, by: 2)
            .map { "emulator-\($0)" }
            .first { !taken.contains($0) }
    }

    static func log(of serial: String) -> URL {
        Paths.logs.appending(path: "\(serial).log")
    }

    static func launchArguments(model: String, port: Int, windowed: Bool, snapshot: String?) -> [String] {
        var arguments: [String] = ["-avd", model, "-port", String(port), "-read-only"]
        if !windowed { arguments.append("-no-window") }
        arguments += ["-no-boot-anim", "-no-audio"]
        arguments += snapshot.map { ["-snapshot", $0, "-no-snapshot-save"] } ?? ["-no-snapshot"]
        return arguments
    }

    public func launch(serial: String, model: String, windowed: Bool) async throws -> Int32? {
        guard let port = Self.port(of: serial) else { throw BackendError.command("launch", "bad serial \(serial)") }
        let hasSnapshot: Bool = hasCleanSnapshot(model: model)
        if !hasSnapshot {
            Log.info("\(model): no '\(snapshotName)' snapshot, cold booting (run `berth prepare \(model)` for fast resets)")
        }
        let arguments: [String] = Self.launchArguments(model: model, port: port, windowed: windowed, snapshot: hasSnapshot ? snapshotName : nil)
        return try Spawn.detached(emulator, arguments, log: Self.log(of: serial))
    }

    public func waitReady(serial: String, pid: Int32?) async throws {
        try await waitReady(serial: serial, pid: pid, timeout: bootTimeout)
    }

    public func waitReady(serial: String, pid: Int32?, timeout: Duration) async throws {
        let deadline = ContinuousClock.now + timeout
        while ContinuousClock.now < deadline {
            if let pid, !isProcessAlive(pid) { throw BackendError.exited(serial) }
            let result = try? await Shell.run(adb, ["-s", serial, "shell", "getprop", "sys.boot_completed"], timeout: .seconds(10))
            if result?.trimmedOutput == "1" { return }
            try await Task.sleep(for: .seconds(2))
        }
        throw BackendError.bootTimeout(serial)
    }

    /// `snapshot load` is refused under -read-only, but a restart discards every write and boots from the clean snapshot in seconds.
    public func reset(serial: String, model: String, pid: Int32?, windowed: Bool) async throws -> Int32? {
        await shutdown(serial: serial, pid: pid)
        let newPID = try await launch(serial: serial, model: model, windowed: windowed)
        try await waitReady(serial: serial, pid: newPID)
        return newPID
    }

    public func shutdown(serial: String, pid: Int32?) async {
        _ = try? await Shell.run(adb, ["-s", serial, "emu", "kill"], timeout: .seconds(15))
        guard let pid else { return }
        for _ in 0..<40 {
            if !isProcessAlive(pid) { return }
            try? await Task.sleep(for: .milliseconds(500))
        }
        kill(pid, SIGTERM)
        try? await Task.sleep(for: .seconds(3))
        if isProcessAlive(pid) { kill(pid, SIGKILL) }
    }

    public func liveSerials() async -> Set<String>? {
        await listing()?.live
    }

    public func listing() async -> DeviceListing? {
        guard let result = try? await Shell.run(adb, ["devices", "-l"], timeout: .seconds(10)), result.succeeded else { return nil }
        return DeviceListing.parse(adbDevices: result.stdout)
    }

    public func isProcessAlive(_ pid: Int32) -> Bool {
        ProcessInspector.isProcessAlive(pid)
    }

    public func isEmulatorProcess(_ pid: Int32, startedBefore date: Date) -> Bool {
        guard let details = ProcessInspector.details(of: pid) else { return false }
        let isEmulator: Bool = details.name.hasPrefix("qemu-system") || details.name.hasPrefix("emulator")
        return isEmulator && details.startTime < date.timeIntervalSince1970
    }

    public func avdName(serial: String) async -> String? {
        guard let result = try? await Shell.run(adb, ["-s", serial, "emu", "avd", "name"], timeout: .seconds(10)), result.succeeded else { return nil }
        return result.stdout.split(whereSeparator: \.isNewline).first.map { $0.trimmingCharacters(in: .whitespaces) }
    }

    public func snapshotLoad(serial: String) -> SnapshotLoad? {
        SnapshotLoad.read(log: Self.log(of: serial), snapshot: snapshotName)
    }

    public func hasCleanSnapshot(model: String) -> Bool {
        AVDCatalog.hasSnapshot(snapshotName, model: model)
    }
}
