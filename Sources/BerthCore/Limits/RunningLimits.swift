public struct RunningLimits: Codable, Sendable, Hashable {
    public static let minimum: Int = 1

    public var android: Int
    public var ios: Int

    public var total: Int {
        let (sum, overflow): (Int, Bool) = android.addingReportingOverflow(ios)
        return overflow ? .max : sum
    }

    public init(android: Int = 4, ios: Int = 4) {
        self.android = android
        self.ios = ios
    }

    public subscript(platform: Platform) -> Int {
        get {
            switch platform {
            case .android: android
            case .ios: ios
            }
        }
        set {
            switch platform {
            case .android: android = newValue
            case .ios: ios = newValue
            }
        }
    }
}
