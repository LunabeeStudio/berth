import Testing

@testable import BerthBar
@testable import BerthCore

@Suite
struct ScreenshotTargetTests {
    private let pool: [PoolEntry] = [
        .init(name: "Pixel_9", platform: .android, maxInstances: 2),
        .init(name: "iPhone 16", platform: .ios, maxInstances: 2)
    ]

    @Test
    func `an android slot captures with adb`() {
        let target: ScreenshotTarget = .init(slot: .mock(serial: "emulator-5554", model: "Pixel_9", instance: 2), pool: pool)

        #expect(target == .init(platform: .android, serial: "emulator-5554", model: "Pixel_9", instance: 2))
        #expect(target.screenCapture is AndroidScreenCapture)
    }

    @Test
    func `an ios simulator slot captures with simctl`() {
        let target: ScreenshotTarget = .init(slot: .mock(serial: "UDID-1", model: "iPhone 16", instance: 1), pool: pool)

        #expect(target.platform == .ios)
        #expect(target.screenCapture is SimulatorScreenCapture)
    }

    @Test
    func `a device row is named after its model`() {
        let target: ScreenshotTarget = .init(device: .mock(serial: "R3CT312YV5B", model: "SM_S901B"))

        #expect(target == .init(platform: .android, serial: "R3CT312YV5B", model: "SM_S901B", instance: nil))
    }

    @Test
    func `a device row without a model is named after its serial`() {
        let target: ScreenshotTarget = .init(device: .mock(serial: "192.168.1.20:5555", model: nil))

        #expect(target.model == "192.168.1.20:5555")
    }
}
