import BerthCore
import Foundation

struct ScreenshotFlow: Sendable {
    typealias CaptureFactory = @Sendable (LeasedSlot) -> any ScreenCapture
    typealias HierarchyFactory = @Sendable (LeasedSlot) -> any UIHierarchySource

    static let systemCapture: CaptureFactory = { leased in
        switch leased.platform {
        case .android: AndroidScreenCapture(serial: leased.slot.serial)
        case .ios: SimulatorScreenCapture(udid: leased.slot.serial)
        }
    }

    private let capture: CaptureFactory
    private let hierarchy: HierarchyFactory
    private let now: @Sendable () -> Date

    init(
        capture: @escaping CaptureFactory = Self.systemCapture,
        hierarchy: @escaping HierarchyFactory = { AndroidUIHierarchySource(serial: $0.slot.serial) },
        now: @escaping @Sendable () -> Date = { .now }
    ) {
        self.capture = capture
        self.hierarchy = hierarchy
        self.now = now
    }

    func run(
        _ leased: LeasedSlot,
        area: ScreenshotArea,
        maxSize: Int,
        format: ScreenshotFormat,
        destination: ScreenshotDestination
    ) async throws -> ScreenshotReport {
        let crop: Crop = try await crop(for: area, in: leased)
        let image: ScreenshotImage = try .init(png: try await capture(leased).capturePNG())
        let result: ScreenshotResult = try image.render(rect: crop.rect, maxSize: maxSize, format: format)
        let name: ScreenshotName = .init(
            label: leased.slot.lease?.label,
            model: leased.slot.model,
            instance: leased.slot.instance,
            date: now(),
            tag: crop.tag,
            format: format
        )
        let url: URL = try destination.url(for: name)
        do {
            try result.data.write(to: url)
        } catch {
            throw ScreenshotError.cannotWrite(path: url.path, reason: error.localizedDescription)
        }
        return .init(url: url, result: result, notices: crop.notices)
    }

    private func crop(for area: ScreenshotArea, in leased: LeasedSlot) async throws -> Crop {
        switch area {
        case .full:
            return .init(rect: nil, tag: nil, notices: [])
        case let .rect(rect):
            return .init(rect: rect, tag: .area, notices: [])
        case let .element(id, padding):
            guard leased.platform == .android else { throw ScreenshotError.idIsAndroidOnly }
            let dump: UIAutomatorDump = try .init(xml: try await hierarchy(leased).xml())
            let matches: [UIElement] = dump.elements(matching: id)
            guard let first = matches.first else { throw ScreenshotError.noElement(id) }
            return .init(
                rect: first.bounds.padded(by: padding),
                tag: .element(id: id),
                notices: matches.count > 1 ? ["\(matches.count) matches for \(id), used the first"] : []
            )
        }
    }
}

private extension ScreenshotFlow {
    struct Crop {
        let rect: ScreenshotRect?
        let tag: ScreenshotName.Tag?
        let notices: [String]
    }
}
