import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// Image work that is too heavy for the main thread: decoding, downscaling and edge detection.
nonisolated enum ImageProcessing {
    /// Largest side, in pixels, of reference images kept in memory.
    static let referenceMaxPixelSize: CGFloat = 2048

    private static let context = CIContext(options: [.cacheIntermediates: false])

    /// Decodes image data and scales it down so the longest side is at most `maxPixelSize`.
    @concurrent
    static func decodeImage(_ data: Data, maxPixelSize: CGFloat = referenceMaxPixelSize) async -> UIImage? {
        guard let image = UIImage(data: data) else { return nil }
        return downscaled(image, maxPixelSize: maxPixelSize)
    }

    /// Scales an image down so the longest side is at most `maxPixelSize`; smaller images are returned unchanged.
    @concurrent
    static func downscale(_ image: UIImage, maxPixelSize: CGFloat = referenceMaxPixelSize) async -> UIImage {
        downscaled(image, maxPixelSize: maxPixelSize)
    }

    /// Turns a photo into white outlines on a transparent background, for the edge overlay.
    ///
    /// Steps: a slight blur against noise, edge detection per colour channel, a strong gain so that
    /// faint edges become visible, and finally brightness becomes transparency, so only the lines remain.
    @concurrent
    static func edgeImage(from image: UIImage) async -> UIImage? {
        let source = downscaled(image, maxPixelSize: 1200)
        guard let input = CIImage(image: source)?.oriented(source.imageOrientation.cgOrientation) else { return nil }

        // Edges are detected per colour channel, so a border between two colours of equal
        // brightness (green meadow, blue sky) is still found.
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = input.clampedToExtent()
        blur.radius = 1.2

        let edges = CIFilter.edges()
        edges.inputImage = blur.outputImage?.cropped(to: input.extent)
        edges.intensity = 6

        let gain: CGFloat = 4
        let boost = CIFilter.colorMatrix()
        boost.inputImage = edges.outputImage
        boost.rVector = CIVector(x: gain, y: 0, z: 0, w: 0)
        boost.gVector = CIVector(x: 0, y: gain, z: 0, w: 0)
        boost.bVector = CIVector(x: 0, y: 0, z: gain, w: 0)
        boost.biasVector = CIVector(x: -0.05, y: -0.05, z: -0.05, w: 0)

        // The brightest channel decides how strong an edge is.
        let strongest = CIFilter.maximumComponent()
        strongest.inputImage = boost.outputImage

        let alpha = CIFilter.maskToAlpha()
        alpha.inputImage = strongest.outputImage

        guard let output = alpha.outputImage?.cropped(to: input.extent),
              let cgImage = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func downscaled(_ image: UIImage, maxPixelSize: CGFloat) -> UIImage {
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        let longest = max(pixelSize.width, pixelSize.height)
        guard longest > maxPixelSize else { return image }
        let factor = maxPixelSize / longest
        let target = CGSize(width: (pixelSize.width * factor).rounded(), height: (pixelSize.height * factor).rounded())
        return image.preparingThumbnail(of: target) ?? image
    }
}

private extension UIImage.Orientation {
    /// The matching Core Graphics orientation.
    nonisolated var cgOrientation: CGImagePropertyOrientation {
        switch self {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
