import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

extension ScreenshotImage {
    /// A PNG of `width`×`height` pixels: flat grey, or deterministic noise when `noisy`.
    static func mockPNG(width: Int = 100, height: Int = 200, noisy: Bool = false) -> Data {
        var seed: UInt32 = 12345
        var pixels: [UInt8] = []
        pixels.reserveCapacity(width * height * 4)
        for _ in 0 ..< width * height {
            for _ in 0 ..< 3 {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                pixels.append(noisy ? UInt8(truncatingIfNeeded: seed >> 24) : 200)
            }
            pixels.append(255)
        }
        let image: CGImage = .init(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: CGDataProvider(data: Data(pixels) as CFData)!,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )!
        let output: NSMutableData = .init()
        let destination: CGImageDestination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
        return output as Data
    }
}
