import SwiftUI

struct ScreenshotButton: View {
    let target: ScreenshotTarget
    let actions: ScreenshotActions

    var body: some View {
        Button { actions.capture(target) } label: { Image(systemName: "camera") }
            .buttonStyle(.borderless)
            .help("Screenshot to \(actions.folder.displayPath) and clipboard")
    }
}
