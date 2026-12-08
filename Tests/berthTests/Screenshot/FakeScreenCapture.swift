import BerthCore
import Foundation

struct FakeScreenCapture: ScreenCapture {
    let png: Data

    func capturePNG() async throws -> Data { png }
}
