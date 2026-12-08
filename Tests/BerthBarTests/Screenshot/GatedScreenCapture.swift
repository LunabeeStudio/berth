import BerthCore
import Foundation
import Synchronization

final class GatedScreenCapture: ScreenCapture {
    private let png: Data
    private let gate: AsyncStream<Void>
    private let opener: AsyncStream<Void>.Continuation
    private let count: Mutex<Int> = .init(0)

    var captures: Int { count.withLock { $0 } }

    init(png: Data) {
        self.png = png
        (gate, opener) = AsyncStream.makeStream(of: Void.self)
    }

    func capturePNG() async throws -> Data {
        count.withLock { $0 += 1 }
        for await _ in gate { break }
        return png
    }

    func open() {
        opener.yield()
    }
}
