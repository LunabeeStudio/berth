import BerthCore
import Foundation

struct FakeScreenCapture: ScreenCapture {
    let result: Result<Data, ScreenCaptureError>

    func capturePNG() async throws -> Data {
        try result.get()
    }
}
