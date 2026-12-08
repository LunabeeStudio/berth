import BerthCore
import Testing

@testable import berth

@Suite
struct UIAutomatorDumpTests {
    static let sample: String = """
    <?xml version='1.0' encoding='UTF-8' standalone='yes' ?>
    <hierarchy rotation="0">
      <node index="0" text="" resource-id="" class="android.widget.FrameLayout" package="com.app" bounds="[0,0][1080,2400]">
        <node index="0" text="" resource-id="com.app:id/content" class="android.view.ViewGroup" bounds="[0,63][1080,2337]">
          <node index="0" text="Log in" resource-id="com.app:id/login" class="android.widget.Button" bounds="[108,1200][972,1356]" />
          <node index="1" text="Sign &amp; go" resource-id="com.other:id/login" class="android.widget.Button" bounds="[108,1400][972,1500]" />
          <node index="2" text="" resource-id="loginForm" class="android.view.View" bounds="[0,100][1080,200]" />
        </node>
      </node>
    </hierarchy>
    """

    @Test
    func `nodes with a resource id keep their bounds in dump order`() throws {
        let dump: UIAutomatorDump = try .init(xml: Self.sample)

        #expect(dump.elements.map(\.resourceID) == ["com.app:id/content", "com.app:id/login", "com.other:id/login", "loginForm"])
        #expect(dump.elements[1].bounds == ScreenshotRect(x: 108, y: 1200, width: 864, height: 156))
    }

    @Test
    func `full resource id matches exactly`() throws {
        let dump: UIAutomatorDump = try .init(xml: Self.sample)

        #expect(dump.elements(matching: "com.other:id/login").map(\.bounds.y) == [1400])
    }

    @Test
    func `short id matches the part after id slash, first in dump order`() throws {
        let dump: UIAutomatorDump = try .init(xml: Self.sample)

        #expect(dump.elements(matching: "login").map(\.bounds.y) == [1200, 1400])
    }

    @Test
    func `text and a partial id do not match`() throws {
        let dump: UIAutomatorDump = try .init(xml: Self.sample)

        #expect(dump.elements(matching: "Log in").isEmpty)
        #expect(dump.elements(matching: "log").isEmpty)
        #expect(dump.elements(matching: "app:id/login").isEmpty)
    }

    @Test
    func `a node without readable bounds is skipped`() throws {
        let dump: UIAutomatorDump = try .init(xml: "<hierarchy><node resource-id=\"a:id/b\" bounds=\"oops\" /></hierarchy>")

        #expect(dump.elements.isEmpty)
    }

    @Test
    func `bounds with negative corners are read`() {
        #expect(UIAutomatorDump.bounds(of: "[-20,10][100,60]") == ScreenshotRect(x: -20, y: 10, width: 120, height: 50))
    }

    @Test
    func `text that is not xml throws`() {
        #expect(throws: ScreenshotError.self) {
            try UIAutomatorDump(xml: "ERROR: null root node")
        }
    }
}
