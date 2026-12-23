import BerthCore
import Foundation

public actor Broker {
    struct Waiter {
        let id: String
        let conn: UUID
        let request: ClaimRequest
        let enqueuedAt: Date
        let sink: AsyncStream<Event>.Continuation
        var lastPosition: Int?
    }

    private enum PrepareOutcome {
        case saved
        case failed(String)
        case cancelled
    }

    private struct PrepareClient {
        let conn: UUID
        let sink: AsyncStream<Event>.Continuation
    }

    private struct ReplacementMark {
        let slowSince: Date
        let replacement: String
        let replacementSince: Date
    }

    static let missedTicksBeforeVanished = 3
    static let bootFailuresBeforeBroken = 3
    static let brokenCooldown: TimeInterval = 600
    static let slowTransition: TimeInterval = 60
    static let restoreListingAttempts: Int = 3
    static let rebuildSettleSeconds: Int = 20

    private var config: Config
    private let backend: any DeviceBackend
    private let preparer: (any AVDPreparing)?
    private let configURL: URL
    private let store: StateStore?
    private let now: @Sendable () -> Date
    private let ownerAlive: @Sendable (Owner) -> Bool
    private let adbServerPid: @Sendable () async -> Int32?
    private let listingRetryDelay: Duration
    private let iosSource: (any IOSDeviceSource)?

    private var slots: [String: Slot] = [:]
    private var waiters: [Waiter] = []
    private var watchers: [UUID: AsyncStream<Event>.Continuation] = [:]
    private var unacknowledged: [UUID: Set<String>] = [:]
    private var externalSerials: Set<String> = []
    private var devices: [PhysicalDevice] = []
    private var iosDevices: [IOSDevice] = []
    private var avdNames: [String: String?] = [:]
    private var missedTicks: [String: Int] = [:]
    private var bootFailures: [String: Int] = [:]
    private var brokenUntil: [String: Date] = [:]
    private var replacedSlowSlots: [String: ReplacementMark] = [:]
    private var shutdownTasks: [String: Task<Void, Never>] = [:]
    private var prepareTasks: [String: Task<Void, Never>] = [:]
    private var prepareConns: [UUID: String] = [:]
    private var snapshotIssues: [String: SnapshotIssue] = [:]
    /// AVDs rebuilt by berth whose new snapshot has not loaded yet: a second refusal is a failure, not another rebuild.
    private var unverifiedRebuilds: Set<String> = []
    private var generationCounter = 0
    private var adbRestartDetector: AdbRestartDetector = .init()
    private var adbRestartedAt: Date?

    public init(
        config: Config,
        backend: any DeviceBackend,
        preparer: (any AVDPreparing)? = nil,
        configURL: URL = Paths.config,
        store: StateStore? = nil,
        now: @escaping @Sendable () -> Date = { Date() },
        ownerAlive: @escaping @Sendable (Owner) -> Bool = ProcessInspector.isAlive,
        adbServerPid: @escaping @Sendable () async -> Int32? = { nil },
        listingRetryDelay: Duration = .milliseconds(500),
        iosDevices iosSource: (any IOSDeviceSource)? = nil
    ) {
        self.config = config
        self.backend = backend
        self.preparer = preparer
        self.configURL = configURL
        self.store = store
        self.now = now
        self.ownerAlive = ownerAlive
        self.adbServerPid = adbServerPid
        self.listingRetryDelay = listingRetryDelay
        self.iosSource = iosSource
    }

    // region Requests

    public func claim(_ request: ClaimRequest, conn: UUID, sink: AsyncStream<Event>.Continuation) {
        if request.isWindowed {
            guard
                let model = request.model,
                request.resolvedPlatform == .android,
                config.models(for: .android).contains(model)
            else {
                sink.yield(.failure("windowed launch needs an Android pool AVD"))
                return
            }
        }
        let platform = request.resolvedPlatform
        let models = config.models(for: platform)
        guard !models.isEmpty else {
            sink.yield(.failure("the pool has no \(platform) entries: add them to \(Paths.config.path) and run `berth daemon stop`"))
            return
        }
        if let model = request.model {
            guard models.contains(model) else {
                sink.yield(.failure("\(platform.deviceKind) '\(model)' is not in the pool (\(models.joined(separator: ", ")))"))
                return
            }
            if let reason = backend.unavailableReason(model: model) {
                sink.yield(.failure("\(model) is unavailable: \(reason)"))
                return
            }
            if isBroken(model) {
                sink.yield(.failure("\(platform.deviceKind) '\(model)' failed to boot repeatedly; see \(Paths.logs.path)"))
                return
            }
        }
        let reasons = models.compactMap { backend.unavailableReason(model: $0) }
        if request.model == nil, let reason = reasons.first, reasons.count == models.count {
            sink.yield(.failure("no \(platform) device is available: \(reason)"))
            return
        }
        waiters.append(Waiter(id: Self.shortID(), conn: conn, request: request, enqueuedAt: now(), sink: sink))
        if platform == .android, let notice = adbNotice() { sink.yield(.ok(notice)) }
        for issue in snapshotIssues.values.sorted(by: { $0.avd < $1.avd }) where candidateModels(for: request).contains(issue.avd) {
            sink.yield(.ok(issue.notice))
        }
        schedule()
    }

    public func prepare(_ request: PrepareRequest, conn: UUID, sink: AsyncStream<Event>.Continuation) async {
        let avd: String = request.avd
        guard let preparer else {
            sink.yield(.failure("prepare is not available"))
            return
        }
        if config.entry(for: avd)?.platform == .ios {
            sink.yield(.failure("'\(avd)' is an iOS simulator; berth erases simulators on release, so prepare is Android-only"))
            return
        }
        guard await preparer.knownAVDs().contains(avd) else {
            sink.yield(.failure("unknown AVD '\(avd)'"))
            return
        }
        let live: Set<String> = (await backend.liveSerials() ?? []).union(await preparer.liveSerials())
        for serial in live.sorted() where slots[serial] == nil {
            if await preparer.avdName(serial: serial) == avd {
                sink.yield(.failure("\(avd) is already running as \(serial); close it first"))
                return
            }
        }
        let instances: [Slot] = slots.values.filter { $0.model == avd }.sorted { $0.serial.numericallyPrecedes($1.serial) }
        if let busy = instances.first(where: { $0.state != .free }) {
            let holder: String = busy.state == .leased ? "leased by \(busy.lease?.owner.display ?? "an agent")" : busy.state.rawValue
            sink.yield(.failure("\(avd) is in use: \(busy.serial) \(holder)"))
            return
        }
        let taken: Set<String> = Set(slots.keys).union(externalSerials).union(live)
        guard let serial = backend.nextSerial(model: avd, taken: taken) else {
            sink.yield(.failure("no free emulator port"))
            return
        }
        startPrepare(avd, with: preparer, serial: serial, settle: request.settle, client: .init(conn: conn, sink: sink))
        schedule()
    }

    /// Stops every instance of `avd`, then prepares it on `serial`; a nil `client` is berth rebuilding a stale snapshot.
    private func startPrepare(_ avd: String, with preparer: any AVDPreparing, serial: String, settle: Int, client: PrepareClient?) {
        for instance in slots.values where instance.model == avd { beginStop(instance.serial, reason: "preparing \(avd)") }
        let generation: Int = nextGeneration()
        slots[serial] = Slot(serial: serial, model: avd, pid: nil, state: .preparing, stateSince: now(), generation: generation)
        if let client { prepareConns[client.conn] = serial }
        Log.info("\(serial): preparing \(avd)")
        prepareTasks[serial] = Task {
            var outcome: PrepareOutcome = .saved
            do {
                try await self.waitForStops(of: avd)
                try await preparer.prepare(avd: avd, serial: serial, settle: settle) { client?.sink.yield(.progress($0)) }
            } catch {
                outcome = Task.isCancelled ? .cancelled : .failed("\(error)")
            }
            self.prepareFinished(serial: serial, generation: generation, avd: avd, client: client, outcome: outcome)
        }
    }

    public func acknowledge(lease: String, conn: UUID) {
        unacknowledged[conn]?.remove(lease)
        guard let serial = slots.values.first(where: { $0.lease?.id == lease })?.serial else { return }
        slots[serial]?.lease?.acknowledged = true
        changed()
    }

    public func release(_ target: String) -> Event {
        guard let slot = resolve(target) else { return .failure("no emulator matches '\(target)'") }
        guard slot.state == .leased, let lease = slot.lease else { return .failure("\(slot.serial) is not leased (\(slot.state.rawValue))") }
        Log.info("\(slot.serial): released by \(lease.owner.display)")
        if slot.isManuallyLeased {
            slots[slot.serial]?.state = .free
            slots[slot.serial]?.stateSince = now()
            slots[slot.serial]?.lease = nil
            schedule()
            guard slots[slot.serial]?.state != .stopping else { return .ok("released \(slot.serial); it stops, there is no room left for it") }
            return .ok("released \(slot.serial); it stays running, free for the next claim")
        }
        beginReset(slot.serial)
        return .ok("released \(slot.serial)")
    }

    public func renew(_ target: String, ttl: Int?) -> Event {
        guard let slot = resolve(target), slot.state == .leased, slot.lease != nil else { return .failure("no leased emulator matches '\(target)'") }
        guard !slot.isManuallyLeased else { return .failure("\(slot.serial) is yours from the menu bar and never expires") }
        let expiry = now().addingTimeInterval(TimeInterval(ttl ?? config.defaultTTLSeconds))
        slots[slot.serial]?.lease?.expiresAt = expiry
        changed()
        return .ok("\(slot.serial) leased until \(expiry.formatted(date: .omitted, time: .shortened))")
    }

    public func stop(_ target: String) -> Event {
        guard let slot = resolve(target) else { return .failure("no emulator matches '\(target)'") }
        beginStop(slot.serial, reason: "stopped on request")
        return .ok("stopping \(slot.serial)")
    }

    public func stopAll() -> Event {
        for waiter in waiters { waiter.sink.yield(.failure("all emulators were stopped by `berth stop-all`")) }
        waiters.removeAll()
        let serials: [String] = slots.values.filter { !$0.isManuallyLeased }.map(\.serial).sorted { $0.numericallyPrecedes($1) }
        for serial in serials { beginStop(serial, reason: "stop-all") }
        changed()
        return .ok(serials.isEmpty ? "nothing running" : "stopping \(serials.joined(separator: ", "))")
    }

    /// Saved before it is applied, so a restart never brings back another limit than the one in use.
    public func setLimit(_ limit: Int, for platform: Platform) -> Event {
        guard limit >= RunningLimits.minimum else { return .failure("the \(platform.displayName) limit must be at least \(RunningLimits.minimum)") }
        do {
            try Config.setLimit(limit, for: platform, at: configURL)
        } catch {
            return .failure("cannot save the limit in \(configURL.path): \(error.localizedDescription)")
        }
        config.limits[platform] = limit
        Log.info("\(platform.displayName) limit set to \(limit)")
        schedule()
        return .ok("\(platform.displayName) limit set to \(limit)")
    }

    public func watch(conn: UUID, sink: AsyncStream<Event>.Continuation) {
        watchers[conn] = sink
        sink.yield(.state(snapshot()))
    }

    /// A claim whose client disconnected before acknowledging the grant goes back to the pool.
    public func connectionClosed(_ conn: UUID) {
        watchers[conn] = nil
        if let serial = prepareConns[conn] { prepareTasks[serial]?.cancel() }
        let before = waiters.count
        waiters.removeAll { $0.conn == conn }
        var dirty = waiters.count != before
        for leaseID in unacknowledged.removeValue(forKey: conn) ?? [] {
            guard
                let slot = slots.values.first(where: { $0.lease?.id == leaseID }),
                slot.lease?.acknowledged == false,
                !slot.isManuallyLeased
            else { continue }
            Log.info("\(slot.serial): client left before acknowledging the grant")
            beginReset(slot.serial)
            dirty = true
        }
        if dirty { schedule() }
    }

    public func snapshot() -> StateSnapshot {
        let generatedAt: Date = now()
        return StateSnapshot(
            slots: slots.values.sorted { $0.serial.numericallyPrecedes($1.serial) },
            queue: waiters.map {
                WaiterInfo(id: $0.id, owner: $0.request.owner, label: $0.request.label, model: $0.request.model, enqueuedAt: $0.enqueuedAt)
            },
            maxRunning: config.limits.total,
            limits: config.limits,
            pool: config.pool,
            generatedAt: generatedAt,
            adbRestartedAt: AdbInstability.isUnstable(restartedAt: adbRestartedAt, now: generatedAt) ? adbRestartedAt : nil,
            devices: devices,
            iosDevices: iosDevices,
            snapshotIssues: snapshotIssues.values.sorted { $0.avd < $1.avd }
        )
    }

    /// Actor isolation keeps every claim out between the idle check and `body`.
    /// - Returns: whether the broker was idle and `body` ran.
    @discardableResult
    func performIfIdle(_ body: @Sendable () -> Void) -> Bool {
        guard isIdle else { return false }
        body()
        return true
    }

    // endregion

    // region Housekeeping

    public func restore() async {
        let saved = store?.load() ?? []
        let startedAt: Date = now()
        let listing: DeviceListing? = await listingWithRetry()
        externalSerials = listing?.live ?? []
        let adopted: [Slot] = saved.filter { slot in
            guard let reason = notAdoptedReason(slot, listing: listing, startedAt: startedAt) else { return true }
            Log.info("\(slot.serial): not adopted (\(reason))")
            return false
        }
        let ordered: [Slot] = adopted.filter { $0.instance != nil } + adopted.filter { $0.instance == nil }.sorted { $0.serial.numericallyPrecedes($1.serial) }
        for var slot in ordered {
            if slot.state == .preparing { slot.state = .booting }
            if slot.instance == nil { slot.instance = lowestFreeInstance(of: slot.model) }
            slot.generation = nextGeneration()
            slot.lease?.acknowledged = true
            slots[slot.serial] = slot
            Log.info("\(slot.serial): adopted from previous daemon (\(slot.state.rawValue))")
            if slot.state != .free && slot.state != .leased {
                beginStop(slot.serial, reason: "was \(slot.state.rawValue) when the daemon stopped")
            }
        }
        devices = await publishedDevices(listing)
        _ = await pollIOSDevices()
        changed()
    }

    /// A failed poll keeps the last list. Returns whether the list changed.
    private func pollIOSDevices() async -> Bool {
        guard let polled = await iosSource?.devices(), polled != iosDevices else { return false }
        iosDevices = polled
        return true
    }

    private func publishedDevices(_ listing: DeviceListing?) async -> [PhysicalDevice] {
        guard let listing else { return devices }
        let unmanaged: [PhysicalDevice] = listing.emulators
            .filter { slots[$0.serial] == nil }
            .sorted { $0.serial.numericallyPrecedes($1.serial) }
        let serials: Set<String> = .init(unmanaged.map(\.serial))
        avdNames = avdNames.filter { serials.contains($0.key) }
        var named: [PhysicalDevice] = []
        for emulator in unmanaged {
            if avdNames[emulator.serial] == nil {
                avdNames[emulator.serial] = .some(await backend.avdName(serial: emulator.serial))
            }
            var device: PhysicalDevice = emulator
            device.model = avdNames[emulator.serial].flatMap { $0 } ?? emulator.model
            named.append(device)
        }
        return listing.devices + named
    }

    private func listingWithRetry() async -> DeviceListing? {
        for attempt in 1...Self.restoreListingAttempts {
            if let listing = await backend.listing() { return listing }
            if attempt < Self.restoreListingAttempts { try? await Task.sleep(for: listingRetryDelay) }
        }
        return nil
    }

    private func notAdoptedReason(_ slot: Slot, listing: DeviceListing?, startedAt: Date) -> String? {
        if let listing {
            return listing.live.contains(slot.serial) ? nil : "not in the device list"
        }
        let bound: Date = [.free, .leased, .resetting].contains(slot.state) ? slot.stateSince : startedAt
        guard let pid = slot.pid, !backend.isEmulatorProcess(pid, startedBefore: bound) else { return nil }
        return "device list unknown and process \(pid) is not a running emulator"
    }

    public func reap() async {
        await watchAdbServer()
        let listing: DeviceListing? = await backend.listing()
        let live: Set<String>? = listing?.live
        let current = now()

        let published: [PhysicalDevice] = await publishedDevices(listing)
        if published != devices {
            devices = published
            changed()
        }
        if await pollIOSDevices() {
            changed()
        }
        if let live {
            externalSerials = live
            for slot in slots.values where slot.state == .free || slot.state == .leased {
                if live.contains(slot.serial) {
                    missedTicks[slot.serial] = nil
                    continue
                }
                let misses = (missedTicks[slot.serial] ?? 0) + 1
                missedTicks[slot.serial] = misses
                let processGone = slot.pid.map { !backend.isProcessAlive($0) } ?? false
                if processGone || misses >= Self.missedTicksBeforeVanished {
                    beginStop(slot.serial, reason: "vanished from the device list")
                }
            }
        }

        for slot in slots.values where slot.state == .leased && !slot.isManuallyLeased {
            guard let lease = slot.lease else { continue }
            if !ownerAlive(lease.owner) {
                Log.info("\(slot.serial): owner \(lease.owner.display) is gone, reclaiming")
                beginReset(slot.serial)
            } else if lease.expiresAt <= current {
                Log.info("\(slot.serial): lease of \(lease.owner.display) expired, reclaiming")
                beginReset(slot.serial)
            }
        }

        waiters.removeAll { waiter in
            guard !ownerAlive(waiter.request.owner) else { return false }
            waiter.sink.yield(.failure("owner process is gone"))
            return true
        }

        let idleLimit = TimeInterval(config.idleShutdownSeconds)
        for slot in slots.values where slot.state == .free && current.timeIntervalSince(slot.stateSince) >= idleLimit {
            beginStop(slot.serial, reason: "idle")
        }

        schedule()
    }

    private func watchAdbServer() async {
        guard !config.entries(for: .android).isEmpty else { return }
        guard let restart = adbRestartDetector.observe(await adbServerPid()) else { return }
        Log.info("adb server restarted (pid \(restart.old) → \(restart.new))")
        adbRestartedAt = now()
        guard let notice = adbNotice() else { return }
        for waiter in waiters where waiter.request.resolvedPlatform == .android {
            waiter.sink.yield(.ok(notice))
        }
    }

    private func adbNotice() -> String? {
        AdbInstability.notice(restartedAt: adbRestartedAt, now: now())
    }

    // endregion

    // region Scheduling

    /// No agent lease, no waiting claim and no slot in transition: safe to replace the process. A manually leased slot does not count.
    private var isIdle: Bool {
        waiters.isEmpty && slots.values.allSatisfy { $0.state == .free || $0.isManuallyLeased }
    }

    private func schedule() {
        stopFreeSlotsOverLimit()
        grantFreeSlots()
        rebuildStaleSnapshots()
        provisionForWaiters()
        publishPositions()
        changed()
    }

    /// Before any grant: a device freed over the limit must not go to the next waiter, or the count would never come down.
    private func stopFreeSlotsOverLimit() {
        for platform in Platform.allCases {
            let free: [Slot] = slots(on: platform).filter { $0.state == .free }.sorted { $0.stateSince < $1.stateSince }
            for slot in free.prefix(excess(on: platform)) {
                beginStop(slot.serial, reason: "over the \(platform.displayName) limit of \(config.limits[platform])")
            }
        }
    }

    /// Devices to stop before the platform is back within its limit. A prepare runs over the limit on purpose, so it does not count.
    private func excess(on platform: Platform) -> Int {
        let staying: Int = slots(on: platform).count { $0.state != .stopping && $0.state != .preparing }
        return max(staying - config.limits[platform], 0)
    }

    private func slots(on platform: Platform) -> [Slot] {
        slots.values.filter { config.platform(of: $0.model) == platform }
    }

    private func hasRoom(on platform: Platform) -> Bool {
        slots(on: platform).count < config.limits[platform]
    }

    private func grantFreeSlots() {
        var index = 0
        while index < waiters.count {
            if let slot = freeSlot(for: waiters[index].request) {
                grant(slot.serial, to: waiters.remove(at: index))
            } else {
                index += 1
            }
        }
    }

    /// Each waiter takes one waitable upcoming (booting/resetting) slot, else a new boot, else keeps waiting on a slow one, else evicts an idle slot of another model of its platform.
    /// A slot slow for 60 s has at most one replacement booting at a time; the replacement is not slow while the slot it replaces is still in transition.
    private func provisionForWaiters() {
        let current: Date = now()
        pruneReplacementMarks()
        var upcoming: [Slot] = slots.values.filter { $0.state == .booting || $0.state == .resetting }
        var pendingStops: [Platform: Int] = slots.values.filter { $0.state == .stopping }.reduce(into: [:]) { $0[config.platform(of: $1.model), default: 0] += 1 }
        var stoppingByModel: [String: Int] = slots.values.filter { $0.state == .stopping }.reduce(into: [:]) { $0[$1.model, default: 0] += 1 }

        func takeUpcoming(for request: ClaimRequest, where predicate: (Slot) -> Bool = { _ in true }) -> Bool {
            guard let index = upcoming.firstIndex(where: { matches($0, request) && predicate($0) }) else { return false }
            upcoming.remove(at: index)
            return true
        }

        for waiter in waiters {
            if takeUpcoming(for: waiter.request, where: { !isSlow($0, at: current) }) { continue }
            let candidates = candidateModels(for: waiter.request)
            let platform: Platform = waiter.request.resolvedPlatform
            if hasRoom(on: platform), let model = candidates.first(where: hasInstanceRoom) {
                let matching: [Slot] = upcoming.filter { matches($0, waiter.request) }
                let unreplaced: Slot? = matching.first { !hasLiveReplacement($0) }
                if unreplaced != nil || matching.isEmpty, let serial = boot(model, windowed: waiter.request.isWindowed) {
                    if let unreplaced, let replacement = slots[serial] {
                        replacedSlowSlots[unreplaced.serial] = ReplacementMark(slowSince: unreplaced.stateSince, replacement: serial, replacementSince: replacement.stateSince)
                    }
                    continue
                }
            }
            if takeUpcoming(for: waiter.request) { continue }
            if !candidates.contains(where: hasInstanceRoom) {
                if waiter.request.isWindowed { freeInstance(of: waiter.request, pendingStops: &pendingStops[platform, default: 0], stoppingByModel: &stoppingByModel) }
                continue
            }
            if pendingStops[platform, default: 0] > 0 {
                pendingStops[platform, default: 0] -= 1
                continue
            }
            if let victim = slots(on: platform).filter({ $0.state == .free }).min(by: { $0.stateSince < $1.stateSince }) {
                beginStop(victim.serial, reason: "evicted to boot a different model")
            }
        }
    }

    /// A windowed claim whose model has no instance room waits on a stop of its own model, or starts one on a free slot of it.
    private func freeInstance(of request: ClaimRequest, pendingStops: inout Int, stoppingByModel: inout [String: Int]) {
        guard let model = request.model else { return }
        if stoppingByModel[model, default: 0] > 0 {
            stoppingByModel[model, default: 0] -= 1
            pendingStops -= 1
            return
        }
        if let victim = slots.values.filter({ $0.state == .free && $0.model == model }).min(by: { $0.stateSince < $1.stateSince }) {
            beginStop(victim.serial, reason: "evicted to boot a windowed instance")
        }
    }

    private func publishPositions() {
        for index in waiters.indices where waiters[index].lastPosition != index + 1 {
            waiters[index].lastPosition = index + 1
            waiters[index].sink.yield(.queued(position: index + 1))
        }
    }

    private func freeSlot(for request: ClaimRequest) -> Slot? {
        slots.values
            .filter { $0.state == .free && matches($0, request) && !isReservedForWindowedWaiter($0, request) }
            .min { ($0.windowed ? 1 : 0, $0.stateSince) < ($1.windowed ? 1 : 0, $1.stateSince) }
    }

    private func isSlow(_ slot: Slot, at date: Date) -> Bool {
        date.timeIntervalSince(slot.stateSince) >= Self.slowTransition && !replacedSlowSlots.values.contains { $0.replacement == slot.serial && $0.replacementSince == slot.stateSince }
    }

    private func hasLiveReplacement(_ slot: Slot) -> Bool {
        guard
            let mark = replacedSlowSlots[slot.serial],
            mark.slowSince == slot.stateSince,
            let replacement = slots[mark.replacement]
        else {
            return false
        }
        return replacement.state == .booting && replacement.stateSince == mark.replacementSince
    }

    private func pruneReplacementMarks() {
        replacedSlowSlots = replacedSlowSlots.filter { mark in
            guard let slot = slots[mark.key] else { return false }
            return hasLiveReplacement(slot)
        }
    }

    private func isReservedForWindowedWaiter(_ slot: Slot, _ request: ClaimRequest) -> Bool {
        slot.windowed && !request.isWindowed && waiters.contains { $0.request.isWindowed && $0.request.model == slot.model }
    }

    private func matches(_ slot: Slot, _ request: ClaimRequest) -> Bool {
        guard config.platform(of: slot.model) == request.resolvedPlatform else { return false }
        if request.isWindowed {
            guard slot.windowed else { return false }
        } else if slot.windowed, slot.state != .free {
            return false
        }
        return request.model == nil || request.model == slot.model
    }

    private func candidateModels(for request: ClaimRequest) -> [String] {
        let models = request.model.map { [$0] } ?? config.models(for: request.resolvedPlatform)
        return models.filter { !isBroken($0) && backend.unavailableReason(model: $0) == nil }
    }

    private func hasInstanceRoom(_ model: String) -> Bool {
        let limit = config.entry(for: model)?.maxInstances ?? 1
        if snapshotIssues[model]?.status == .rebuilding { return false }
        if slots.values.contains(where: { $0.model == model && $0.state == .preparing }) { return false }
        return slots.values.filter { $0.model == model }.count < limit
    }

    private func isBroken(_ model: String) -> Bool {
        guard let until = brokenUntil[model] else { return false }
        if until > now() { return true }
        brokenUntil[model] = nil
        return false
    }

    private func grant(_ serial: String, to waiter: Waiter) {
        let current = now()
        let lease = Lease(
            id: Self.shortID(),
            owner: waiter.request.owner,
            label: waiter.request.label,
            grantedAt: current,
            expiresAt: waiter.request.isWindowed ? .distantFuture : current.addingTimeInterval(TimeInterval(waiter.request.ttl ?? config.defaultTTLSeconds)),
            acknowledged: false,
            manual: waiter.request.isWindowed
        )
        slots[serial]?.state = .leased
        slots[serial]?.stateSince = current
        slots[serial]?.lease = lease
        unacknowledged[waiter.conn, default: []].insert(lease.id)
        Log.info("\(serial): leased to \(lease.owner.display)\(lease.label.map { " (\($0))" } ?? "")")
        if let slot = slots[serial] {
            waiter.sink.yield(.granted(Grant(serial: serial, model: slot.model, leaseID: lease.id, expiresAt: lease.expiresAt)))
        }
    }

    // endregion

    // region Slot lifecycle

    private func boot(_ model: String, windowed: Bool) -> String? {
        let taken = Set(slots.keys).union(externalSerials)
        guard let serial = backend.nextSerial(model: model, taken: taken) else { return nil }
        let generation = nextGeneration()
        slots[serial] = Slot(serial: serial, model: model, pid: nil, state: .booting, stateSince: now(), generation: generation, windowed: windowed, instance: lowestFreeInstance(of: model))
        Log.info("\(serial): booting \(model)\(windowed ? " (windowed)" : "")")
        let backend = backend
        Task {
            do {
                let pid = try await backend.launch(serial: serial, model: model, windowed: windowed)
                self.recordPID(pid, serial: serial, generation: generation)
                try await backend.waitReady(serial: serial, pid: pid)
                self.bootFinished(serial: serial, model: model, generation: generation, error: nil)
            } catch {
                self.bootFinished(serial: serial, model: model, generation: generation, error: error)
            }
        }
        return serial
    }

    private func lowestFreeInstance(of model: String) -> Int {
        let held: Set<Int> = Set(slots.values.filter { $0.model == model }.compactMap(\.instance))
        return (1...).first { !held.contains($0) } ?? 1
    }

    private func recordPID(_ pid: Int32?, serial: String, generation: Int) {
        guard slots[serial]?.generation == generation else { return }
        slots[serial]?.pid = pid
        changed()
    }

    private func bootFinished(serial: String, model: String, generation: Int, error: Error?) {
        guard let slot = slots[serial], slot.generation == generation, slot.state == .booting else {
            if error == nil { discardOrphan(serial: serial, model: model, generation: generation, pid: slots[serial]?.pid) }
            return
        }
        if let error {
            Log.info("\(serial): boot failed: \(error)")
            let failures = (bootFailures[slot.model] ?? 0) + 1
            bootFailures[slot.model] = failures
            if failures >= Self.bootFailuresBeforeBroken {
                markBroken(slot.model)
            }
            beginStop(serial, reason: "boot failed")
            return
        }
        bootFailures[slot.model] = 0
        Log.info("\(serial): ready")
        slots[serial]?.state = .free
        slots[serial]?.stateSince = now()
        checkSnapshot(of: serial, model: model)
        schedule()
    }

    private func markBroken(_ model: String) {
        bootFailures[model] = 0
        brokenUntil[model] = now().addingTimeInterval(Self.brokenCooldown)
        let brokenPlatform = config.platform(of: model)
        let allBroken = config.models(for: brokenPlatform).allSatisfy { isBroken($0) || backend.unavailableReason(model: $0) != nil }
        waiters.removeAll { waiter in
            let anyDevice = waiter.request.model == nil && waiter.request.resolvedPlatform == brokenPlatform
            guard waiter.request.model == model || (anyDevice && allBroken) else { return false }
            waiter.sink.yield(.failure("\(brokenPlatform.deviceKind) '\(model)' failed to boot \(Self.bootFailuresBeforeBroken) times; see \(Paths.logs.path)"))
            return true
        }
    }

    private func beginReset(_ serial: String) {
        guard let slot = slots[serial] else { return }
        if preparer != nil, snapshotIssues[slot.model]?.status == .stale {
            beginStop(serial, reason: "stale snapshot")
            schedule()
            return
        }
        let platform: Platform = config.platform(of: slot.model)
        if excess(on: platform) > 0 {
            beginStop(serial, reason: "over the \(platform.displayName) limit of \(config.limits[platform])")
            schedule()
            return
        }
        slots[serial]?.state = .resetting
        slots[serial]?.stateSince = now()
        slots[serial]?.lease = nil
        let backend = backend
        let generation = slot.generation
        Task {
            do {
                let pid = try await backend.reset(serial: serial, model: slot.model, pid: slot.pid, windowed: slot.windowed)
                self.resetFinished(serial: serial, model: slot.model, generation: generation, pid: pid, error: nil)
            } catch {
                self.resetFinished(serial: serial, model: slot.model, generation: generation, pid: nil, error: error)
            }
        }
        schedule()
    }

    private func resetFinished(serial: String, model: String, generation: Int, pid: Int32?, error: Error?) {
        guard slots[serial]?.generation == generation, slots[serial]?.state == .resetting else {
            if error == nil { discardOrphan(serial: serial, model: model, generation: generation, pid: pid) }
            return
        }
        if let error {
            beginStop(serial, reason: "reset failed (\(error))")
            return
        }
        Log.info("\(serial): ready after reset")
        slots[serial]?.pid = pid
        slots[serial]?.state = .free
        slots[serial]?.stateSince = now()
        checkSnapshot(of: serial, model: model)
        schedule()
    }

    /// A boot or reset finishing after its slot was stopped has brought the device back up; a newer slot owning the serial is left alone.
    private func discardOrphan(serial: String, model: String, generation: Int, pid: Int32?) {
        let current = slots[serial]
        guard current == nil || (current?.generation == generation && current?.state == .stopping) else { return }
        Log.info("\(serial): stopping (device came up after its slot was stopped)")
        let generation = nextGeneration()
        slots[serial] = Slot(serial: serial, model: model, pid: pid, state: .stopping, stateSince: now(), generation: generation, instance: current?.instance ?? lowestFreeInstance(of: model))
        startShutdown(serial: serial, generation: generation, pid: pid)
        changed()
    }

    private func startShutdown(serial: String, generation: Int, pid: Int32?) {
        let backend = backend
        shutdownTasks[serial] = Task {
            await backend.shutdown(serial: serial, pid: pid)
            self.removeSlot(serial: serial, generation: generation)
            self.shutdownTasks[serial] = nil
        }
    }

    private func beginStop(_ serial: String, reason: String) {
        guard let slot = slots[serial], slot.state != .stopping else { return }
        if slot.state == .preparing {
            prepareTasks[serial]?.cancel()
            return
        }
        Log.info("\(serial): stopping (\(reason))")
        slots[serial]?.state = .stopping
        slots[serial]?.stateSince = now()
        slots[serial]?.lease = nil
        missedTicks[serial] = nil
        startShutdown(serial: serial, generation: slot.generation, pid: slot.pid)
        changed()
    }

    private func waitForStops(of model: String) async throws {
        let pending: [Task<Void, Never>] = slots.values
            .filter { $0.model == model && $0.state == .stopping }
            .compactMap { shutdownTasks[$0.serial] }
        for task in pending { await task.value }
        try Task.checkCancellation()
    }

    private func prepareFinished(serial: String, generation: Int, avd: String, client: PrepareClient?, outcome: PrepareOutcome) {
        guard slots[serial]?.generation == generation else { return }
        slots[serial] = nil
        prepareTasks[serial] = nil
        guard let client else {
            rebuildFinished(avd, outcome: outcome)
            return
        }
        prepareConns[client.conn] = nil
        switch outcome {
        case .cancelled:
            Log.info("\(serial): prepare of \(avd) cancelled")
            client.sink.yield(.failure("prepare of \(avd) cancelled"))
        case let .failed(message): client.sink.yield(.failure(message))
        case .saved:
            snapshotIssues[avd] = nil
            unverifiedRebuilds.remove(avd)
            client.sink.yield(joinPool(avd))
        }
        schedule()
    }

    private func joinPool(_ avd: String) -> Event {
        let entry: PoolEntry = .init(name: avd, maxInstances: 2)
        do {
            if config.entry(for: avd) == nil {
                try Config.appendPoolEntry(entry, at: configURL)
                config.pool.append(entry)
                backend.poolChanged(config.pool)
            }
        } catch {
            return .failure("saved snapshot but could not add \(avd) to the pool: \(error)")
        }
        return .ok("saved snapshot '\(config.snapshotName)' for \(avd)")
    }

    private func removeSlot(serial: String, generation: Int) {
        guard slots[serial]?.generation == generation else { return }
        slots[serial] = nil
        Log.info("\(serial): stopped")
        schedule()
    }

    // endregion

    // region Stale snapshots

    /// The emulator cold boots without an error when it refuses its snapshot, so every boot and reset is checked.
    private func checkSnapshot(of serial: String, model: String) {
        switch backend.snapshotLoad(serial: serial) {
        case .loaded:
            unverifiedRebuilds.remove(model)
            guard snapshotIssues.removeValue(forKey: model) != nil else { return }
            Log.info("\(model): snapshot loads again")
        case .refused:
            if unverifiedRebuilds.remove(model) != nil {
                setSnapshotIssue(model, .failed, reason: "the new snapshot does not load either, see \(Paths.logs.appending(path: "\(serial).log").path)")
            } else if snapshotIssues[model] == nil {
                setSnapshotIssue(model, .stale)
            }
        case nil: break
        }
    }

    private func setSnapshotIssue(_ avd: String, _ status: SnapshotIssue.Status, reason: String? = nil) {
        let issue: SnapshotIssue = .init(avd: avd, status: status, reason: reason)
        snapshotIssues[avd] = issue
        Log.info(issue.notice)
        for waiter in waiters where candidateModels(for: waiter.request).contains(avd) { waiter.sink.yield(.ok(issue.notice)) }
    }

    private func rebuildStaleSnapshots() {
        guard preparer != nil else { return }
        for avd in snapshotIssues.values.filter({ $0.status == .stale }).map(\.avd).sorted() where canRebuild(avd) {
            setSnapshotIssue(avd, .rebuilding)
            Task { await self.rebuild(avd) }
        }
    }

    /// Never while an instance is in use, nor while an Android claim this AVD cannot serve waits for the room.
    private func canRebuild(_ avd: String) -> Bool {
        hasOnlyIdleInstances(avd) && waiters.allSatisfy { $0.request.resolvedPlatform != .android || candidateModels(for: $0.request).contains(avd) }
    }

    private func hasOnlyIdleInstances(_ avd: String) -> Bool {
        slots.values.allSatisfy { $0.model != avd || $0.state == .free || $0.state == .stopping }
    }

    private func rebuild(_ avd: String) async {
        guard let preparer else { return }
        let live: Set<String> = (await backend.liveSerials() ?? []).union(await preparer.liveSerials())
        for serial in live.sorted() where slots[serial] == nil {
            if await preparer.avdName(serial: serial) == avd {
                rebuildFinished(avd, outcome: .failed("\(avd) is already running as \(serial), close it first"))
                return
            }
        }
        guard snapshotIssues[avd]?.status == .rebuilding else { return }
        guard hasOnlyIdleInstances(avd) else {
            setSnapshotIssue(avd, .stale)
            schedule()
            return
        }
        guard let serial = backend.nextSerial(model: avd, taken: Set(slots.keys).union(externalSerials).union(live)) else {
            rebuildFinished(avd, outcome: .failed("no free emulator port"))
            return
        }
        startPrepare(avd, with: preparer, serial: serial, settle: Self.rebuildSettleSeconds, client: nil)
        schedule()
    }

    private func rebuildFinished(_ avd: String, outcome: PrepareOutcome) {
        switch outcome {
        case .cancelled: setSnapshotIssue(avd, .failed, reason: "cancelled")
        case let .failed(message):
            let line: String = message.split(whereSeparator: \.isNewline).joined(separator: " ")
            setSnapshotIssue(avd, .failed, reason: "\(line), see \(Paths.logs.appending(path: "prepare-\(avd).log").path)")
        case .saved:
            Log.info("\(avd): stale snapshot rebuilt")
            snapshotIssues[avd] = nil
            unverifiedRebuilds.insert(avd)
        }
        schedule()
        guard unverifiedRebuilds.contains(avd) else { return }
        verifyRebuild(avd)
    }

    /// Boots the AVD once so a snapshot that still does not load is reported now, not at the next claim.
    private func verifyRebuild(_ avd: String) {
        guard
            !waiters.contains(where: { $0.request.resolvedPlatform == .android }),
            hasRoom(on: .android),
            !slots.values.contains(where: { $0.model == avd }),
            boot(avd, windowed: false) != nil
        else {
            return
        }
        changed()
    }

    // endregion

    private func resolve(_ target: String) -> Slot? {
        slots[target] ?? slots.values.first { $0.lease?.id == target }
    }

    private func nextGeneration() -> Int {
        generationCounter += 1
        return generationCounter
    }

    private func changed() {
        let snapshot = snapshot()
        store?.save(snapshot.slots)
        for sink in watchers.values { sink.yield(.state(snapshot)) }
    }

    static func shortID() -> String {
        String(UUID().uuidString.lowercased().prefix(8))
    }
}
