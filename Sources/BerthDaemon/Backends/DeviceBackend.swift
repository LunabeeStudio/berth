import BerthCore
import Foundation

public protocol DeviceBackend: Sendable {
    /// Non-nil when no device can ever be provided for `model`, so claims must fail instead of waiting.
    func unavailableReason(model: String) -> String?
    func nextSerial(model: String, taken: Set<String>) -> String?
    func launch(serial: String, model: String, windowed: Bool) async throws -> Int32?
    func waitReady(serial: String, pid: Int32?) async throws
    /// Returns the PID now serving `serial` (a reset may restart the device).
    func reset(serial: String, model: String, pid: Int32?, windowed: Bool) async throws -> Int32?
    func shutdown(serial: String, pid: Int32?) async
    func liveSerials() async -> Set<String>?
    func listing() async -> DeviceListing?
    func avdName(serial: String) async -> String?
    func isProcessAlive(_ pid: Int32) -> Bool
    /// Whether `pid` is an emulator process that started before `date`: a process that started later cannot be the one the pid was saved for.
    func isEmulatorProcess(_ pid: Int32, startedBefore date: Date) -> Bool
    func poolChanged(_ pool: [PoolEntry])
    /// What the last boot of `serial` did with its clean snapshot; nil when it had none or the answer is unknown.
    func snapshotLoad(serial: String) -> SnapshotLoad?
}

public extension DeviceBackend {
    func unavailableReason(model: String) -> String? { nil }
    func poolChanged(_ pool: [PoolEntry]) {}
    func snapshotLoad(serial: String) -> SnapshotLoad? { nil }
    func isEmulatorProcess(_ pid: Int32, startedBefore date: Date) -> Bool { false }
    func avdName(serial: String) async -> String? { nil }
    func listing() async -> DeviceListing? { await liveSerials().map { DeviceListing(live: $0) } }
}
