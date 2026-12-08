import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct ScreenshotImage: Sendable {
    /// Claude's own resize threshold: the agent sees exactly the file.
    public static let agentMaxSize: Int = 1568

    public let width: Int
    public let height: Int
    private let image: CGImage

    public init(png: Data) throws {
        guard
            let source = CGImageSourceCreateWithData(png as CFData, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw ScreenshotImageError.undecodable }
        self.image = image
        width = image.width
        height = image.height
    }

    /// Crops to `rect` (device pixels, clamped to the screen), then scales so the long edge is at most `maxSize`.
    /// - Parameters:
    ///   - rect: area to keep, the whole screen when `nil`.
    ///   - maxSize: longest edge in pixels, `0` keeps the cropped size. Never upscales.
    ///   - format: output encoding.
    /// - Throws: ``ScreenshotImageError/emptyRect`` when nothing of `rect` is on screen.
    public func render(
        rect: ScreenshotRect? = nil,
        maxSize: Int = agentMaxSize,
        format: ScreenshotFormat = .png
    ) throws -> ScreenshotResult {
        let full: ScreenshotRect = .init(x: 0, y: 0, width: width, height: height)
        guard let area = (rect ?? full).clamped(toWidth: width, height: height) else {
            throw ScreenshotImageError.emptyRect
        }
        guard
            let cropped = area == full ? image : image.cropping(to: CGRect(x: area.x, y: area.y, width: area.width, height: area.height))
        else { throw ScreenshotImageError.emptyRect }

        let longEdge: Int = max(area.width, area.height)
        let scale: Double = maxSize > 0 && longEdge > maxSize ? Double(maxSize) / Double(longEdge) : 1
        let outWidth: Int = max(1, Int((Double(area.width) * scale).rounded()))
        let outHeight: Int = max(1, Int((Double(area.height) * scale).rounded()))

        let data: Data = try Self.encode(Self.draw(cropped, width: outWidth, height: outHeight), as: format)
        return .init(
            data: data,
            format: format,
            width: outWidth,
            height: outHeight,
            deviceWidth: width,
            deviceHeight: height,
            scale: scale,
            rect: area
        )
    }

    private static func draw(_ image: CGImage, width: Int, height: Int) throws -> CGImage {
        guard
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        else { throw ScreenshotImageError.encodingFailed }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let drawn = context.makeImage() else { throw ScreenshotImageError.encodingFailed }
        return drawn
    }

    private static func encode(_ image: CGImage, as format: ScreenshotFormat) throws -> Data {
        let output: NSMutableData = .init()
        let type: UTType
        var properties: [CFString: Any] = [:]
        switch format {
        case .png:
            type = .png
        case let .jpeg(quality):
            type = .jpeg
            properties[kCGImageDestinationLossyCompressionQuality] = Double(min(max(quality, 1), 100)) / 100
        }
        guard let destination = CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil) else {
            throw ScreenshotImageError.encodingFailed
        }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ScreenshotImageError.encodingFailed }
        return output as Data
    }
}
