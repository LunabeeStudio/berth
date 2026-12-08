import BerthCore

enum LeasedSlotError: Error, Equatable, CustomStringConvertible {
    case notABerthDevice(String)
    case notLeased(serial: String, state: SlotState)

    var description: String {
        switch self {
        case let .notABerthDevice(serial): "\(serial) is not a berth device"
        case let .notLeased(serial, state): "\(serial) is \(state.rawValue), claim it first"
        }
    }
}
