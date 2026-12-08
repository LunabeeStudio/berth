import BerthCore

enum MirrorResolver {
    static func resolve(serial: String, in snapshot: StateSnapshot) throws -> MirrorTarget {
        let leased: LeasedSlot = try LeasedSlotResolver.resolve(serial: serial, in: snapshot)
        switch leased.platform {
        case .android: return .android(serial: leased.slot.serial, name: leased.slot.displayName)
        case .ios: return .ios(udid: leased.slot.serial)
        }
    }
}
