import SwiftUI

/// The reference controls at the right edge of the camera image: hide, outline mode and opacity.
///
/// They sit at the edge, like the exposure control of the system Camera app, so they stay clear
/// of pinching in the middle of the image and of the zoom buttons below it.
struct ReferenceTools: View {
    @Bindable var viewModel: CameraViewModel
    let iconRotation: Angle

    var body: some View {
        VStack(spacing: Theme.spacing) {
            Button {
                viewModel.toggleOverlayVisibility()
            } label: {
                Image(systemName: viewModel.isOverlayHidden ? "eye.slash" : "eye")
                    .rotationEffect(iconRotation)
                    .frame(width: 22, height: 22)
            }
            .tint(.white)
            .accessibilityLabel(viewModel.isOverlayHidden ? Text("Show Reference") : Text("Hide Reference"))

            Button {
                Task { await viewModel.toggleOverlayStyle() }
            } label: {
                // Mountain outlines read as "contours of the scene"; the tint shows whether the mode is on.
                Image(systemName: "mountain.2")
                    .rotationEffect(iconRotation)
                    .frame(width: 22, height: 22)
            }
            .tint(viewModel.overlayStyle == .edges ? Color.accentColor : .white)
            .accessibilityLabel("Outline Mode")
            .accessibilityValue(viewModel.overlayStyle == .edges ? Text("On") : Text("Off"))

            VerticalOpacitySlider(opacity: $viewModel.overlayOpacity)
                .disabled(viewModel.isOverlayHidden)
                .opacity(viewModel.isOverlayHidden ? 0.5 : 1)
        }
        .font(.body)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .animation(.snappy, value: iconRotation)
    }
}

/// An upright slider for the opacity of the reference: up is more visible.
struct VerticalOpacitySlider: View {
    @Binding var opacity: Double
    private let length: CGFloat = 150

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "circle.fill")
                .accessibilityHidden(true)
            Slider(value: $opacity, in: 0...1)
                .tint(.accentColor)
                .frame(width: length)
                .rotationEffect(.degrees(-90))
                .frame(width: 28, height: length)
                .accessibilityLabel("Reference Opacity")
                .accessibilityValue(Text(opacity, format: .percent.precision(.fractionLength(0))))
            Image(systemName: "circle.dotted")
                .accessibilityHidden(true)
        }
        .font(.caption2)
        .foregroundStyle(.white.opacity(0.8))
        .padding(.vertical, 12)
        .frame(width: 44)
        .glassEffect(.regular, in: .capsule)
    }
}
