import CoreImage
import os
import SwiftUI

/// Receives the live camera image for analysis.
nonisolated protocol LiveFrameConsumer: AnyObject, Sendable {
    /// Called on a background queue for camera frames, upright as the portrait preview shows them.
    /// Implementations return quickly when they do not need the frame; while one call runs,
    /// further frames are dropped.
    func consume(_ image: CIImage)
}

/// Compares camera frames with the reference a few times per second, off the main thread.
///
/// Only one frame is analysed at a time and at most ``interval`` apart, which keeps the cost small:
/// each analysis works on images of 120 × 160 pixels.
nonisolated final class AlignmentAnalyzer: LiveFrameConsumer, @unchecked Sendable {
    private struct State {
        var reference: GrayImage?
        var generation = 0
        var lastRun: TimeInterval = 0
        var isBusy = false
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let onEstimate: @Sendable (AlignmentEstimate?, Int) -> Void

    /// Time between two analyses, in seconds.
    let interval: TimeInterval

    /// - Parameter onEstimate: Called on a background queue with each result and the generation of the
    ///   reference it belongs to; `nil` when the analysis failed.
    init(interval: TimeInterval = 0.4, onEstimate: @escaping @Sendable (AlignmentEstimate?, Int) -> Void) {
        self.interval = interval
        self.onEstimate = onEstimate
    }

    /// Sets the reference to compare with, already placed as on the screen; `nil` stops the analysis.
    /// - Returns: The generation of this reference, to ignore results that belong to an earlier one.
    @discardableResult
    func setReference(_ reference: GrayImage?) -> Int {
        state.withLock { state in
            state.reference = reference
            state.generation += 1
            return state.generation
        }
    }

    func consume(_ image: CIImage) {
        let now = ProcessInfo.processInfo.systemUptime
        let job: (GrayImage, Int)? = state.withLock { state in
            guard let reference = state.reference, !state.isBusy, now - state.lastRun >= interval else { return nil }
            state.isBusy = true
            state.lastRun = now
            return (reference, state.generation)
        }
        guard let (reference, generation) = job else { return }
        defer { state.withLock { $0.isBusy = false } }
        let estimate = grayImage(from: image).flatMap { ImageAligner.estimate(reference: reference, live: $0) }
        onEstimate(estimate, generation)
    }

    private func grayImage(from image: CIImage) -> GrayImage? {
        let extent = image.extent
        guard extent.width > 0, extent.height > 0 else { return nil }
        let width = CGFloat(ImageAligner.analysisWidth)
        let height = CGFloat(ImageAligner.analysisHeight)
        // Shrink first on the GPU, so only a tiny image comes back to the CPU.
        let small = image
            .transformed(by: CGAffineTransform(translationX: -extent.minX, y: -extent.minY))
            .transformed(by: CGAffineTransform(scaleX: width / extent.width, y: height / extent.height))
        guard let cgImage = context.createCGImage(small, from: CGRect(x: 0, y: 0, width: width, height: height)) else {
            return nil
        }
        return GrayImage(cgImage, width: ImageAligner.analysisWidth, height: ImageAligner.analysisHeight)
    }

    /// Draws the reference the way the overlay places it on the 3:4 camera image, as a small grayscale image.
    @concurrent
    static func analysisImage(of image: UIImage, rotation: Angle) async -> GrayImage? {
        let size = CGSize(width: ImageAligner.analysisWidth, height: ImageAligner.analysisHeight)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let isQuarterTurn = abs(rotation.degrees).truncatingRemainder(dividingBy: 180) == 90
        let frame = isQuarterTurn ? CGSize(width: size.height, height: size.width) : size
        let rendered = UIGraphicsImageRenderer(size: size, format: format).image { context in
            let drawing = context.cgContext
            drawing.translateBy(x: size.width / 2, y: size.height / 2)
            drawing.rotate(by: rotation.radians)
            // Aspect fill, as the overlay does.
            let factor = max(frame.width / image.size.width, frame.height / image.size.height)
            let drawn = CGSize(width: image.size.width * factor, height: image.size.height * factor)
            image.draw(in: CGRect(x: -drawn.width / 2, y: -drawn.height / 2, width: drawn.width, height: drawn.height))
        }
        guard let cgImage = rendered.cgImage else { return nil }
        return GrayImage(cgImage, width: ImageAligner.analysisWidth, height: ImageAligner.analysisHeight)
    }
}
