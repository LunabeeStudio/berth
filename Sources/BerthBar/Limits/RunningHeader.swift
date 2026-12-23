import BerthCore
import SwiftUI

struct RunningHeader: View {
    let snapshot: StateSnapshot
    let actions: RunningLimitActions

    var body: some View {
        if let limits = snapshot.limits {
            HStack(spacing: 16) {
                ForEach(snapshot.platforms, id: \.self) { platform in
                    RunningLimitStepper(platform: platform, running: snapshot.runningCount(on: platform), limits: limits, actions: actions)
                }
                Text("\(snapshot.queue.count) waiting")
            }
        } else {
            Text(snapshot.summary)
        }
    }
}
