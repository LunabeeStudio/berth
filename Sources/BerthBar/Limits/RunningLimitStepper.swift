import BerthCore
import SwiftUI

struct RunningLimitStepper: View {
    let platform: Platform
    let running: Int
    let limits: RunningLimits
    let actions: RunningLimitActions

    private var limit: Int { actions.limit(for: platform, in: limits) }

    var body: some View {
        HStack(spacing: 4) {
            Text("\(platform.displayName) \(running)/\(limit) running")
            Stepper(
                "\(platform.displayName) running limit",
                onIncrement: limit < .max ? { actions.set(limit + 1, for: platform) } : nil,
                onDecrement: limit > RunningLimits.minimum ? { actions.set(limit - 1, for: platform) } : nil
            )
            .labelsHidden()
        }
        .onChange(of: limits[platform], initial: true) { actions.snapshotChanged(for: platform) }
        .help("How many \(platform.displayName) devices berth runs at once. maxInstances in config.json also limits each one.")
    }
}
