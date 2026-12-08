import BerthCore
import Foundation

struct UIAutomatorDump {
    let elements: [UIElement]

    init(xml: String) throws {
        let collector: Collector = .init()
        let parser: XMLParser = .init(data: Data(xml.utf8))
        parser.delegate = collector
        guard parser.parse() else { throw ScreenshotError.dumpFailed("uiautomator dump is not readable XML") }
        elements = collector.elements
    }

    /// - Returns: elements whose `resource-id` is `id`, or whose part after `:id/` is `id`, in dump order.
    func elements(matching id: String) -> [UIElement] {
        elements.filter { $0.matches(id) }
    }

    static func bounds(of text: String) -> ScreenshotRect? {
        let numbers: [Int] = text.split(whereSeparator: { !($0.isNumber || $0 == "-") }).compactMap { Int($0) }
        guard numbers.count == 4 else { return nil }
        return .init(x: numbers[0], y: numbers[1], width: numbers[2] - numbers[0], height: numbers[3] - numbers[1])
    }
}

private extension UIAutomatorDump {
    final class Collector: NSObject, XMLParserDelegate {
        private(set) var elements: [UIElement] = []

        func parser(
            _ parser: XMLParser,
            didStartElement elementName: String,
            namespaceURI: String?,
            qualifiedName qName: String?,
            attributes attributeDict: [String: String]
        ) {
            guard
                elementName == "node",
                let id = attributeDict["resource-id"], !id.isEmpty,
                let bounds = UIAutomatorDump.bounds(of: attributeDict["bounds"] ?? "")
            else { return }
            elements.append(.init(resourceID: id, bounds: bounds))
        }
    }
}
