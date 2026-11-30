protocol AdbServer: Sendable {
    func kill() async throws
    func start() async throws
}
