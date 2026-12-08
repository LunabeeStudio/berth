import Foundation

@MainActor
protocol MacPasteboard {
    func replaceContents(with text: String)
    func replaceContents(withPNG data: Data)
}
