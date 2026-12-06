import CoreGraphics
import CoreImage
@testable import Pentimo
import Synchronization
import Testing

@Suite("AlignmentGuidance")
struct AlignmentGuidanceTests {
    private func guidance(
        right: Double = 0,
        down: Double = 0,
        scale: Double = 1,
        similarity: Double = 0.8,
        rotation: Double = 0
    ) -> AlignmentGuidance {
        AlignmentGuidance(
            estimate: AlignmentEstimate(offset: CGVector(dx: right, dy: down), scale: scale, similarity: similarity),
            uprightRotation: rotation
        )
    }

    @Test("A matching image is lined up at 100 %")
    func aligned() {
        let result = guidance()

        #expect(result.hint == .aligned)
        #expect(result.match == 1)
    }

    @Test("The camera follows the scene: further right when it appears on the right")
    func directions() {
        #expect(guidance(right: 0.1).hint == .right)
        #expect(guidance(right: -0.1).hint == .left)
        #expect(guidance(down: 0.1).hint == .lower)
        #expect(guidance(down: -0.1).hint == .higher)
    }

    @Test("A scene that looks too small asks to go closer, too big to step back")
    func distance() {
        #expect(guidance(scale: 0.8).hint == .closer)
        #expect(guidance(scale: 1.25).hint == .farther)
    }

    @Test("The largest correction comes first")
    func largestFirst() {
        #expect(guidance(right: 0.05, down: 0.2).hint == .lower)
        #expect(guidance(right: 0.05, scale: 0.7).hint == .closer)
    }

    @Test("Held sideways, directions are the user's")
    func sideways() {
        // Top of the iPhone to the left: the screen's bottom edge points to the user's right.
        #expect(guidance(down: 0.1, rotation: 90).hint == .right)
        #expect(guidance(right: 0.1, rotation: 90).hint == .higher)
        #expect(guidance(down: 0.1, rotation: -90).hint == .left)
    }

    @Test("Small deviations count as lined up, the match drops with the deviation")
    func tolerance() throws {
        #expect(guidance(right: 0.02, scale: 1.03).hint == .aligned)
        let match = try #require(guidance(right: 0.1).match)
        #expect(abs(match - 0.8) < 0.001)
    }

    @Test("An unrecognised scene has no match")
    func notFound() {
        let result = guidance(similarity: 0.1)

        #expect(result.hint == .notFound)
        #expect(result.match == nil)
    }

    @Test("Smoothing moves halfway towards each new estimate")
    func smoothing() {
        var smoother = AlignmentSmoother()
        _ = smoother.add(AlignmentEstimate(offset: .zero, scale: 1, similarity: 1))

        let result = smoother.add(AlignmentEstimate(offset: CGVector(dx: 0.2, dy: 0), scale: 1, similarity: 0))

        #expect(abs(result.offset.dx - 0.1) < 0.0001)
        #expect(abs(result.similarity - 0.5) < 0.0001)
    }
}

@Suite("AlignmentAnalyzer")
struct AlignmentAnalyzerTests {
    @Test("A frame of the reference scene is found in place")
    func analyzesFrame() async throws {
        let reference = ImageAlignerTests.scene()
        let estimates = AsyncStream.makeStream(of: AlignmentEstimate?.self)
        let analyzer = AlignmentAnalyzer(interval: 0) { estimate, _ in estimates.continuation.yield(estimate) }
        analyzer.setReference(reference)
        let frame = try #require(reference.cgImage())

        analyzer.consume(CIImage(cgImage: frame))

        var iterator = estimates.stream.makeAsyncIterator()
        let estimate = try #require(await iterator.next().flatMap { $0 })
        #expect(estimate.similarity > 0.8)
        #expect(abs(estimate.offset.dx) < 0.02)
    }

    @Test("Without a reference, frames are ignored")
    func noReference() {
        let calls = Mutex(0)
        let analyzer = AlignmentAnalyzer(interval: 0) { _, _ in calls.withLock { $0 += 1 } }

        analyzer.consume(CIImage(color: .gray).cropped(to: CGRect(x: 0, y: 0, width: 30, height: 40)))

        #expect(calls.withLock { $0 } == 0)
    }
}
