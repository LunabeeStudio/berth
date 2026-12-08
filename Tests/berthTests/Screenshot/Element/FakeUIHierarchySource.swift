@testable import berth

struct FakeUIHierarchySource: UIHierarchySource {
    let result: Result<String, ScreenshotError>

    func xml() async throws -> String { try result.get() }
}
