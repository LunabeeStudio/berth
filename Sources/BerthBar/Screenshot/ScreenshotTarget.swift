import BerthCore

struct ScreenshotTarget: Sendable, Equatable {
    let platform: Platform
    let serial: String
    let model: String
    let instance: Int?

    var screenCapture: any ScreenCapture {
        switch platform {
        case .android: AndroidScreenCapture(serial: serial)
        case .ios: SimulatorScreenCapture(udid: serial)
        }
    }
}

extension ScreenshotTarget {
    init(slot: Slot, pool: [PoolEntry]) {
        self.init(platform: pool.platform(of: slot.model), serial: slot.serial, model: slot.model, instance: slot.instance)
    }

    init(device: PhysicalDevice) {
        self.init(platform: .android, serial: device.serial, model: device.model ?? device.serial, instance: nil)
    }
}
