import BerthCore

struct DaemonClientActions: DaemonActions {
    func claim(_ request: ClaimRequest) async throws {
        _ = try await DaemonClient.claim(request, autoSpawn: false)
    }

    func prepare(_ request: PrepareRequest) async throws {
        _ = try await DaemonClient.prepare(request, autoSpawn: false)
    }

    func release(serial: String) async throws {
        _ = try await DaemonClient.call(.release(target: serial), autoSpawn: false)
    }

    func setLimit(_ limit: Int, for platform: Platform) async throws {
        _ = try await DaemonClient.call(.setLimit(platform: platform, limit: limit), autoSpawn: false)
    }
}
