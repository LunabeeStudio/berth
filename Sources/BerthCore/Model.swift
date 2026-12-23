import Foundation

public struct Owner: Codable, Sendable, Hashable {
    public var pid: Int32
    public var startTime: Double?
    public var name: String

    public init(pid: Int32, startTime: Double?, name: String) {
        self.pid = pid
        self.startTime = startTime
        self.name = name
    }

    public var display: String { "\(name)#\(pid)" }
}

public enum SlotState: String, Codable, Sendable {
    case booting, free, leased, resetting, stopping, preparing

    public init(from decoder: any Decoder) throws {
        let raw: String = try decoder.singleValueContainer().decode(String.self)
        self = SlotState(rawValue: raw) ?? .booting
    }
}

public struct Lease: Codable, Sendable, Hashable {
    public var id: String
    public var owner: Owner
    public var label: String?
    public var grantedAt: Date
    public var expiresAt: Date
    public var acknowledged: Bool
    public var manual: Bool

    public init(id: String, owner: Owner, label: String?, grantedAt: Date, expiresAt: Date, acknowledged: Bool, manual: Bool = false) {
        self.id = id
        self.owner = owner
        self.label = label
        self.grantedAt = grantedAt
        self.expiresAt = expiresAt
        self.acknowledged = acknowledged
        self.manual = manual
    }

    public init(from decoder: any Decoder) throws {
        let container: KeyedDecodingContainer<CodingKeys> = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        owner = try container.decode(Owner.self, forKey: .owner)
        label = try container.decodeIfPresent(String.self, forKey: .label)
        grantedAt = try container.decode(Date.self, forKey: .grantedAt)
        expiresAt = try container.decode(Date.self, forKey: .expiresAt)
        acknowledged = try container.decode(Bool.self, forKey: .acknowledged)
        manual = try container.decodeIfPresent(Bool.self, forKey: .manual) ?? false
    }
}

public struct Slot: Codable, Sendable, Identifiable {
    public var serial: String
    public var model: String
    public var pid: Int32?
    public var state: SlotState
    public var stateSince: Date
    public var lease: Lease?
    public var generation: Int
    public var windowed: Bool
    public var instance: Int?

    public var id: String { serial }
    public var displayName: String { instance.map { "\(model) - \($0)" } ?? model }
    public var isManuallyLeased: Bool { state == .leased && lease?.manual == true }

    public init(
        serial: String,
        model: String,
        pid: Int32?,
        state: SlotState,
        stateSince: Date,
        lease: Lease? = nil,
        generation: Int,
        windowed: Bool = false,
        instance: Int? = nil
    ) {
        self.serial = serial
        self.model = model
        self.pid = pid
        self.state = state
        self.stateSince = stateSince
        self.lease = lease
        self.generation = generation
        self.windowed = windowed
        self.instance = instance
    }

    public init(from decoder: any Decoder) throws {
        let container: KeyedDecodingContainer<CodingKeys> = try decoder.container(keyedBy: CodingKeys.self)
        serial = try container.decode(String.self, forKey: .serial)
        model = try container.decode(String.self, forKey: .model)
        pid = try container.decodeIfPresent(Int32.self, forKey: .pid)
        state = try container.decode(SlotState.self, forKey: .state)
        stateSince = try container.decode(Date.self, forKey: .stateSince)
        lease = try container.decodeIfPresent(Lease.self, forKey: .lease)
        generation = try container.decode(Int.self, forKey: .generation)
        windowed = try container.decodeIfPresent(Bool.self, forKey: .windowed) ?? false
        instance = try container.decodeIfPresent(Int.self, forKey: .instance)
    }
}

public struct WaiterInfo: Codable, Sendable, Identifiable {
    public var id: String
    public var owner: Owner
    public var label: String?
    public var model: String?
    public var enqueuedAt: Date

    public init(id: String, owner: Owner, label: String?, model: String?, enqueuedAt: Date) {
        self.id = id
        self.owner = owner
        self.label = label
        self.model = model
        self.enqueuedAt = enqueuedAt
    }
}

public struct StateSnapshot: Codable, Sendable {
    public var slots: [Slot]
    public var queue: [WaiterInfo]
    /// Sum of `limits`, for clients older than them.
    public var maxRunning: Int
    /// Nil from a daemon older than per-platform limits.
    public var limits: RunningLimits?
    public var pool: [PoolEntry]
    public var generatedAt: Date
    public var adbRestartedAt: Date?
    public var devices: [PhysicalDevice]
    public var iosDevices: [IOSDevice]
    public var snapshotIssues: [SnapshotIssue]

    public init(
        slots: [Slot],
        queue: [WaiterInfo],
        maxRunning: Int,
        limits: RunningLimits? = nil,
        pool: [PoolEntry],
        generatedAt: Date,
        adbRestartedAt: Date? = nil,
        devices: [PhysicalDevice] = [],
        iosDevices: [IOSDevice] = [],
        snapshotIssues: [SnapshotIssue] = []
    ) {
        self.slots = slots
        self.queue = queue
        self.maxRunning = maxRunning
        self.limits = limits
        self.pool = pool
        self.generatedAt = generatedAt
        self.adbRestartedAt = adbRestartedAt
        self.devices = devices
        self.iosDevices = iosDevices
        self.snapshotIssues = snapshotIssues
    }

    public init(from decoder: any Decoder) throws {
        let container: KeyedDecodingContainer<CodingKeys> = try decoder.container(keyedBy: CodingKeys.self)
        slots = try container.decode([Slot].self, forKey: .slots)
        queue = try container.decode([WaiterInfo].self, forKey: .queue)
        maxRunning = try container.decode(Int.self, forKey: .maxRunning)
        limits = try container.decodeIfPresent(RunningLimits.self, forKey: .limits)
        pool = try container.decode([PoolEntry].self, forKey: .pool)
        generatedAt = try container.decode(Date.self, forKey: .generatedAt)
        adbRestartedAt = try container.decodeIfPresent(Date.self, forKey: .adbRestartedAt)
        devices = try container.decodeIfPresent([PhysicalDevice].self, forKey: .devices) ?? []
        iosDevices = try container.decodeIfPresent([IOSDevice].self, forKey: .iosDevices) ?? []
        snapshotIssues = try container.decodeIfPresent([SnapshotIssue].self, forKey: .snapshotIssues) ?? []
    }
}

public struct Grant: Codable, Sendable {
    public var serial: String
    public var model: String
    public var leaseID: String
    public var expiresAt: Date

    public init(serial: String, model: String, leaseID: String, expiresAt: Date) {
        self.serial = serial
        self.model = model
        self.leaseID = leaseID
        self.expiresAt = expiresAt
    }
}

extension String {
    public func numericallyPrecedes(_ other: String) -> Bool {
        compare(other, options: .numeric) == .orderedAscending
    }
}

extension Owner {
    static func mock(pid: Int32 = 1, startTime: Double? = nil, name: String = "test") -> Owner {
        .init(pid: pid, startTime: startTime, name: name)
    }
}

extension Lease {
    static func mock(
        id: String = "lease-1",
        owner: Owner = .mock(),
        label: String? = nil,
        grantedAt: Date = .init(timeIntervalSince1970: 0),
        expiresAt: Date = .init(timeIntervalSince1970: 3600),
        acknowledged: Bool = true,
        manual: Bool = false
    ) -> Lease {
        .init(id: id, owner: owner, label: label, grantedAt: grantedAt, expiresAt: expiresAt, acknowledged: acknowledged, manual: manual)
    }
}

extension Slot {
    static func mock(
        serial: String = "emulator-5554",
        model: String = "Emu",
        pid: Int32? = nil,
        state: SlotState = .free,
        stateSince: Date = .init(timeIntervalSince1970: 0),
        lease: Lease? = nil,
        generation: Int = 1,
        windowed: Bool = false,
        instance: Int? = 1
    ) -> Slot {
        .init(serial: serial, model: model, pid: pid, state: state, stateSince: stateSince, lease: lease, generation: generation, windowed: windowed, instance: instance)
    }
}

extension WaiterInfo {
    static func mock(
        id: String = "waiter-1",
        owner: Owner = .mock(),
        label: String? = nil,
        model: String? = nil,
        enqueuedAt: Date = .init(timeIntervalSince1970: 0)
    ) -> WaiterInfo {
        .init(id: id, owner: owner, label: label, model: model, enqueuedAt: enqueuedAt)
    }
}

extension StateSnapshot {
    static func mock(
        slots: [Slot] = [],
        queue: [WaiterInfo] = [],
        maxRunning: Int = 3,
        limits: RunningLimits? = .init(android: 3, ios: 3),
        pool: [PoolEntry] = [],
        generatedAt: Date = .init(timeIntervalSince1970: 0),
        adbRestartedAt: Date? = nil,
        devices: [PhysicalDevice] = [],
        iosDevices: [IOSDevice] = [],
        snapshotIssues: [SnapshotIssue] = []
    ) -> StateSnapshot {
        .init(
            slots: slots,
            queue: queue,
            maxRunning: maxRunning,
            limits: limits,
            pool: pool,
            generatedAt: generatedAt,
            adbRestartedAt: adbRestartedAt,
            devices: devices,
            iosDevices: iosDevices,
            snapshotIssues: snapshotIssues
        )
    }
}
