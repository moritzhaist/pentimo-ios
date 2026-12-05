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
    /// Experimental: the reference on the left of a divider the user drags, the live image on the right.
    case wipe
    /// Experimental: the reference appears and disappears by itself, so differences catch the eye.
    case blink
    /// Experimental: the difference of both images; whatever already matches turns dark.
    case difference

    var id: Self { self }

    /// Styles still being tried out; they may be removed again.
    var isExperimental: Bool {
        switch self {
        case .photo, .edges: false
        case .wipe, .blink, .difference: true
        }
    }

    /// Whether the opacity slider applies; the experimental styles always show the reference fully.
    var usesOpacity: Bool {
        !isExperimental
    }

    var title: LocalizedStringResource {
        switch self {
        case .photo: "Photo"
        case .edges: "Outlines"
        case .wipe: "Wipe"
        case .blink: "Blink"
        case .difference: "Difference"
        }
    }

    var symbolName: String {
        switch self {
        case .photo: "photo"
        case .edges: "mountain.2"
        case .wipe: "rectangle.split.2x1"
        case .blink: "arrow.left.arrow.right"
        case .difference: "circle.lefthalf.filled"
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
    /// Where the divider of the wipe style is, 0…1 from the left edge.
    var wipePosition = 0.5

    /// How long the blink style shows and hides the reference.
    private static let blinkInterval = 0.8

    var body: some View {
        GeometryReader { proxy in
            let isQuarterTurn = abs(placement.rotation.degrees).truncatingRemainder(dividingBy: 180) == 90
            let size = isQuarterTurn ? CGSize(width: proxy.size.height, height: proxy.size.width) : proxy.size
            content
                .frame(width: size.width, height: size.height)
                .rotationEffect(placement.rotation)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                .mask(alignment: .leading) {
                    // The wipe keeps only the part left of the divider, measured on the screen.
                    Rectangle()
                        .frame(width: style == .wipe ? proxy.size.width * wipePosition : proxy.size.width)
                }
        }
        .clipped()
        .modifier(BlinkModifier(isActive: style == .blink, interval: Self.blinkInterval))
        .opacity(opacity)
        .blendMode(style == .difference ? .difference : .normal)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var content: some View {
        let picture = Image(uiImage: image).resizable()
        switch style {
        case .photo, .wipe, .blink, .difference:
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

/// Shows and hides the content in a steady rhythm, with a short fade.
private struct BlinkModifier: ViewModifier {
    let isActive: Bool
    let interval: Double

    func body(content: Content) -> some View {
        if isActive {
            TimelineView(.periodic(from: .now, by: interval)) { context in
                let isVisible = Int(context.date.timeIntervalSinceReferenceDate / interval).isMultiple(of: 2)
                content
                    .opacity(isVisible ? 1 : 0)
                    .animation(.easeInOut(duration: 0.15), value: isVisible)
            }
        } else {
            content
        }
    }
}

/// The divider of the wipe style: a thin line with a handle to drag it sideways.
struct WipeHandle: View {
    @Binding var position: Double
    let iconRotation: Angle

    var body: some View {
        GeometryReader { proxy in
            let x = proxy.size.width * position
            ZStack {
                Rectangle()
                    .fill(.white)
                    .frame(width: 1.5)
                    .shadow(color: .black.opacity(0.5), radius: 1)
                    .allowsHitTesting(false)
                Image(systemName: "arrow.left.and.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .rotationEffect(iconRotation)
                    .frame(width: 36, height: 36)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .contentShape(.circle.inset(by: -8))
                    // Below the middle, where the level is.
                    .offset(y: proxy.size.height * 0.22)
                    .gesture(
                        DragGesture(coordinateSpace: .named(Self.space))
                            .onChanged { value in
                                position = min(max(value.location.x / max(proxy.size.width, 1), 0), 1)
                            }
                    )
            }
            .frame(height: proxy.size.height)
            .position(x: x, y: proxy.size.height / 2)
        }
        .coordinateSpace(.named(Self.space))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Wipe Divider")
        .accessibilityValue(Text(position, format: .percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: position = min(position + 0.1, 1)
            case .decrement: position = max(position - 0.1, 0)
            @unknown default: break
            }
        }
    }

    private static let space = "wipe"
}
