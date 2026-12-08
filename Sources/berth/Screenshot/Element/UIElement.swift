import BerthCore

struct UIElement: Equatable {
    let resourceID: String
    let bounds: ScreenshotRect

    func matches(_ id: String) -> Bool {
        resourceID == id || resourceID.components(separatedBy: ":id/").dropFirst().last == id
    }
}
