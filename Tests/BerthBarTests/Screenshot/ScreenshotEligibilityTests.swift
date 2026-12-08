import Testing

@testable import BerthBar
@testable import BerthCore

@Suite
struct ScreenshotEligibilityTests {
    @Test(arguments: [SlotState.free, .leased])
    func `a slot in a readable state shows the button`(state: SlotState) {
        #expect(ScreenshotEligibility.showsScreenshotButton(.mock(state: state)))
    }

    @Test(arguments: [SlotState.free, .leased])
    func `a windowed slot shows the button too`(state: SlotState) {
        #expect(ScreenshotEligibility.showsScreenshotButton(.mock(state: state, windowed: true)))
    }

    @Test(arguments: [SlotState.booting, .resetting, .stopping, .preparing])
    func `no button while the slot is not free or leased`(state: SlotState) {
        #expect(!ScreenshotEligibility.showsScreenshotButton(.mock(state: state)))
    }

    @Test
    func `a device in adb state device shows the button`() {
        #expect(ScreenshotEligibility.showsScreenshotButton(.mock(state: .device)))
    }

    @Test(arguments: [AdbState.offline, .unauthorized])
    func `no button on a device in another adb state`(state: AdbState) {
        #expect(!ScreenshotEligibility.showsScreenshotButton(.mock(state: state)))
    }
}
