import Foundation
import Testing

@testable import BerthCore

@Suite
struct StateSnapshotLimitsTests {
    private static let android: PoolEntry = .init(name: "Pixel_9", maxInstances: 2)
    private static let ios: PoolEntry = .init(name: "iPhone 17", platform: .ios, maxInstances: 2)
    private static let slots: [Slot] = [.mock(serial: "emulator-5554", model: "Pixel_9"), .mock(serial: "emulator-5556", model: "Pixel_9"), .mock(serial: "UDID-1", model: "iPhone 17")]

    @Test
    func `the summary counts each platform of the pool`() {
        let snapshot: StateSnapshot = .mock(slots: Self.slots, queue: [.mock()], limits: .init(android: 4, ios: 2), pool: [Self.android, Self.ios])

        #expect(snapshot.summary == "Android 2/4 · iOS 1/2 running · 1 waiting")
    }

    @Test
    func `a platform out of the pool is not listed`() {
        #expect(StateSnapshot.mock(limits: .init(), pool: [Self.ios]).summary == "iOS 0/4 running · 0 waiting")
        #expect(StateSnapshot.mock(limits: .init()).summary == "Android 0/4 running · 0 waiting")
    }

    @Test
    func `a snapshot from an older daemon keeps the shared count`() throws {
        let json: String = #"{"slots":[],"queue":[],"maxRunning":5,"pool":[],"generatedAt":0}"#

        let snapshot: StateSnapshot = try Wire.decoder().decode(StateSnapshot.self, from: Data(json.utf8))

        #expect(snapshot.limits == nil)
        #expect(snapshot.summary == "0/5 running · 0 waiting")
    }

    @Test
    func `limits survive an encode decode round trip`() throws {
        let data: Data = try Wire.encoder().encode(StateSnapshot.mock(limits: .init(android: 6, ios: 1)))

        #expect(try Wire.decoder().decode(StateSnapshot.self, from: data).limits == .init(android: 6, ios: 1))
    }

    @Test
    func `the total of huge limits does not overflow`() {
        #expect(RunningLimits(android: .max, ios: .max).total == .max)
    }
}
