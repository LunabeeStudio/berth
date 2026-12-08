import BerthCore
import Testing

@testable import berth

@Suite
struct MirrorResolverTests {
    @Test
    func `leased android emulator resolves to an android target`() throws {
        let snapshot: StateSnapshot = .single(serial: "emulator-5554", model: "Pixel_9", state: .leased)

        #expect(try MirrorResolver.resolve(serial: "emulator-5554", in: snapshot) == .android(serial: "emulator-5554", name: "Pixel_9 - 1"))
    }

    @Test
    func `leased simulator resolves to an ios target`() throws {
        let snapshot: StateSnapshot = .single(serial: "UDID-1", model: "iPhone 17", state: .leased)

        #expect(try MirrorResolver.resolve(serial: "UDID-1", in: snapshot) == .ios(udid: "UDID-1"))
    }

    @Test
    func `a device that is not leased is refused with the shared error`() {
        let snapshot: StateSnapshot = .single(serial: "emulator-5554", model: "Pixel_9", state: .free)

        #expect(throws: LeasedSlotError.notLeased(serial: "emulator-5554", state: .free)) {
            try MirrorResolver.resolve(serial: "emulator-5554", in: snapshot)
        }
    }
}
