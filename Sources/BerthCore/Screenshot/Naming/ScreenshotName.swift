import Foundation

public struct ScreenshotName: Sendable, Equatable {
    public enum Tag: Sendable, Equatable {
        case element(id: String)
        case area
    }

    private static let allowed: Set<Character> = .init("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.")

    public let label: String?
    public let model: String
    public let instance: Int?
    public let date: Date
    public let tag: Tag?
    public let format: ScreenshotFormat

    /// - Parameter label: lease label; pass `nil` to name the file after the device.
    public init(label: String?, model: String, instance: Int?, date: Date, tag: Tag? = nil, format: ScreenshotFormat = .png) {
        self.label = label
        self.model = model
        self.instance = instance
        self.date = date
        self.tag = tag
        self.format = format
    }

    public var fileName: String {
        fileName(collision: 1)
    }

    /// - Returns: the first free `<fileName>`, `-2`, `-3`… variant in `folder`.
    public func url(
        in folder: URL,
        exists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) -> URL {
        (1...).lazy
            .map { folder.appending(path: fileName(collision: $0)) }
            .first { !exists($0) }!
    }

    private var who: String {
        let device: String = instance.map { "\(model)-\($0)" } ?? model
        return Self.sanitized(label.flatMap { $0.isEmpty ? nil : $0 } ?? device)
    }

    private var tagSuffix: String {
        switch tag {
        case nil: ""
        case .area: "-rect"
        case let .element(id): "-" + Self.sanitized(id.components(separatedBy: ":id/").last ?? id)
        }
    }

    private func fileName(collision: Int) -> String {
        let stamp: String = Self.stamp(date)
        let counter: String = collision > 1 ? "-\(collision)" : ""
        return "\(who)-\(stamp)\(tagSuffix)\(counter).\(format.fileExtension)"
    }

    private static func stamp(_ date: Date) -> String {
        let formatter: DateFormatter = .init()
        formatter.locale = .init(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: date)
    }

    private static func sanitized(_ text: String) -> String {
        String(text.map { allowed.contains($0) ? $0 : "_" })
    }
}
