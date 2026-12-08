@testable import BerthCore

extension StateSnapshot {
    static func single(serial: String, model: String, state: SlotState, label: String? = nil, instance: Int? = 1) -> StateSnapshot {
        .mock(
            slots: [.mock(serial: serial, model: model, state: state, lease: label.map { .mock(label: $0) }, instance: instance)],
            pool: [
                .init(name: "Pixel_9", platform: .android, maxInstances: 1),
                .init(name: "iPhone 17", platform: .ios, maxInstances: 1),
            ]
        )
    }
}
