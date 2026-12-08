import BerthCore

enum ScreenshotEligibility {
    static func showsScreenshotButton(_ slot: Slot) -> Bool {
        slot.state == .free || slot.state == .leased
    }

    static func showsScreenshotButton(_ device: PhysicalDevice) -> Bool {
        device.state == .device
    }
}
