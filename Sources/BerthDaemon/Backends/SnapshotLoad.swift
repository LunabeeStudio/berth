import Foundation

/// Whether the emulator loaded its snapshot at boot; a refused one only shows in its log, the emulator cold boots instead.
public enum SnapshotLoad: Sendable, Equatable {
    case loaded, refused

    private static let bootBanner: String = "Android emulator version"
    private static let tailLength: UInt64 = 1 << 20

    /// Reads the last boot only: the log is appended to by every boot on the same port.
    static func parse(log: String, snapshot: String) -> SnapshotLoad? {
        let boot: Substring = log.range(of: bootBanner, options: .backwards).map { log[$0.upperBound...] } ?? log[...]
        if boot.contains("Failed to load snapshot '\(snapshot)'") { return .refused }
        if boot.contains("Successfully loaded snapshot '\(snapshot)'") { return .loaded }
        return nil
    }

    static func read(log: URL, snapshot: String) -> SnapshotLoad? {
        guard let handle = try? FileHandle(forReadingFrom: log) else { return nil }
        defer { try? handle.close() }
        guard
            let end = try? handle.seekToEnd(),
            (try? handle.seek(toOffset: end > tailLength ? end - tailLength : 0)) != nil,
            let data = try? handle.readToEnd()
        else {
            return nil
        }
        return parse(log: String(decoding: data, as: UTF8.self), snapshot: snapshot)
    }
}
