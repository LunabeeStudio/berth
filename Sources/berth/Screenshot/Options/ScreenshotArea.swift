import BerthCore

enum ScreenshotArea: Equatable {
    case full
    case rect(ScreenshotRect)
    case element(id: String, padding: Int)
}
