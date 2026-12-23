import BerthCore
import Observation

@Observable
@MainActor
final class RunningLimitActions {
    private(set) var caption: String?
    private var pending: [Platform: Int] = [:]
    @ObservationIgnored private var sending: [Platform: Task<Void, Never>] = [:]
    @ObservationIgnored private let actions: any DaemonActions

    init(actions: any DaemonActions = DaemonClientActions()) {
        self.actions = actions
    }

    func limit(for platform: Platform, in limits: RunningLimits) -> Int {
        pending[platform] ?? limits[platform]
    }

    /// One request at a time per platform: clicks made meanwhile are merged into the next one, so the last value wins.
    @discardableResult
    func set(_ limit: Int, for platform: Platform) -> Task<Void, Never> {
        caption = nil
        pending[platform] = limit
        if let current = sending[platform] { return current }
        let task: Task<Void, Never> = Task { await send(platform) }
        sending[platform] = task
        return task
    }

    /// The daemon acknowledges on another connection than its snapshots, so the value set here stays shown until one brings a new limit.
    func snapshotChanged(for platform: Platform) {
        guard sending[platform] == nil else { return }
        pending[platform] = nil
    }

    private func send(_ platform: Platform) async {
        var sent: Int?
        while let limit = pending[platform], limit != sent {
            sent = limit
            do {
                try await actions.setLimit(limit, for: platform)
                caption = nil
            } catch {
                caption = "\(error)"
                if pending[platform] == limit { pending[platform] = nil }
            }
        }
        sending[platform] = nil
    }
}
