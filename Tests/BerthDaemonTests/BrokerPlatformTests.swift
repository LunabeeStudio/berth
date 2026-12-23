import BerthCore
@testable import BerthDaemon
import Foundation
import Testing

@Suite
struct BrokerPlatformTests {
    private static let mixedPool = [PoolEntry(name: "Pixel", maxInstances: 1), PoolEntry(name: "iPhone 17", platform: .ios, maxInstances: 1)]

    @Test
    func `default claim never gets an ios slot`() async throws {
        let h = Harness(maxRunning: 2, pool: Self.mixedPool)
        let client = await h.claim()
        try await eventually { client.grant != nil }
        #expect(client.grant?.model == "Pixel")
        #expect(client.grant?.serial.hasPrefix("emulator-") == true)
    }

    @Test
    func `ios claim never gets an android slot`() async throws {
        let h = Harness(maxRunning: 2, pool: Self.mixedPool)
        let android = await h.claim(pid: 1)
        try await eventually { android.grant != nil }
        let ios = await h.claim(platform: .ios, pid: 2)
        try await eventually { ios.grant != nil }
        #expect(ios.grant?.model == "iPhone 17")
        #expect(ios.grant?.serial == "UDID-1")
    }

    @Test
    func `each platform fills its own limit and never waits for the other`() async throws {
        let h: Harness = .init(maxRunning: 1, pool: [PoolEntry(name: "Pixel", maxInstances: 2), PoolEntry(name: "iPhone 17", platform: .ios, maxInstances: 2)])
        let android: Client = await h.claim(pid: 1)
        let waiting: Client = await h.claim(pid: 2)
        let ios: Client = await h.claim(platform: .ios, pid: 3)
        try await eventually { android.grant != nil && ios.grant != nil }
        #expect(waiting.grant == nil)
        #expect(await h.slots().count == 2)
    }

    @Test
    func `a claim that needs room never evicts the other platform`() async throws {
        let pool: [PoolEntry] = [PoolEntry(name: "A", maxInstances: 1), PoolEntry(name: "B", maxInstances: 1), PoolEntry(name: "iPhone 17", platform: .ios, maxInstances: 1)]
        let h: Harness = .init(maxRunning: 1, pool: pool)
        let ios: Client = await h.claim(platform: .ios, pid: 1)
        try await eventually { ios.grant != nil }
        _ = await h.broker.release("UDID-1")
        try await eventually { await h.slots().first?.state == .free }
        h.clock.advance(10)
        let first: Client = await h.claim(model: "A", pid: 2)
        try await eventually { first.grant != nil }
        _ = await h.broker.release("emulator-5554")
        let second: Client = await h.claim(model: "B", pid: 3)
        try await eventually { second.grant != nil }
        #expect(h.backend.shutdowns == ["emulator-5554"])
        #expect(await h.slots().contains { $0.serial == "UDID-1" && $0.state == .free })
    }

    @Test
    func `model and platform mismatch is rejected`() async throws {
        let h = Harness(pool: Self.mixedPool)
        let wrongPlatform = await h.claim(model: "Pixel", platform: .ios)
        try await eventually { wrongPlatform.failure != nil }
        #expect(wrongPlatform.failure?.contains("not in the pool") == true)
        let defaultPlatform = await h.claim(model: "iPhone 17")
        try await eventually { defaultPlatform.failure != nil }
        #expect(defaultPlatform.failure?.contains("not in the pool") == true)
    }

    @Test
    func `ios claim fails when the pool has no simulators`() async throws {
        let h = Harness()
        let client = await h.claim(platform: .ios)
        try await eventually { client.failure != nil }
        #expect(client.failure?.contains("no ios entries") == true)
    }

    @Test
    func `broken simulator fails ios waiters but not android ones`() async throws {
        let h = Harness(maxRunning: 2, pool: Self.mixedPool)
        h.backend.failBoot("iPhone 17")
        let ios = await h.claim(platform: .ios, pid: 1)
        try await eventually { ios.failure != nil }
        let android = await h.claim(pid: 2)
        try await eventually { android.grant != nil }
        #expect(android.failure == nil)
    }
}
