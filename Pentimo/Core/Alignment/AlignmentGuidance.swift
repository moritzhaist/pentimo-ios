import CoreGraphics
import Foundation

/// What the alignment guide tells the user: the one most useful correction and how well the images match.
nonisolated struct AlignmentGuidance: Equatable, Sendable {
    /// The correction to make next, from the user's point of view (left is the user's left, also sideways).
    enum Hint: Equatable, Sendable {
        case left, right, higher, lower
        case closer, farther
        /// Nothing left to correct.
        case aligned
        /// The reference scene is not in the camera image (or changed too much to be recognised).
        case notFound
    }

    let hint: Hint
    /// How well the camera image lines up with the reference, 0…1; `nil` when the scene was not found.
    let match: Double?

    var isAligned: Bool { hint == .aligned }

    /// Below this similarity of outlines, the scene counts as not found.
    static let minimumSimilarity = 0.25
    /// Within these limits nothing needs correcting: 3 % of the image, 4 % in size.
    static let offsetTolerance = 0.03
    static let scaleTolerance = 0.04
    /// The total deviation (offset fraction plus relative size) at which the match drops to 0 %.
    static let zeroMatchDeviation = 0.5

    /// Turns an estimate into guidance.
    /// - Parameter uprightRotation: The rotation that keeps text upright on the portrait-locked screen
    ///   (``HoldingOrientation/uprightRotation``), so "left" means the user's left when held sideways.
    init(estimate: AlignmentEstimate, uprightRotation: Double) {
        guard estimate.similarity >= Self.minimumSimilarity else {
            hint = .notFound
            match = nil
            return
        }
        // The content appears shifted by `offset`; the camera must follow it in the same direction.
        // Rotate the screen direction into the user's frame (screen y points down, positive angles turn clockwise).
        let angle = -uprightRotation * .pi / 180
        let sideways = estimate.offset.dx * cos(angle) - estimate.offset.dy * sin(angle)
        let downwards = estimate.offset.dx * sin(angle) + estimate.offset.dy * cos(angle)
        let sizeDeviation = log(estimate.scale)

        let deviation = (sideways * sideways + downwards * downwards).squareRoot() + abs(sizeDeviation)
        match = min(max(1 - deviation / Self.zeroMatchDeviation, 0), 1)

        let horizontal = abs(sideways) > Self.offsetTolerance ? abs(sideways) : 0
        let vertical = abs(downwards) > Self.offsetTolerance ? abs(downwards) : 0
        let size = abs(sizeDeviation) > Self.scaleTolerance ? abs(sizeDeviation) : 0
        if horizontal == 0, vertical == 0, size == 0 {
            hint = .aligned
        } else if size >= horizontal, size >= vertical {
            hint = sizeDeviation < 0 ? .closer : .farther
        } else if horizontal >= vertical {
            hint = sideways > 0 ? .right : .left
        } else {
            hint = downwards > 0 ? .lower : .higher
        }
    }
}

/// Smooths estimates over time, so the guide does not flicker between two hints.
nonisolated struct AlignmentSmoother: Sendable {
    private var offset: CGVector?
    private var logScale: Double = 0
    private var similarity: Double = 0

    /// How strongly a new estimate counts (0…1).
    var factor = 0.5

    mutating func add(_ estimate: AlignmentEstimate) -> AlignmentEstimate {
        guard let previous = offset else {
            offset = estimate.offset
            logScale = log(estimate.scale)
            similarity = estimate.similarity
            return estimate
        }
        let next = CGVector(
            dx: previous.dx + (estimate.offset.dx - previous.dx) * factor,
            dy: previous.dy + (estimate.offset.dy - previous.dy) * factor
        )
        offset = next
        logScale += (log(estimate.scale) - logScale) * factor
        similarity += (estimate.similarity - similarity) * factor
        return AlignmentEstimate(offset: next, scale: exp(logScale), similarity: similarity)
    }

    mutating func reset() {
        offset = nil
    }
}
