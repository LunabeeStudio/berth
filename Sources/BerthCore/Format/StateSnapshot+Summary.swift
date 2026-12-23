import Foundation

extension StateSnapshot {
    public var summary: String {
        guard let limits else { return "\(slots.count)/\(maxRunning) running · \(queue.count) waiting" }
        let counts: String = platforms.map { "\($0.displayName) \(runningCount(on: $0))/\(limits[$0])" }.joined(separator: " · ")
        return "\(counts) running · \(queue.count) waiting"
    }

    /// Platforms worth a count: those of the pool or with a running device, Android when there is neither.
    public var platforms: [Platform] {
        let used: [Platform] = Platform.allCases.filter { platform in
            pool.contains { $0.platform == platform } || runningCount(on: platform) > 0
        }
        return used.isEmpty ? [.android] : used
    }

    public func runningCount(on platform: Platform) -> Int {
        slots.count { pool.platform(of: $0.model) == platform }
    }

    public func adbNotice(now: Date) -> String? {
        AdbInstability.notice(restartedAt: adbRestartedAt, now: now)
    }
}
