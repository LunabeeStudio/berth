import Foundation
import Testing

@testable import BerthCore

@Suite
struct ScreenshotImageTests {
    @Test
    func `default render scales a Pixel screen to a 1568 long edge`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 1080, height: 2400))

        let result: ScreenshotResult = try image.render()

        #expect(result.width == 706)
        #expect(result.height == 1568)
        #expect(result.deviceWidth == 1080)
        #expect(result.deviceHeight == 2400)
        #expect(abs(result.scale - 1568.0 / 2400.0) < 0.0001)
        #expect(result.rect == ScreenshotRect(x: 0, y: 0, width: 1080, height: 2400))
    }

    @Test
    func `max size zero keeps device resolution`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 1080, height: 2400))

        let result: ScreenshotResult = try image.render(maxSize: 0)

        #expect(result.width == 1080)
        #expect(result.height == 2400)
        #expect(result.scale == 1)
    }

    @Test
    func `a capture below the limit is never upscaled`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 300, height: 600))

        let result: ScreenshotResult = try image.render(maxSize: 1568)

        #expect(result.width == 300)
        #expect(result.height == 600)
        #expect(result.scale == 1)
    }

    @Test
    func `rect crops device pixels before scaling`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 1080, height: 2400))

        let result: ScreenshotResult = try image.render(rect: .init(x: 0, y: 0, width: 540, height: 1200), maxSize: 0)

        #expect(result.width == 540)
        #expect(result.height == 1200)
        #expect(result.rect == ScreenshotRect(x: 0, y: 0, width: 540, height: 1200))
    }

    @Test
    func `rect past the screen edge is clamped`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 1080, height: 2400))

        let result: ScreenshotResult = try image.render(rect: .init(x: 900, y: 2300, width: 500, height: 500), maxSize: 0)

        #expect(result.rect == ScreenshotRect(x: 900, y: 2300, width: 180, height: 100))
        #expect(result.width == 180)
        #expect(result.height == 100)
    }

    @Test
    func `crop then scale applies the limit to the cropped size`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 1080, height: 2400))

        let result: ScreenshotResult = try image.render(rect: .init(x: 0, y: 0, width: 1000, height: 2000), maxSize: 1000)

        #expect(result.width == 500)
        #expect(result.height == 1000)
        #expect(result.scale == 0.5)
    }

    @Test
    func `rect fully outside the screen throws`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 100, height: 100))

        #expect(throws: ScreenshotImageError.emptyRect) {
            try image.render(rect: .init(x: 200, y: 0, width: 50, height: 50))
        }
    }

    @Test
    func `data that is not an image throws`() {
        #expect(throws: ScreenshotImageError.undecodable) {
            try ScreenshotImage(png: Data("not a png".utf8))
        }
    }

    @Test
    func `png output decodes back at the reported size`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 400, height: 800))

        let result: ScreenshotResult = try image.render(maxSize: 200)
        let decoded: ScreenshotImage = try .init(png: result.data)

        #expect(decoded.width == result.width)
        #expect(decoded.height == result.height)
        #expect(result.bytes == result.data.count)
    }

    @Test
    func `jpeg is smaller than png for a busy image`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 300, height: 600, noisy: true))

        let png: ScreenshotResult = try image.render(maxSize: 0)
        let jpeg: ScreenshotResult = try image.render(maxSize: 0, format: .jpeg(quality: 60))

        #expect(jpeg.bytes < png.bytes)
        #expect(jpeg.data.starts(with: [0xFF, 0xD8]))
        #expect(png.data.starts(with: [0x89, 0x50, 0x4E, 0x47]))
    }

    @Test
    func `lower jpeg quality gives a smaller file`() throws {
        let image: ScreenshotImage = try .init(png: ScreenshotImage.mockPNG(width: 300, height: 600, noisy: true))

        let high: ScreenshotResult = try image.render(maxSize: 0, format: .jpeg(quality: 95))
        let low: ScreenshotResult = try image.render(maxSize: 0, format: .jpeg(quality: 20))

        #expect(low.bytes < high.bytes)
    }
}
