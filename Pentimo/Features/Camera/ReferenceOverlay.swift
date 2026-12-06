import SwiftUI
import UIKit

/// The earlier photo that lies over the live camera image.
struct ReferencePhoto: Identifiable {
    let id = UUID()
    /// The photo, downscaled for display.
    let image: UIImage
    /// The photo's identifier in the photo library, if it came from there.
    let assetIdentifier: String?
}

/// How the reference is drawn over the camera image.
enum OverlayStyle: Equatable, CaseIterable, Identifiable {
    /// The photo itself, semi-transparent.
    case photo
    /// Only the outlines of the photo; easier to read when the scene changed a lot.
    case edges

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .photo: "Photo"
        case .edges: "Outlines"
        }
    }

    var symbolName: String {
        switch self {
        case .photo: "photo"
        case .edges: "mountain.2"
        }
    }
}

/// Where and how the reference is placed over the 3:4 camera image.
struct OverlayPlacement: Equatable {
    /// A hint shown when the reference cannot match the camera image exactly.
    enum Hint: Equatable {
        /// The reference is a landscape photo, but the iPhone is held upright.
        case turnToLandscape
        /// The reference is a portrait photo, but the iPhone is held sideways.
        case turnToPortrait
        /// The reference has another aspect ratio than 4:3 (for example 16:9 or square).
        case differentAspectRatio

        var message: LocalizedStringResource {
            switch self {
            case .turnToLandscape: "Turn your iPhone sideways for this photo"
            case .turnToPortrait: "Hold your iPhone upright for this photo"
            case .differentAspectRatio: "The photo has a different aspect ratio and is shown in full"
            }
        }
    }

    /// The rotation that matches the reference to how the iPhone is held.
    let rotation: Angle
    /// `true` when the reference covers the camera image exactly; otherwise it is shown in full (letterboxed).
    let fillsFrame: Bool
    let hint: Hint?

    /// Aspect ratios within this tolerance of 4:3 count as matching.
    private static let tolerance = 0.03

    /// Calculates the placement of a reference image.
    /// - Parameters:
    ///   - imageSize: The size of the reference image, already upright.
    ///   - holding: How the iPhone is held right now.
    static func placement(imageSize: CGSize, holding: HoldingOrientation) -> OverlayPlacement {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return OverlayPlacement(rotation: .zero, fillsFrame: false, hint: nil)
        }
        let isLandscapeImage = imageSize.width > imageSize.height
        let ratio = max(imageSize.width, imageSize.height) / min(imageSize.width, imageSize.height)
        let isFourToThree = abs(ratio - 4.0 / 3.0) < tolerance

        // A landscape photo lines up with the camera only when the iPhone is held sideways, and vice versa.
        if isLandscapeImage != holding.isLandscape, ratio > 1 + tolerance {
            return OverlayPlacement(
                rotation: isLandscapeImage ? .zero : holding.uprightRotation,
                fillsFrame: false,
                hint: isLandscapeImage ? .turnToLandscape : .turnToPortrait
            )
        }
        return OverlayPlacement(
            rotation: holding.uprightRotation,
            fillsFrame: isFourToThree,
            hint: isFourToThree ? nil : .differentAspectRatio
        )
    }
}

/// Draws the reference over the camera image.
struct ReferenceOverlayView: View {
    let image: UIImage
    let style: OverlayStyle
    let opacity: Double
    let placement: OverlayPlacement

    var body: some View {
        GeometryReader { proxy in
            let isQuarterTurn = abs(placement.rotation.degrees).truncatingRemainder(dividingBy: 180) == 90
            let size = isQuarterTurn ? CGSize(width: proxy.size.height, height: proxy.size.width) : proxy.size
            content
                .frame(width: size.width, height: size.height)
                .rotationEffect(placement.rotation)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .clipped()
        .opacity(opacity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        let picture = Image(uiImage: image).resizable()
        switch style {
        case .photo:
            picture.aspectRatio(contentMode: placement.fillsFrame ? .fill : .fit)
        case .edges:
            picture
                .renderingMode(.template)
                .aspectRatio(contentMode: placement.fillsFrame ? .fill : .fit)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.6), radius: 1)
        }
    }
}
