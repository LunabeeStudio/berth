import ArgumentParser
import BerthCore

struct ScreenshotOptions: ParsableArguments {
    @Option(help: "Crop to x,y,w,h in device pixels (the pixels `adb shell input tap` uses). Clamped to the screen.")
    var rect: RectArgument?

    @Option(help: "Crop to the Android element with this resource-id (com.app:id/login) or its short id (login).")
    var id: String?

    @Option(help: "Device pixels added around the --id element. Needs --id.")
    var padding: Int?

    @Option(name: .customLong("max-size"), help: "Longest edge in pixels, 0 keeps device resolution.")
    var maxSize: Int = ScreenshotImage.agentMaxSize

    @Flag(help: "Write JPEG instead of PNG.")
    var jpeg: Bool = false

    @Option(help: "JPEG quality, 1-100 (default 80). Needs --jpeg.")
    var quality: Int?

    @Option(name: .shortAndLong, help: "File to write, or a folder (existing or ending in /) that receives the generated name.")
    var output: String?

    @Flag(help: "Print one JSON object instead of only the path.")
    var json: Bool = false

    var area: ScreenshotArea {
        if let rect { return .rect(rect.rect) }
        if let id { return .element(id: id, padding: padding ?? 0) }
        return .full
    }

    var format: ScreenshotFormat {
        jpeg ? .jpeg(quality: quality ?? ScreenshotFormat.defaultJPEGQuality) : .png
    }

    func validate() throws {
        if rect != nil && id != nil { throw ValidationError("--rect and --id cannot be combined") }
        if padding != nil && id == nil { throw ValidationError("--padding needs --id") }
        if let padding, padding < 0 { throw ValidationError("--padding must be 0 or more") }
        if maxSize < 0 { throw ValidationError("--max-size must be 0 or more") }
        if quality != nil && !jpeg { throw ValidationError("--quality needs --jpeg") }
        if let quality, !(1...100).contains(quality) { throw ValidationError("--quality must be between 1 and 100") }
    }
}
