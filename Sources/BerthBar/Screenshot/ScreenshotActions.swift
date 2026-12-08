import BerthCore
import Foundation
import Observation

@Observable
@MainActor
final class ScreenshotActions {
    let folder: ScreenshotFolderSetting
    private(set) var caption: String?
    @ObservationIgnored private var captures: [String: Task<Void, Never>] = [:]
    private let screenCapture: @Sendable (ScreenshotTarget) -> any ScreenCapture
    private let pasteboard: any MacPasteboard
    private let now: @Sendable () -> Date

    init(
        folder: ScreenshotFolderSetting,
        pasteboard: any MacPasteboard = SystemMacPasteboard(),
        screenCapture: @escaping @Sendable (ScreenshotTarget) -> any ScreenCapture = { $0.screenCapture },
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.folder = folder
        self.pasteboard = pasteboard
        self.screenCapture = screenCapture
        self.now = now
    }

    @discardableResult
    func capture(_ target: ScreenshotTarget) -> Task<Void, Never> {
        if let running = captures[target.serial] { return running }
        caption = "Capturing \(target.serial)…"
        let inFlight: Task<Void, Never> = Task { [weak self, screenCapture] in
            do {
                let png: Data = try await screenCapture(target).capturePNG()
                self?.publish(png, from: target)
            } catch {
                self?.caption = "\(error)"
            }
            self?.captures[target.serial] = nil
        }
        captures[target.serial] = inFlight
        return inFlight
    }

    private func publish(_ png: Data, from target: ScreenshotTarget) {
        do {
            let file: URL = try save(png, from: target)
            caption = "Saved \(file.lastPathComponent), copied"
        } catch {
            caption = "\(error)"
        }
        pasteboard.replaceContents(withPNG: png)
    }

    private func save(_ png: Data, from target: ScreenshotTarget) throws -> URL {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw ScreenshotSaveError.folderMissing(path: folder.displayPath)
        }
        let name: ScreenshotName = .init(label: nil, model: target.model, instance: target.instance, date: now())
        let file: URL = name.url(in: folder.url)
        do {
            try png.write(to: file, options: .atomic)
        } catch {
            throw ScreenshotSaveError.writeFailed(path: folder.displayPath, reason: error.localizedDescription)
        }
        return file
    }
}
