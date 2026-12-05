import SwiftUI

/// The reference controls at the right edge of the camera image: hide, overlay style and opacity.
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

            Menu {
                Picker("Overlay Style", selection: styleSelection) {
                    ForEach(OverlayStyle.allCases.filter { !$0.isExperimental }) { style in
                        Label { Text(style.title) } icon: { Image(systemName: style.symbolName) }
                            .tag(style)
                    }
                }
                .pickerStyle(.inline)
                Section("Experimental") {
                    Picker("Experimental Styles", selection: styleSelection) {
                        ForEach(OverlayStyle.allCases.filter(\.isExperimental)) { style in
                            Label { Text(style.title) } icon: { Image(systemName: style.symbolName) }
                                .tag(style)
                        }
                    }
                    .pickerStyle(.inline)
                }
                Section {
                    Toggle(isOn: guideSelection) {
                        Label("Alignment Guide", systemImage: "scope")
                    }
                }
            } label: {
                // The icon shows the current style; outlines read as "contours of the scene".
                Image(systemName: viewModel.overlayStyle.symbolName)
                    .rotationEffect(iconRotation)
                    .frame(width: 22, height: 22)
            }
            .tint(viewModel.overlayStyle == .photo ? .white : Color.accentColor)
            .accessibilityLabel("Overlay Style")
            .accessibilityValue(Text(viewModel.overlayStyle.title))
            .accessibilityIdentifier("overlayStyle")

            VerticalOpacitySlider(opacity: $viewModel.overlayOpacity)
                .disabled(isSliderDisabled)
                .opacity(isSliderDisabled ? 0.5 : 1)
        }
        .font(.body)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .animation(.snappy, value: iconRotation)
    }

    /// The slider has no effect while the reference is hidden or in a style that shows it fully.
    private var isSliderDisabled: Bool {
        viewModel.isOverlayHidden || !viewModel.overlayStyle.usesOpacity
    }

    private var guideSelection: Binding<Bool> {
        Binding(
            get: { viewModel.isAlignmentGuideEnabled },
            set: { _ in Task { await viewModel.toggleAlignmentGuide() } }
        )
    }

    private var styleSelection: Binding<OverlayStyle> {
        Binding(
            get: { viewModel.overlayStyle },
            set: { style in Task { await viewModel.setOverlayStyle(style) } }
        )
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
