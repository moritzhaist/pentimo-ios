import SwiftUI

/// A small capsule at the top of the camera image that says how to move to line up with the reference,
/// and how well it matches already. When it matches, it turns green and the iPhone taps.
struct AlignmentGuideView: View {
    let guidance: AlignmentGuidance
    /// Keeps the capsule upright to the user when the iPhone is held sideways.
    let iconRotation: Angle

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbolName)
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(guidance.isAligned ? .green : .white)
            Text(message)
                .foregroundStyle(guidance.hint == .notFound ? .secondary : .primary)
            if let match = guidance.match {
                Text(match, format: .percent.precision(.fractionLength(0)))
                    .monospacedDigit()
                    .foregroundStyle(guidance.isAligned ? .green : .secondary)
                    .contentTransition(.numericText(value: match))
            }
        }
        .font(.footnote.weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
        .rotationEffect(iconRotation)
        .animation(.snappy, value: guidance)
        .sensoryFeedback(.success, trigger: guidance.isAligned) { _, aligned in aligned }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("alignmentGuide")
    }

    private var symbolName: String {
        switch guidance.hint {
        case .left: "arrow.left"
        case .right: "arrow.right"
        case .higher: "arrow.up"
        case .lower: "arrow.down"
        case .closer: "arrow.up.left.and.arrow.down.right"
        case .farther: "arrow.down.right.and.arrow.up.left"
        case .aligned: "checkmark"
        case .notFound: "viewfinder"
        }
    }

    private var message: LocalizedStringResource {
        switch guidance.hint {
        case .left: "Further left"
        case .right: "Further right"
        case .higher: "Higher"
        case .lower: "Lower"
        case .closer: "Closer"
        case .farther: "Farther away"
        case .aligned: "Lined up"
        case .notFound: "Looking for the scene"
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        AlignmentGuideView(
            guidance: AlignmentGuidance(
                estimate: AlignmentEstimate(offset: CGVector(dx: 0.12, dy: 0.02), scale: 1, similarity: 0.6),
                uprightRotation: 0
            ),
            iconRotation: .zero
        )
        AlignmentGuideView(
            guidance: AlignmentGuidance(
                estimate: AlignmentEstimate(offset: .zero, scale: 1, similarity: 0.8),
                uprightRotation: 0
            ),
            iconRotation: .zero
        )
    }
    .padding()
    .background(.gray)
    .environment(\.colorScheme, .dark)
}
