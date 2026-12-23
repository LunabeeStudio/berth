public enum Platform: String, Codable, Sendable, Hashable, CaseIterable {
    case android
    case ios

    public var displayName: String {
        switch self {
        case .android: "Android"
        case .ios: "iOS"
        }
    }

    public var deviceKind: String {
        switch self {
        case .android: "AVD"
        case .ios: "simulator"
        }
    }
}
