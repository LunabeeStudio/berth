import Foundation
import Testing

@testable import BerthCore
@testable import BerthDaemon

@Suite
struct BrokerStaleSnapshotTests {
    private struct Setup {
        let h: Harness
        let preparer: FakePreparer
    }

    private static func setup(maxRunning: Int = 2, pool: [PoolEntry] = [PoolEntry(name: "Pixel", maxInstances: 2)]) -> Setup {
        let preparer: FakePreparer = .init(avds: pool.map(\.name))
        let h: Harness = .init(maxRunning: maxRunning, pool: pool, preparer: preparer)
        h.backend.setSnapshotLoad(.refused)
        return Setup(h: h, preparer: preparer)
    }

    private static func issues(_ h: Harness) async -> [SnapshotIssue] {
        await h.broker.snapshot().snapshotIssues
    }

    private static func claimed(_ h: Harness, model: String? = nil) async throws -> String {
        let client: Client = await h.claim(model: model)
        try await eventually { client.grant != nil }
        return try #require(client.grant?.serial)
    }

    @Test
    func `a claim is served on the cold boot and the stale snapshot is reported`() async throws {
        let s: Setup = Self.setup()

        let client: Client = await s.h.claim()
        try await eventually { client.grant != nil }
        await s.h.broker.reap()

        #expect(await Self.issues(s.h) == [.init(avd: "Pixel", status: .stale)])
        #expect(client.notices == ["Pixel: stale snapshot, slow cold boots; berth rebuilds it once the AVD is free"])
        #expect(s.preparer.calls.isEmpty)
    }

    @Test
    func `a release rebuilds the snapshot instead of resetting, then checks it loads`() async throws {
        let s: Setup = Self.setup()
        let serial: String = try await Self.claimed(s.h)
        s.preparer.holdPrepares(true)

        _ = await s.h.broker.release(serial)
        try await eventually { s.preparer.calls.count == 1 }

        #expect(await Self.issues(s.h).map(\.status) == [.rebuilding])
        #expect(s.h.backend.resets.isEmpty)
        #expect(s.h.backend.shutdowns == [serial])
        s.h.backend.setSnapshotLoad(.loaded)
        s.preparer.holdPrepares(false)
        try await eventually { await s.h.slots().map(\.state) == [.free] }
        #expect(await Self.issues(s.h).isEmpty)
        #expect(s.h.backend.launches.count == 2)
        #expect(s.preparer.calls.count == 1)
    }

    @Test
    func `a claim during the rebuild waits for it`() async throws {
        let s: Setup = Self.setup()
        let serial: String = try await Self.claimed(s.h)
        s.preparer.holdPrepares(true)
        _ = await s.h.broker.release(serial)

        let waiting: Client = await s.h.claim()
        try await eventually { s.preparer.calls.count == 1 }
        await s.h.broker.reap()

        #expect(waiting.grant == nil)
        #expect(s.h.backend.launches.count == 1)
        s.h.backend.setSnapshotLoad(.loaded)
        s.preparer.holdPrepares(false)
        try await eventually { waiting.grant != nil }
        #expect(s.h.backend.launches.count == 2)
    }

    @Test
    func `the rebuild waits until every instance is released`() async throws {
        let s: Setup = Self.setup()
        let first: String = try await Self.claimed(s.h)
        let second: String = try await Self.claimed(s.h)

        _ = await s.h.broker.release(first)
        try await eventually { await s.h.slots().map(\.serial) == [second] }
        await s.h.broker.reap()

        #expect(s.preparer.calls.isEmpty)
        #expect(await s.h.slots().first?.state == .leased)
        _ = await s.h.broker.release(second)
        try await eventually { s.preparer.completed.count == 1 }
    }

    @Test
    func `a failed rebuild warns with the fix and is not retried`() async throws {
        let s: Setup = Self.setup()
        s.preparer.failPrepares("snapshot save failed:\nKO")
        let serial: String = try await Self.claimed(s.h)

        _ = await s.h.broker.release(serial)
        try await eventually { await Self.issues(s.h).first?.status == .failed }
        let client: Client = await s.h.claim()
        try await eventually { client.grant != nil }
        _ = await s.h.broker.release(try #require(client.grant?.serial))
        try await eventually { await s.h.slots().first?.state == .free }
        await s.h.broker.reap()

        let notice: String = try #require(await Self.issues(s.h).first?.notice)
        #expect(notice.hasPrefix("Pixel: stale snapshot, rebuild failed (snapshot save failed: KO, see "))
        #expect(notice.hasSuffix("prepare-Pixel.log); fix: run `berth prepare Pixel`"))
        #expect(client.notices == [notice])
        #expect(s.preparer.calls.count == 1)
        #expect(s.h.backend.resets.count == 1)
    }

    @Test
    func `a rebuilt snapshot that does not load either is a failure, not a loop`() async throws {
        let s: Setup = Self.setup()
        let serial: String = try await Self.claimed(s.h)

        _ = await s.h.broker.release(serial)
        try await eventually { await Self.issues(s.h).first?.status == .failed }
        await s.h.broker.reap()

        #expect(await Self.issues(s.h).first?.reason?.hasPrefix("the new snapshot does not load either") == true)
        #expect(s.preparer.calls.count == 1)
    }

    @Test
    func `a manual prepare clears the warning`() async throws {
        let s: Setup = Self.setup()
        s.preparer.failPrepares("disk full")
        let serial: String = try await Self.claimed(s.h)
        _ = await s.h.broker.release(serial)
        try await eventually { await Self.issues(s.h).first?.status == .failed }
        s.preparer.failPrepares(nil)

        let client: Client = .init()
        await s.h.broker.prepare(.init(avd: "Pixel", settle: 0), conn: client.conn, sink: client.sink)
        try await eventually { !client.notices.isEmpty }

        #expect(await Self.issues(s.h).isEmpty)
    }

    @Test
    func `an AVD running outside berth fails the rebuild with the reason`() async throws {
        let s: Setup = Self.setup()
        let serial: String = try await Self.claimed(s.h)
        s.preparer.setLive(["emulator-5600"])
        s.preparer.setName("Pixel", of: "emulator-5600")

        _ = await s.h.broker.release(serial)
        try await eventually { await Self.issues(s.h).first?.status == .failed }

        #expect(await Self.issues(s.h).first?.reason?.hasPrefix("Pixel is already running as emulator-5600, close it first") == true)
        #expect(s.preparer.calls.isEmpty)
    }

    @Test
    func `stop-all cancels the rebuild without starting another`() async throws {
        let s: Setup = Self.setup()
        let serial: String = try await Self.claimed(s.h)
        s.preparer.holdPrepares(true)
        _ = await s.h.broker.release(serial)
        try await eventually { s.preparer.calls.count == 1 }

        _ = await s.h.broker.stopAll()
        try await eventually { await Self.issues(s.h).first?.status == .failed }
        await s.h.broker.reap()

        #expect(s.preparer.calls.count == 1)
        #expect(await s.h.slots().isEmpty)
    }

    @Test
    func `a waiter for another AVD is served before the rebuild`() async throws {
        let s: Setup = Self.setup(maxRunning: 1, pool: [PoolEntry(name: "Pixel", maxInstances: 1), PoolEntry(name: "Tablet", maxInstances: 1)])
        let serial: String = try await Self.claimed(s.h, model: "Pixel")
        let tablet: Client = await s.h.claim(model: "Tablet")

        _ = await s.h.broker.release(serial)
        try await eventually { tablet.grant != nil }

        #expect(tablet.grant?.model == "Tablet")
    }

    @Test
    func `a waiting iOS claim holds back neither the rebuild nor its check boot`() async throws {
        let pool: [PoolEntry] = [PoolEntry(name: "Pixel", maxInstances: 1), PoolEntry(name: "iPhone 17", platform: .ios, maxInstances: 2)]
        let preparer: FakePreparer = .init(avds: ["Pixel"])
        let h: Harness = .init(maxRunning: 2, maxRunningIOS: 1, pool: pool, preparer: preparer)
        h.backend.setSnapshotLoad(.refused)
        let serial: String = try await Self.claimed(h, model: "Pixel")
        h.backend.setSnapshotLoad(.loaded)
        let ios: Client = await h.claim(platform: .ios)
        try await eventually { ios.grant != nil }
        let waiting: Client = await h.claim(platform: .ios)

        _ = await h.broker.release(serial)
        try await eventually { h.backend.launches.filter { $0.model == "Pixel" }.count == 2 }

        #expect(preparer.calls.count == 1)
        #expect(waiting.grant == nil)
    }

    @Test
    func `a snapshot that loads reports nothing`() async throws {
        let s: Setup = Self.setup()
        s.h.backend.setSnapshotLoad(.loaded)
        let serial: String = try await Self.claimed(s.h)

        _ = await s.h.broker.release(serial)
        try await eventually { await s.h.slots().first?.state == .free }

        #expect(await Self.issues(s.h).isEmpty)
        #expect(s.h.backend.resets == [serial])
        #expect(s.preparer.calls.isEmpty)
    }
}
