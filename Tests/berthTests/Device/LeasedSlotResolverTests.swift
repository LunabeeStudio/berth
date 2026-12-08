import BerthCore
import Testing

@testable import berth

@Suite
struct LeasedSlotResolverTests {
    @Test
    func `leased emulator resolves to its slot and platform`() throws {
        let snapshot: StateSnapshot = .single(serial: "emulator-5554", model: "Pixel_9", state: .leased)

        let leased: LeasedSlot = try LeasedSlotResolver.resolve(serial: "emulator-5554", in: snapshot)

        #expect(leased.slot.serial == "emulator-5554")
        #expect(leased.platform == .android)
    }

    @Test
    func `leased simulator resolves to the ios platform`() throws {
        let snapshot: StateSnapshot = .single(serial: "UDID-1", model: "iPhone 17", state: .leased)

        #expect(try LeasedSlotResolver.resolve(serial: "UDID-1", in: snapshot).platform == .ios)
    }

    @Test(arguments: [SlotState.free, .booting, .resetting, .stopping])
    func `a device that is not leased asks to claim it first`(state: SlotState) {
        let snapshot: StateSnapshot = .single(serial: "emulator-5554", model: "Pixel_9", state: state)

        #expect(throws: LeasedSlotError.notLeased(serial: "emulator-5554", state: state)) {
            try LeasedSlotResolver.resolve(serial: "emulator-5554", in: snapshot)
        }
    }

    @Test
    func `unknown serial is not a berth device`() {
        let snapshot: StateSnapshot = .single(serial: "emulator-5554", model: "Pixel_9", state: .leased)

        #expect(throws: LeasedSlotError.notABerthDevice("foo")) {
            try LeasedSlotResolver.resolve(serial: "foo", in: snapshot)
        }
    }

    @Test
    func `error messages match the documented text`() {
        #expect("\(LeasedSlotError.notABerthDevice("foo"))" == "foo is not a berth device")
        #expect("\(LeasedSlotError.notLeased(serial: "emulator-5554", state: .free))" == "emulator-5554 is free, claim it first")
    }
}
