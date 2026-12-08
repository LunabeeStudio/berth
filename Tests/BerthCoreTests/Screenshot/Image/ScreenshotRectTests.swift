import Testing

@testable import BerthCore

@Suite
struct ScreenshotRectTests {
    @Test
    func `rect inside the screen is unchanged`() {
        let rect: ScreenshotRect = .init(x: 10, y: 20, width: 30, height: 40)

        #expect(rect.clamped(toWidth: 100, height: 100) == rect)
    }

    @Test
    func `negative origin is cut at zero`() {
        let rect: ScreenshotRect = .init(x: -10, y: -5, width: 30, height: 40)

        #expect(rect.clamped(toWidth: 100, height: 100) == ScreenshotRect(x: 0, y: 0, width: 20, height: 35))
    }

    @Test
    func `rect with nothing left is nil`() {
        #expect(ScreenshotRect(x: 100, y: 0, width: 10, height: 10).clamped(toWidth: 100, height: 100) == nil)
        #expect(ScreenshotRect(x: 0, y: 0, width: 0, height: 10).clamped(toWidth: 100, height: 100) == nil)
        #expect(ScreenshotRect(x: -20, y: 0, width: 10, height: 10).clamped(toWidth: 100, height: 100) == nil)
    }

    @Test
    func `padding grows every side`() {
        let rect: ScreenshotRect = .init(x: 10, y: 20, width: 30, height: 40)

        #expect(rect.padded(by: 5) == ScreenshotRect(x: 5, y: 15, width: 40, height: 50))
    }
}
