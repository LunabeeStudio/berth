import Foundation
import Testing

@testable import BerthCore

@Suite
struct ModelDecodingTests {
    @Test
    func `a slot saved before windowed existed decodes as headless`() throws {
        let json: String = #"{"serial":"emulator-5554","model":"Pixel","state":"free","stateSince":0,"generation":1}"#

        let slot: Slot = try Wire.decoder().decode(Slot.self, from: Data(json.utf8))

        #expect(slot.windowed == false)
    }

    @Test
    func `a slot saved before instance existed decodes as unnumbered`() throws {
        let json: String = #"{"serial":"emulator-5554","model":"Pixel","state":"free","stateSince":0,"generation":1}"#

        let slot: Slot = try Wire.decoder().decode(Slot.self, from: Data(json.utf8))

        #expect(slot.instance == nil)
        #expect(slot.displayName == "Pixel")
    }

    @Test
    func `windowed survives an encode decode round trip`() throws {
        let slot: Slot = .mock(windowed: true)

        let data: Data = try Wire.encoder().encode(slot)

        #expect(try Wire.decoder().decode(Slot.self, from: data).windowed)
    }

    @Test
    func `a lease saved before manual existed decodes as agent lease`() throws {
        let json: String = #"{"id":"a","owner":{"pid":1,"name":"x"},"grantedAt":0,"expiresAt":0,"acknowledged":true}"#

        let lease: Lease = try Wire.decoder().decode(Lease.self, from: Data(json.utf8))

        #expect(lease.manual == false)
    }

    @Test
    func `a snapshot saved before adbRestartedAt existed decodes with no notice`() throws {
        let json: String = #"{"slots":[],"queue":[],"maxRunning":2,"pool":[],"generatedAt":0}"#

        let snapshot: StateSnapshot = try Wire.decoder().decode(StateSnapshot.self, from: Data(json.utf8))

        #expect(snapshot.adbRestartedAt == nil)
        #expect(snapshot.adbNotice(now: .init(timeIntervalSince1970: 0)) == nil)
    }

    @Test
    func `adbRestartedAt survives an encode decode round trip`() throws {
        let restartedAt: Date = .init(timeIntervalSince1970: 100)

        let data: Data = try Wire.encoder().encode(StateSnapshot.mock(adbRestartedAt: restartedAt))

        #expect(try Wire.decoder().decode(StateSnapshot.self, from: data).adbRestartedAt == restartedAt)
    }

    @Test
    func `a snapshot saved before devices existed decodes with no devices`() throws {
        let json: String = #"{"slots":[],"queue":[],"maxRunning":2,"pool":[],"generatedAt":0}"#

        let snapshot: StateSnapshot = try Wire.decoder().decode(StateSnapshot.self, from: Data(json.utf8))

        #expect(snapshot.devices.isEmpty)
    }

    @Test
    func `devices survive an encode decode round trip`() throws {
        let device: PhysicalDevice = .mock(model: nil, state: .other("no permissions"))

        let data: Data = try Wire.encoder().encode(StateSnapshot.mock(devices: [device]))

        #expect(try Wire.decoder().decode(StateSnapshot.self, from: data).devices == [device])
    }

    @Test
    func `a snapshot saved before iosDevices existed decodes with no iOS device`() throws {
        let json: String = #"{"slots":[],"queue":[],"maxRunning":2,"pool":[],"generatedAt":0}"#

        let snapshot: StateSnapshot = try Wire.decoder().decode(StateSnapshot.self, from: Data(json.utf8))

        #expect(snapshot.iosDevices.isEmpty)
    }

    @Test
    func `iOS devices survive an encode decode round trip`() throws {
        let snapshot: StateSnapshot = .mock(iosDevices: [.mock(name: nil, trusted: false)])

        let decoded: StateSnapshot = try Wire.decoder().decode(StateSnapshot.self, from: Wire.encoder().encode(snapshot))

        #expect(decoded.iosDevices == snapshot.iosDevices)
    }

    @Test
    func `a snapshot saved before snapshotIssues existed decodes with none`() throws {
        let json: String = #"{"slots":[],"queue":[],"maxRunning":2,"pool":[],"generatedAt":0}"#

        let snapshot: StateSnapshot = try Wire.decoder().decode(StateSnapshot.self, from: Data(json.utf8))

        #expect(snapshot.snapshotIssues.isEmpty)
    }

    @Test
    func `snapshotIssues survive an encode decode round trip`() throws {
        let issues: [SnapshotIssue] = [.mock(status: .failed, reason: "disk full")]

        let data: Data = try Wire.encoder().encode(StateSnapshot.mock(snapshotIssues: issues))

        #expect(try Wire.decoder().decode(StateSnapshot.self, from: data).snapshotIssues == issues)
    }
}
