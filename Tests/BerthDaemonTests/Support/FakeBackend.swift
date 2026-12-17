import BerthCore
@testable import BerthDaemon
import Foundation
import Synchronization
import Testing

final class FakeBackend: DeviceBackend {
    private let state = Mutex(State())

    struct Launch: Equatable {
        let serial: String
        let model: String
        let windowed: Bool
    }

    struct State {
        var live: Set<String> = []
        var devices: [PhysicalDevice] = []
        var emulators: [PhysicalDevice] = []
        var avdNames: [String: String] = [:]
        var avdNameCalls: [String] = []
        var failingModels: Set<String> = []
        var failReset = false
        var failListing: Bool = false
        var deadPids: Set<Int32> = []
        var foreignPids: Set<Int32> = []
        var startTimes: [Int32: Date] = [:]
        var holdResets = false
        var holdLaunches: Bool = false
        var holdShutdowns: Bool = false
        var unavailable: [String: String] = [:]
        var resets: [String] = []
        var resetWindowed: [Bool] = []
        var shutdowns: [String] = []
        var launches: [Launch] = []
        var snapshotLoad: SnapshotLoad?
    }

    func setSnapshotLoad(_ load: SnapshotLoad?) { state.withLock { $0.snapshotLoad = load } }
    func snapshotLoad(serial: String) -> SnapshotLoad? { state.withLock { $0.snapshotLoad } }
    func setLive(_ serials: Set<String>) { state.withLock { $0.live = serials } }
    func failBoot(_ model: String) { state.withLock { _ = $0.failingModels.insert(model) } }
    func markUnavailable(_ model: String, reason: String) { state.withLock { $0.unavailable[model] = reason } }
    func unavailableReason(model: String) -> String? { state.withLock { $0.unavailable[model] } }
    func holdShutdowns(_ hold: Bool) { state.withLock { $0.holdShutdowns = hold } }
    func holdLaunches(_ hold: Bool) { state.withLock { $0.holdLaunches = hold } }
    func holdResets(_ hold: Bool) { state.withLock { $0.holdResets = hold } }
    func isLive(_ serial: String) -> Bool { state.withLock { $0.live.contains(serial) } }
    func attach(_ devices: [PhysicalDevice]) { state.withLock { $0.devices = devices } }
    func attachEmulators(_ emulators: [PhysicalDevice], avdNames: [String: String] = [:]) {
        state.withLock {
            $0.emulators = emulators
            $0.avdNames = avdNames
        }
    }
    func failListings() { state.withLock { $0.failListing = true } }
    func start(pid: Int32, at date: Date) { state.withLock { $0.startTimes[pid] = date } }
    func markForeign(pid: Int32) { state.withLock { _ = $0.foreignPids.insert(pid) } }
    func kill(pid: Int32) { state.withLock { _ = $0.deadPids.insert(pid) } }
    func failResets() { state.withLock { $0.failReset = true } }
    func vanish(_ serial: String) { state.withLock { _ = $0.live.remove(serial) } }
    var resets: [String] { state.withLock { $0.resets } }
    var resetWindowed: [Bool] { state.withLock { $0.resetWindowed } }
    var shutdowns: [String] { state.withLock { $0.shutdowns } }
    var launches: [Launch] { state.withLock { $0.launches } }
    var avdNameCalls: [String] { state.withLock { $0.avdNameCalls } }

    func nextSerial(model: String, taken: Set<String>) -> String? {
        if model.hasPrefix("iPhone") {
            return (1...9).map { "UDID-\($0)" }.first { !taken.contains($0) }
        }
        return stride(from: 5554, through: 5600, by: 2).map { "emulator-\($0)" }.first { !taken.contains($0) }
    }

    func launch(serial: String, model: String, windowed: Bool) async throws -> Int32? {
        state.withLock { $0.launches.append(Launch(serial: serial, model: model, windowed: windowed)) }
        while state.withLock({ $0.holdLaunches }) { try await Task.sleep(for: .milliseconds(5)) }
        if state.withLock({ $0.failingModels.contains(model) }) { throw BackendError.exited(serial) }
        state.withLock { _ = $0.live.insert(serial) }
        return nil
    }

    func waitReady(serial: String, pid: Int32?) async throws {}

    func reset(serial: String, model: String, pid: Int32?, windowed: Bool) async throws -> Int32? {
        try state.withLock {
            $0.resets.append(serial)
            $0.resetWindowed.append(windowed)
            if $0.failReset { throw BackendError.exited(serial) }
        }
        while state.withLock({ $0.holdResets }) { try await Task.sleep(for: .milliseconds(5)) }
        state.withLock { _ = $0.live.insert(serial) }
        return pid
    }

    func shutdown(serial: String, pid: Int32?) async {
        while state.withLock({ $0.holdShutdowns }) { try? await Task.sleep(for: .milliseconds(5)) }
        state.withLock {
            $0.shutdowns.append(serial)
            $0.live.remove(serial)
        }
    }

    func liveSerials() async -> Set<String>? { state.withLock { $0.live } }
    func listing() async -> DeviceListing? { state.withLock { $0.failListing ? nil : DeviceListing(live: $0.live, devices: $0.devices, emulators: $0.emulators) } }
    func avdName(serial: String) async -> String? {
        state.withLock {
            $0.avdNameCalls.append(serial)
            return $0.avdNames[serial]
        }
    }
    func isProcessAlive(_ pid: Int32) -> Bool { state.withLock { !$0.deadPids.contains(pid) } }
    func isEmulatorProcess(_ pid: Int32, startedBefore date: Date) -> Bool { state.withLock { !$0.deadPids.contains(pid) && !$0.foreignPids.contains(pid) && ($0.startTimes[pid] ?? .distantPast) < date } }
}
