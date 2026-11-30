import Observation

@Observable
@MainActor
final class AdbRestartAction {
    private(set) var isRestarting: Bool = false
    private(set) var caption: String?
    private let server: any AdbServer

    init(server: any AdbServer = SdkAdbServer()) {
        self.server = server
    }

    @discardableResult
    func restart() -> Task<Void, Never> {
        guard !isRestarting else { return Task {} }
        isRestarting = true
        caption = nil
        return Task { [weak self, server] in
            do {
                try await server.kill()
                try await server.start()
            } catch {
                self?.caption = "\(error)"
            }
            self?.isRestarting = false
        }
    }
}
