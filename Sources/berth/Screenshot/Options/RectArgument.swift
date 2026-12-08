import ArgumentParser
import BerthCore

struct RectArgument: ExpressibleByArgument, Equatable {
    let rect: ScreenshotRect

    init(rect: ScreenshotRect) {
        self.rect = rect
    }

    init?(argument: String) {
        let parts: [Int?] = argument.split(separator: ",", omittingEmptySubsequences: false).map { Int($0) }
        let values: [Int] = parts.compactMap { $0 }
        guard parts.count == 4, values.count == 4 else { return nil }
        self.init(rect: .init(x: values[0], y: values[1], width: values[2], height: values[3]))
    }
}
