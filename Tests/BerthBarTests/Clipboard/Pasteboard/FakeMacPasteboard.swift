import Foundation

@testable import BerthBar

@MainActor
final class FakeMacPasteboard: MacPasteboard {
    private(set) var content: String?
    private(set) var png: Data?
    private(set) var writes: Int = 0

    init(content: String? = nil) {
        self.content = content
    }

    func replaceContents(with text: String) {
        content = text
        png = nil
        writes += 1
    }

    func replaceContents(withPNG data: Data) {
        content = nil
        png = data
        writes += 1
    }
}
