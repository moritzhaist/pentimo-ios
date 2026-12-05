import CoreGraphics
@testable import Pentimo
import Testing
import UIKit

@Suite("ImageAligner")
struct ImageAlignerTests {
    /// A scene full of coloured blocks, shifted and scaled around its centre like a camera that moved.
    static func scene(shift: CGPoint = .zero, scale: CGFloat = 1, seed: UInt64 = 42) -> GrayImage {
        let size = CGSize(width: 240, height: 320)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            let drawing = context.cgContext
            UIColor.gray.setFill()
            drawing.fill(CGRect(origin: .zero, size: size))
            drawing.translateBy(x: size.width / 2 + shift.x, y: size.height / 2 + shift.y)
            drawing.scaleBy(x: scale, y: scale)
            drawing.translateBy(x: -size.width / 2, y: -size.height / 2)
            var state = seed
            func next() -> CGFloat {
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return CGFloat(state >> 33) / CGFloat(UInt64(1) << 31)
            }
            for _ in 0..<160 {
                UIColor(hue: next(), saturation: 0.8, brightness: next(), alpha: 1).setFill()
                drawing.fill(CGRect(
                    x: next() * size.width * 1.4 - 40,
                    y: next() * size.height * 1.4 - 40,
                    width: 12 + next() * 50,
                    height: 12 + next() * 50
                ))
            }
        }
        // swiftlint:disable:next force_unwrapping
        return GrayImage(image.cgImage!, width: ImageAligner.analysisWidth, height: ImageAligner.analysisHeight)!
    }

    @Test("The same view matches without shift")
    func identical() throws {
        let estimate = try #require(ImageAligner.estimate(reference: Self.scene(), live: Self.scene()))

        #expect(abs(estimate.offset.dx) < 0.02)
        #expect(abs(estimate.offset.dy) < 0.02)
        #expect(estimate.scale == 1)
        #expect(estimate.similarity > 0.9)
    }

    @Test("A scene that appears further right and lower is found there")
    func shifted() throws {
        // 24 of 240 points to the right, 32 of 320 down: a tenth each way.
        let estimate = try #require(ImageAligner.estimate(reference: Self.scene(), live: Self.scene(shift: CGPoint(x: 24, y: 32))))

        #expect(abs(estimate.offset.dx - 0.1) < 0.02)
        #expect(abs(estimate.offset.dy - 0.1) < 0.02)
        #expect(estimate.scale == 1)
    }

    @Test("A scene that appears smaller is recognised as too far away", arguments: [0.78, 1.28])
    func scaled(scale: Double) throws {
        let estimate = try #require(ImageAligner.estimate(reference: Self.scene(), live: Self.scene(scale: scale)))

        #expect(abs(estimate.scale - scale) < 0.09)
        #expect(estimate.similarity > 0.5)
    }

    @Test("A different scene has a low similarity")
    func differentScene() throws {
        let estimate = try #require(ImageAligner.estimate(reference: Self.scene(), live: Self.scene(seed: 7)))

        #expect(estimate.similarity < 0.3)
    }

    @Test("The scene is recognised across seasons, when its colours change")
    func seasons() async throws {
        // The simulated camera changes sky, leaves and ground with every photo and drifts slightly.
        let camera = SimulatedCameraService()
        var images: [GrayImage] = []
        for _ in 0..<4 {
            let photo = try await camera.capturePhoto(flash: .off)
            let image = try #require(UIImage(data: photo.data)?.cgImage)
            images.append(try #require(GrayImage(image, width: ImageAligner.analysisWidth, height: ImageAligner.analysisHeight)))
        }

        for later in images.dropFirst() {
            let estimate = try #require(ImageAligner.estimate(reference: images[0], live: later))
            #expect(estimate.similarity > AlignmentGuidance.minimumSimilarity)
            #expect(abs(estimate.offset.dx) < 0.04)
            #expect(abs(estimate.offset.dy) < 0.04)
            #expect(estimate.scale == 1)
        }
    }
}
