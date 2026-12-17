import Foundation
import Testing

@testable import BerthDaemon

@Suite
struct SnapshotLoadTests {
    private static let refused: String = """
    INFO         | Android emulator version 37.3.10.0 (build_id 16970787) (CL:N/A)
    INFO         | Loading snapshot 'berth-clean'...
    WARNING      | Snapshot file cannot be used, incompatible version.
    WARNING      | Device 'encrypt' does not have the requested snapshot 'berth-clean'

    WARNING      | Failed to load snapshot 'berth-clean'
    INFO         | Boot completed in 49100 ms

    """
    private static let loaded: String = """
    INFO         | Android emulator version 37.3.10.0 (build_id 16970787) (CL:N/A)
    INFO         | Loading snapshot 'berth-clean'...
    INFO         | Successfully loaded snapshot 'berth-clean' using 742 ms

    """
    private static let cold: String = """
    INFO         | Android emulator version 37.3.10.0 (build_id 16970787) (CL:N/A)
    INFO         | Boot completed in 49100 ms

    """

    @Test
    func `only the last boot of the log counts`() {
        #expect(SnapshotLoad.parse(log: Self.loaded + Self.refused, snapshot: "berth-clean") == .refused)
        #expect(SnapshotLoad.parse(log: Self.refused + Self.loaded, snapshot: "berth-clean") == .loaded)
        #expect(SnapshotLoad.parse(log: Self.refused + Self.cold, snapshot: "berth-clean") == nil)
    }

    @Test
    func `another snapshot name is ignored`() {
        #expect(SnapshotLoad.parse(log: Self.refused, snapshot: "default_boot") == nil)
    }

    @Test
    func `a long log is read from its end`() throws {
        let log: URL = FileManager.default.temporaryDirectory.appending(path: "berth-snapshot-\(UUID().uuidString).log")
        defer { try? FileManager.default.removeItem(at: log) }
        let noise: String = .init(repeating: "INFO         | é noise\n", count: 100_000)
        try Data((Self.loaded + noise + Self.refused).utf8).write(to: log)

        #expect(SnapshotLoad.read(log: log, snapshot: "berth-clean") == .refused)
    }

    @Test
    func `a missing log is unknown`() {
        #expect(SnapshotLoad.read(log: .init(fileURLWithPath: "/nonexistent.log"), snapshot: "berth-clean") == nil)
    }
}
