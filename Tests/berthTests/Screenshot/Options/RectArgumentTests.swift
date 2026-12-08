import BerthCore
import Testing

@testable import berth

@Suite
struct RectArgumentTests {
    @Test
    func `four comma separated integers make a rect`() {
        #expect(RectArgument(argument: "0,10,540,1200")?.rect == ScreenshotRect(x: 0, y: 10, width: 540, height: 1200))
    }

    @Test(arguments: ["", "1,2,3", "1,2,3,4,5", "a,b,c,d", "1,2,3,", "1.5,2,3,4"])
    func `anything else is rejected`(argument: String) {
        #expect(RectArgument(argument: argument) == nil)
    }
}
