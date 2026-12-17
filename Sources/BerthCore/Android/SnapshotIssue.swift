import Foundation

/// An AVD whose clean snapshot the emulator refuses to load, usually after an emulator or system image update.
public struct SnapshotIssue: Codable, Sendable, Hashable, Identifiable {
    public enum Status: String, Codable, Sendable {
        case stale, rebuilding, failed

        public init(from decoder: any Decoder) throws {
            let raw: String = try decoder.singleValueContainer().decode(String.self)
            self = Status(rawValue: raw) ?? .stale
        }
    }

    public var avd: String
    public var status: Status
    /// Why the rebuild failed.
    public var reason: String?

    public var id: String { avd }

    public var notice: String {
        switch status {
        case .stale: "\(avd): stale snapshot, slow cold boots; berth rebuilds it once the AVD is free"
        case .rebuilding: "\(avd): rebuilding stale snapshot, about a minute"
        case .failed: "\(avd): stale snapshot, rebuild failed (\(reason ?? "unknown error")); fix: run `berth prepare \(avd)`"
        }
    }

    public init(avd: String, status: Status, reason: String? = nil) {
        self.avd = avd
        self.status = status
        self.reason = reason
    }
}

extension SnapshotIssue {
    static func mock(avd: String = "Pixel_9", status: Status = .stale, reason: String? = nil) -> SnapshotIssue {
        .init(avd: avd, status: status, reason: reason)
    }
}
