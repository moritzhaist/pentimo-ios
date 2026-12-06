import CoreGraphics
@testable import Pentimo
import SwiftUI
import Testing

@Suite("OverlayPlacement")
struct OverlayPlacementTests {
    private let portrait = CGSize(width: 3000, height: 4000)
    private let landscape = CGSize(width: 4000, height: 3000)

    @Test("Portrait 4:3 photo held upright covers the camera image")
    func portraitMatches() {
        let placement = OverlayPlacement.placement(imageSize: portrait, holding: .portrait)

        #expect(placement == OverlayPlacement(rotation: .zero, fillsFrame: true, hint: nil))
    }

    @Test("Landscape photo held sideways is rotated to match", arguments: [
        (HoldingOrientation.landscapeLeft, 90.0),
        (HoldingOrientation.landscapeRight, -90.0),
    ])
    func landscapeMatches(holding: HoldingOrientation, degrees: Double) {
        let placement = OverlayPlacement.placement(imageSize: landscape, holding: holding)

        #expect(placement == OverlayPlacement(rotation: .degrees(degrees), fillsFrame: true, hint: nil))
    }

    @Test("Landscape photo held upright asks to turn the iPhone")
    func landscapeHeldUpright() {
        let placement = OverlayPlacement.placement(imageSize: landscape, holding: .portrait)

        #expect(placement.hint == .turnToLandscape)
        #expect(!placement.fillsFrame)
    }

    @Test("Portrait photo held sideways asks to hold upright")
    func portraitHeldSideways() {
        let placement = OverlayPlacement.placement(imageSize: portrait, holding: .landscapeLeft)

        #expect(placement.hint == .turnToPortrait)
    }

    @Test("16:9 and square photos are shown in full with a hint", arguments: [
        CGSize(width: 1080, height: 1920),
        CGSize(width: 2000, height: 2000),
    ])
    func otherAspectRatios(size: CGSize) {
        let placement = OverlayPlacement.placement(imageSize: size, holding: .portrait)

        #expect(placement.hint == .differentAspectRatio)
        #expect(!placement.fillsFrame)
    }
}
