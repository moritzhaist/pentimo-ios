import SwiftUI

/// The lens buttons (0.5×, 1×, 2× …) above the shutter, like in the system Camera app.
///
/// Tapping a button switches lenses. Touching and holding one turns the row into a zoom dial
/// that follows the finger; the dial also appears while pinching the camera image.
struct ZoomControl: View {
    let viewModel: CameraViewModel
    let iconRotation: Angle
    /// Set when a hold turned into scrubbing, so the button's tap is not also applied.
    @State private var isScrubbing = false
    @State private var scrubStartFactor: Double?

    var body: some View {
        ZStack {
            lensButtons
                .opacity(viewModel.isZoomDialVisible ? 0 : 1)
            if viewModel.isZoomDialVisible {
                ZoomDial(viewModel: viewModel)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .frame(height: 56)
        .opacity(viewModel.zoomLevels.count > 1 ? 1 : 0)
        .animation(.snappy(duration: 0.25), value: viewModel.isZoomDialVisible)
        .sensoryFeedback(.selection, trigger: viewModel.currentLens)
    }

    private var lensButtons: some View {
        HStack(spacing: 2) {
            ForEach(viewModel.zoomLevels, id: \.self) { level in
                let isCurrent = level == viewModel.currentLens
                Button {
                    guard !isScrubbing else { return }
                    viewModel.selectZoom(level)
                } label: {
                    // The current lens shows the exact zoom, such as "1.4×".
                    Text(isCurrent ? "\(viewModel.currentZoom.label)×" : level.label)
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(isCurrent ? Color.yellow : .white)
                        .rotationEffect(iconRotation)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(.black.opacity(isCurrent ? 0.45 : 0.25)))
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Zoom \(level.label)×"))
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
            }
        }
        .padding(4)
        .glassEffect(.regular, in: .capsule)
        .simultaneousGesture(holdAndScrub)
        .accessibilityElement(children: .contain)
        .accessibilityAdjustableAction { direction in
            let step = direction == .increment ? 1.25 : 0.8
            viewModel.setZoomFactor(viewModel.currentZoom.displayFactor * step)
        }
    }

    /// Hold a lens button, then slide sideways to zoom freely.
    private var holdAndScrub: some Gesture {
        LongPressGesture(minimumDuration: 0.3)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                if scrubStartFactor == nil {
                    scrubStartFactor = viewModel.currentZoom.displayFactor
                    isScrubbing = true
                    viewModel.beginZoomAdjustment()
                }
                if let drag, let start = scrubStartFactor {
                    viewModel.setZoomFactor(ZoomDial.factor(from: start, dragging: drag.translation.width))
                }
            }
            .onEnded { _ in
                scrubStartFactor = nil
                viewModel.endZoomAdjustment()
                // The button's tap arrives right after the gesture ends; ignore it once.
                Task { isScrubbing = false }
            }
    }
}

/// A ruler of zoom factors that slides under a fixed marker, shown while pinching or scrubbing.
struct ZoomDial: View {
    let viewModel: CameraViewModel
    @State private var dragStartFactor: Double?

    /// Points the ruler moves for a zoom change by the factor e (about 2.7×).
    static let pointsPerStep: Double = 110

    /// The zoom after dragging the ruler sideways; dragging right zooms out, as the ruler moves with the finger.
    static func factor(from start: Double, dragging translation: CGFloat) -> Double {
        start * exp(-Double(translation) / pointsPerStep)
    }

    var body: some View {
        VStack(spacing: 2) {
            Text("\(viewModel.currentZoom.label)×")
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundStyle(.yellow)
                .contentTransition(.numericText(value: viewModel.currentZoom.displayFactor))
            ruler
                .frame(height: 34)
                .padding(.horizontal, 8)
                .glassEffect(.regular, in: .capsule)
                .overlay {
                    Capsule()
                        .fill(.yellow)
                        .frame(width: 2, height: 22)
                }
        }
        .padding(.horizontal, 24)
        .contentShape(.rect)
        .gesture(scrub)
        .accessibilityHidden(true)
    }

    private var ruler: some View {
        Canvas { context, size in
            let current = log(viewModel.currentZoom.displayFactor)
            let center = size.width / 2
            let lenses = Set(viewModel.zoomLevels.map(\.displayFactor))
            for factor in Self.tickFactors(in: viewModel.zoomRange) {
                let x = center + (log(factor) - current) * Self.pointsPerStep
                guard x > 4, x < size.width - 4 else { continue }
                // Fade the ticks towards the ends of the ruler.
                let fade = 1 - min(1, abs(x - center) / center) * 0.85
                let isLens = lenses.contains(factor)
                let isMajor = isLens || factor == factor.rounded()
                let height: CGFloat = isLens ? 14 : (isMajor ? 10 : 6)
                var tick = Path()
                tick.move(to: CGPoint(x: x, y: size.height / 2 - height / 2 + (isLens ? 5 : 0)))
                tick.addLine(to: CGPoint(x: x, y: size.height / 2 + height / 2 + (isLens ? 5 : 0)))
                context.stroke(tick, with: .color(.white.opacity((isMajor ? 0.9 : 0.5) * fade)), lineWidth: isLens ? 1.5 : 1)
                if isLens {
                    let label = Text(ZoomLevel(displayFactor: factor, deviceFactor: 1).label)
                        .font(.system(size: 9, weight: .semibold).monospacedDigit())
                        .foregroundStyle(.white.opacity(fade))
                    context.draw(label, at: CGPoint(x: x, y: 7))
                }
            }
        }
    }

    private var scrub: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if dragStartFactor == nil {
                    dragStartFactor = viewModel.currentZoom.displayFactor
                    viewModel.beginZoomAdjustment()
                }
                if let start = dragStartFactor {
                    viewModel.setZoomFactor(Self.factor(from: start, dragging: value.translation.width))
                }
            }
            .onEnded { _ in
                dragStartFactor = nil
                viewModel.endZoomAdjustment()
            }
    }

    /// Tick marks: every 0.1 up to 2×, every 0.5 up to 5×, then every whole step.
    private static func tickFactors(in range: ClosedRange<Double>) -> [Double] {
        var factors: [Double] = []
        var factor = (range.lowerBound * 10).rounded(.up) / 10
        while factor <= range.upperBound + 0.001 {
            factors.append((factor * 10).rounded() / 10)
            factor += factor < 2 ? 0.1 : (factor < 5 ? 0.5 : 1)
        }
        return factors
    }
}
