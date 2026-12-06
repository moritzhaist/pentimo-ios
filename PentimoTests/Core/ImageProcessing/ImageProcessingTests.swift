@testable import Pentimo
import Testing
import UIKit

@Suite("ImageProcessing")
struct ImageProcessingTests {
    /// A square on a background: its outline is the only edge.
    private func squareImage(background: UIColor = .black, square: UIColor = .white) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200)).image { context in
            background.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
            square.setFill()
            context.fill(CGRect(x: 50, y: 50, width: 100, height: 100))
        }
    }

    @Test("Edge image keeps outlines and makes flat areas transparent")
    func edgeImageHasOutlinesOnly() async throws {
        let edges = try #require(await ImageProcessing.edgeImage(from: squareImage()))
        let alpha = try #require(AlphaSampler(edges))
        let scale = Double(alpha.width) / 200

        #expect(alpha.maxValue(xRange: Int(45 * scale)...Int(55 * scale), y: Int(100 * scale)) > 100, "edge of the square")
        #expect(alpha.value(x: Int(100 * scale), y: Int(100 * scale)) < 30, "inside the square")
        #expect(alpha.value(x: Int(10 * scale), y: Int(10 * scale)) < 30, "background")
    }

    @Test("Low-contrast outlines are still clearly visible")
    func lowContrastEdges() async throws {
        let image = squareImage(background: .systemTeal, square: .systemGreen)
        let edges = try #require(await ImageProcessing.edgeImage(from: image))
        let alpha = try #require(AlphaSampler(edges))
        let scale = Double(alpha.width) / 200

        let value = alpha.maxValue(xRange: Int(45 * scale)...Int(55 * scale), y: Int(100 * scale))
        #expect(value > 150, "alpha at the edge: \(value)")
    }

    @Test("Large images are scaled down, small ones kept")
    func downscale() async {
        let large = UIGraphicsImageRenderer(size: CGSize(width: 4000, height: 3000), format: .init(for: .init(displayScale: 1)))
            .image { _ in }
        let result = await ImageProcessing.downscale(large, maxPixelSize: 1000)

        #expect(max(result.size.width * result.scale, result.size.height * result.scale) <= 1000)
        let small = squareImage()
        #expect(await ImageProcessing.downscale(small, maxPixelSize: 1000) === small)
    }
}

/// Reads the alpha channel of an image.
private struct AlphaSampler {
    let width: Int
    let height: Int
    private let bytes: [UInt8]

    init?(_ image: UIImage) {
        guard let cgImage = image.cgImage else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        self.width = width
        self.height = height
        var bytes = [UInt8](repeating: 0, count: width * height)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
            ) else { return false }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.bytes = bytes
    }

    func value(x: Int, y: Int) -> UInt8 {
        bytes[y * width + x]
    }

    /// The strongest alpha along a short horizontal line, so a line shifted by a pixel still counts.
    func maxValue(xRange: ClosedRange<Int>, y: Int) -> UInt8 {
        xRange.map { value(x: $0, y: y) }.max() ?? 0
    }
}
