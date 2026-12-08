import BerthCore

enum LeasedSlotResolver {
    static func resolve(serial: String, in snapshot: StateSnapshot) throws -> LeasedSlot {
        guard let slot = snapshot.slots.first(where: { $0.serial == serial }) else {
            throw LeasedSlotError.notABerthDevice(serial)
        }
        guard slot.state == .leased else { throw LeasedSlotError.notLeased(serial: serial, state: slot.state) }
        return .init(slot: slot, platform: snapshot.pool.platform(of: slot.model))
    }
}
