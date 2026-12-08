import ArgumentParser
import BerthCore
import Testing

@testable import berth

@Suite
struct ScreenshotOptionsTests {
    private static func isUsageError(_ arguments: [String]) -> Bool {
        do {
            _ = try ScreenshotOptions.parse(arguments)
            return false
        } catch {
            return ScreenshotOptions.exitCode(for: error) == .validationFailure
        }
    }

    @Test
    func `no flag captures the full screen as png limited to 1568`() throws {
        let options: ScreenshotOptions = try .parse([])

        #expect(options.area == .full)
        #expect(options.format == .png)
        #expect(options.maxSize == 1568)
        #expect(options.output == nil)
        #expect(!options.json)
    }

    @Test
    func `rect flag is parsed in device pixels`() throws {
        let options: ScreenshotOptions = try .parse(["--rect", "0,0,540,1200"])

        #expect(options.area == .rect(.init(x: 0, y: 0, width: 540, height: 1200)))
    }

    @Test
    func `id flag defaults to no padding`() throws {
        #expect(try ScreenshotOptions.parse(["--id", "login"]).area == .element(id: "login", padding: 0))
        #expect(try ScreenshotOptions.parse(["--id", "login", "--padding", "16"]).area == .element(id: "login", padding: 16))
    }

    @Test
    func `jpeg defaults to quality 80 and quality overrides it`() throws {
        #expect(try ScreenshotOptions.parse(["--jpeg"]).format == .jpeg(quality: 80))
        #expect(try ScreenshotOptions.parse(["--jpeg", "--quality", "60"]).format == .jpeg(quality: 60))
    }

    @Test
    func `max size zero and output are accepted`() throws {
        let options: ScreenshotOptions = try .parse(["--max-size", "0", "-o", "/tmp/x/", "--json"])

        #expect(options.maxSize == 0)
        #expect(options.output == "/tmp/x/")
        #expect(options.json)
    }

    @Test(arguments: [
        ["--rect", "0,0,1,1", "--id", "login"],
        ["--padding", "8"],
        ["--padding", "-1", "--id", "login"],
        ["--quality", "60"],
        ["--jpeg", "--quality", "0"],
        ["--jpeg", "--quality", "101"],
        ["--rect", "1,2,3"],
        ["--max-size", "-5"],
    ])
    func `invalid combinations are usage errors`(arguments: [String]) {
        #expect(Self.isUsageError(arguments))
    }
}
