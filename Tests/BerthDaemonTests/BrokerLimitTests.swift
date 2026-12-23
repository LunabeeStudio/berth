import BerthCore
@testable import BerthDaemon
import Foundation
import Testing

@Suite
struct BrokerLimitTests {
    private struct Setup {
        let harness: Harness
        let configURL: URL
    }

    private static let pool: [PoolEntry] = [PoolEntry(name: "Pixel", maxInstances: 4), PoolEntry(name: "iPhone 17", platform: .ios, maxInstances: 2)]

    private static func setup(limit: Int) throws -> Setup {
        let url: URL = FileManager.default.temporaryDirectory.appending(path: "berth-limit-\(UUID().uuidString).json")
        try Config(limits: .init(android: limit, ios: limit), pool: pool).save(to: url)
        return .init(harness: .init(maxRunning: limit, pool: pool, configURL: url), configURL: url)
    }

    private static func lease(_ count: Int, on h: Harness) async throws -> [String] {
        var serials: [String] = []
        for pid in 1...count {
            let client: Client = await h.claim(pid: Int32(pid))
            try await eventually { client.grant != nil }
            serials.append(try #require(client.grant?.serial))
        }
        return serials
    }

    private static func isFailure(_ event: Event) -> Bool {
        if case .failure = event { true } else { false }
    }

    @Test
    func `raising the limit boots a device for a waiting claim`() async throws {
        let s: Setup = try Self.setup(limit: 1)
        defer { try? FileManager.default.removeItem(at: s.configURL) }
        _ = try await Self.lease(1, on: s.harness)
        let waiting: Client = await s.harness.claim(pid: 9)
        try await eventually { waiting.lastPosition == 1 }

        _ = await s.harness.broker.setLimit(2, for: .android)

        try await eventually { waiting.grant != nil }
        #expect(try Config.load(from: s.configURL)?.limits == .init(android: 2, ios: 1))
        #expect(await s.harness.broker.snapshot().limits == .init(android: 2, ios: 1))
    }

    @Test
    func `lowering the limit stops free devices, oldest first`() async throws {
        let s: Setup = try Self.setup(limit: 3)
        defer { try? FileManager.default.removeItem(at: s.configURL) }
        let h: Harness = s.harness
        let serials: [String] = try await Self.lease(3, on: h)
        for serial in [serials[1], serials[0], serials[2]] {
            h.clock.advance(10)
            _ = await h.broker.release(serial)
            try await eventually { await h.slots().contains { $0.serial == serial && $0.state == .free } }
        }

        _ = await h.broker.setLimit(1, for: .android)

        try await eventually { await h.slots().count == 1 }
        #expect(await h.slots().map(\.serial) == [serials[2]])
    }

    @Test
    func `a leased device over the limit keeps its lease, then stops on release without a reset`() async throws {
        let s: Setup = try Self.setup(limit: 2)
        defer { try? FileManager.default.removeItem(at: s.configURL) }
        let h: Harness = s.harness
        let serials: [String] = try await Self.lease(2, on: h)

        _ = await h.broker.setLimit(1, for: .android)
        #expect(await h.slots().allSatisfy { $0.state == .leased })
        let waiting: Client = await h.claim(pid: 9)
        _ = await h.broker.release(serials[0])

        try await eventually { h.backend.shutdowns == [serials[0]] }
        try await eventually { await h.slots().count == 1 }
        #expect(h.backend.resets.isEmpty)
        #expect(waiting.grant == nil)

        _ = await h.broker.release(serials[1])
        try await eventually { waiting.grant != nil }
        #expect(h.backend.resets == [serials[1]])
    }

    @Test
    func `lowering one platform leaves the other alone`() async throws {
        let s: Setup = try Self.setup(limit: 2)
        defer { try? FileManager.default.removeItem(at: s.configURL) }
        let h: Harness = s.harness
        let ios: Client = await h.claim(platform: .ios)
        try await eventually { ios.grant != nil }
        _ = await h.broker.release("UDID-1")
        try await eventually { await h.slots().first?.state == .free }

        _ = await h.broker.setLimit(1, for: .android)

        #expect(await h.slots().first?.state == .free)
    }

    @Test
    func `a limit under 1 changes nothing`() async throws {
        let s: Setup = try Self.setup(limit: 2)
        defer { try? FileManager.default.removeItem(at: s.configURL) }
        let before: Data = try Data(contentsOf: s.configURL)

        #expect(Self.isFailure(await s.harness.broker.setLimit(0, for: .ios)))

        #expect(try Data(contentsOf: s.configURL) == before)
        #expect(await s.harness.broker.snapshot().limits == .init(android: 2, ios: 2))
    }

    @Test
    func `a limit that cannot be saved is not applied`() async throws {
        let h: Harness = .init(maxRunning: 2)

        #expect(Self.isFailure(await h.broker.setLimit(3, for: .android)))

        #expect(await h.broker.snapshot().limits == .init(android: 2, ios: 2))
    }
}
