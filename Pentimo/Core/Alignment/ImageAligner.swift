import CoreGraphics
import Foundation
import Vision

/// A small grayscale image for comparing the camera image with the reference.
nonisolated struct GrayImage: Sendable {
    let width: Int
    let height: Int
    /// Brightness 0…1, row by row from the top.
    var pixels: [Float]

    init(width: Int, height: Int, pixels: [Float]) {
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// Draws an image into a grayscale buffer of the given size (stretched to fill it).
    init?(_ image: CGImage, width: Int, height: Int) {
        var bytes = [UInt8](repeating: 0, count: width * height)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.init(width: width, height: height, pixels: bytes.map { Float($0) / 255 })
    }

    subscript(x: Int, y: Int) -> Float {
        pixels[y * width + x]
    }

    /// The image zoomed around its centre: above 1 shows a smaller part bigger, below 1 shrinks it
    /// (the border is filled with the mean brightness).
    func zoomed(by scale: Double) -> GrayImage {
        guard scale != 1 else { return self }
        let mean = pixels.reduce(0, +) / Float(max(pixels.count, 1))
        var result = [Float](repeating: mean, count: pixels.count)
        let centerX = Double(width - 1) / 2
        let centerY = Double(height - 1) / 2
        for y in 0..<height {
            let sourceY = (Double(y) - centerY) / scale + centerY
            guard sourceY >= 0, sourceY <= Double(height - 1) else { continue }
            let row0 = Int(sourceY)
            let row1 = min(row0 + 1, height - 1)
            let rowWeight = Float(sourceY - Double(row0))
            for x in 0..<width {
                let sourceX = (Double(x) - centerX) / scale + centerX
                guard sourceX >= 0, sourceX <= Double(width - 1) else { continue }
                let col0 = Int(sourceX)
                let col1 = min(col0 + 1, width - 1)
                let colWeight = Float(sourceX - Double(col0))
                let top = self[col0, row0] * (1 - colWeight) + self[col1, row0] * colWeight
                let bottom = self[col0, row1] * (1 - colWeight) + self[col1, row1] * colWeight
                result[y * width + x] = top * (1 - rowWeight) + bottom * rowWeight
            }
        }
        return GrayImage(width: width, height: height, pixels: result)
    }

    /// How strongly the brightness changes at each pixel: outlines, which survive changes of light and season
    /// better than the brightness itself.
    func gradientMagnitude() -> GrayImage {
        var result = [Float](repeating: 0, count: pixels.count)
        guard width > 2, height > 2 else { return GrayImage(width: width, height: height, pixels: result) }
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                let horizontal = self[x + 1, y] - self[x - 1, y]
                let vertical = self[x, y + 1] - self[x, y - 1]
                result[y * width + x] = abs(horizontal) + abs(vertical)
            }
        }
        return GrayImage(width: width, height: height, pixels: result)
    }

    /// The outlines of the image: gradient strength, squeezed so that weak and strong edges count
    /// about the same. A change of contrast (sun or clouds, summer or winter) then hardly matters.
    func outlines() -> GrayImage {
        var edges = gradientMagnitude()
        edges.pixels = edges.pixels.map { min($0 * Self.edgeGain, 1) }
        return edges
    }

    /// Gradient strength at which an edge counts as fully visible.
    private static let edgeGain: Float = 6

        func cgImage() -> CGImage? {
        let bytes = pixels.map { UInt8(min(max($0, 0), 1) * 255) }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 8,
            bytesPerRow: width,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}

/// Where the reference appears in the camera image right now.
nonisolated struct AlignmentEstimate: Equatable, Sendable {
    /// How far the reference's content is shifted in the camera image, as a fraction of the image size;
    /// x to the right, y down. (0.1, 0) means the scene appears a tenth of the width further right.
    var offset: CGVector
    /// How big the reference's content appears in the camera image: below 1 it looks smaller (too far away).
    var scale: Double
    /// How well both images agree once shifted and scaled, 0…1; low values mean the scene was not recognised.
    var similarity: Double
}

/// Compares the camera image with the reference and finds how the camera must move.
///
/// Vision's image registration finds the shift between both images. It cannot measure a change of size,
/// so the reference is tried at a few sizes and the size whose outlines agree best wins.
nonisolated enum ImageAligner {
    /// Size of the images compared, portrait 3:4. Small enough to take a few milliseconds.
    static let analysisWidth = 120
    static let analysisHeight = 160

    /// The sizes tried, from "much too far" to "much too close".
    static let candidateScales: [Double] = [0.7, 0.78, 0.86, 0.93, 1, 1.08, 1.17, 1.28, 1.42]

    static func estimate(reference: GrayImage, live: GrayImage) -> AlignmentEstimate? {
        guard reference.width == live.width, reference.height == live.height else { return nil }
        // Both images are compared by their outlines, not their brightness: colours change with light and
        // season (green meadow, white snow), the shapes of the scene much less.
        let liveEdges = live.outlines()
        guard let liveImage = liveEdges.cgImage() else { return nil }
        var best: AlignmentEstimate?
        for scale in candidateScales {
            let scaledEdges = reference.zoomed(by: scale).outlines()
            guard let target = scaledEdges.cgImage(),
                  let shift = translation(from: target, to: liveImage) else { continue }
            let similarity = correlation(scaledEdges, liveEdges, shiftX: shift.dx, shiftY: shift.dy)
            if similarity > (best?.similarity ?? -1) {
                best = AlignmentEstimate(
                    offset: CGVector(dx: shift.dx / Double(live.width), dy: shift.dy / Double(live.height)),
                    scale: scale,
                    similarity: similarity
                )
            }
        }
        return best
    }

    /// The shift, in pixels (x right, y down), at which the content of `target` appears in `image`.
    private static func translation(from target: CGImage, to image: CGImage) -> CGVector? {
        let request = VNTranslationalImageRegistrationRequest(targetedCGImage: target)
        do {
            try VNImageRequestHandler(cgImage: image).perform([request])
        } catch {
            return nil
        }
        guard let transform = request.results?.first?.alignmentTransform else { return nil }
        // Vision measures y upwards.
        return CGVector(dx: transform.tx, dy: -transform.ty)
    }

    /// Normalised cross-correlation of two images where `live(x, y)` is compared with
    /// `reference(x − shiftX, y − shiftY)`, over the part where both overlap; −1…1.
    static func correlation(_ reference: GrayImage, _ live: GrayImage, shiftX: Double, shiftY: Double) -> Double {
        let shiftCols = Int(shiftX.rounded())
        let shiftRows = Int(shiftY.rounded())
        let xRange = max(1, shiftCols + 1)..<min(live.width - 1, reference.width - 1 + shiftCols)
        let yRange = max(1, shiftRows + 1)..<min(live.height - 1, reference.height - 1 + shiftRows)
        guard xRange.count > live.width / 4, yRange.count > live.height / 4 else { return 0 }
        var sumA: Double = 0, sumB: Double = 0, sumAA: Double = 0, sumBB: Double = 0, sumAB: Double = 0
        for y in yRange {
            for x in xRange {
                let first = Double(reference[x - shiftCols, y - shiftRows])
                let second = Double(live[x, y])
                sumA += first
                sumB += second
                sumAA += first * first
                sumBB += second * second
                sumAB += first * second
            }
        }
        let count = Double(xRange.count * yRange.count)
        let covariance = sumAB - sumA * sumB / count
        let variance = (sumAA - sumA * sumA / count) * (sumBB - sumB * sumB / count)
        guard variance > 1e-9 else { return 0 }
        return covariance / variance.squareRoot()
    }
}
