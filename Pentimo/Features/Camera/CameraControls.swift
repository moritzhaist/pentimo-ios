import SwiftUI

/// Tools at the top of the camera screen: flash, grid, and overlay style and visibility when a reference is shown.
struct CameraTopBar: View {
    let viewModel: CameraViewModel
    let iconRotation: Angle

    var body: some View {
        HStack(spacing: Theme.spacing) {
            if viewModel.hasFlash {
                Button {
                    viewModel.cycleFlashMode()
                } label: {
                    Image(systemName: flashSymbol)
                        .rotationEffect(iconRotation)
                        .frame(width: 24, height: 24)
                }
                .tint(viewModel.flashMode == .off ? .white : .yellow)
                .accessibilityLabel("Flash")
                .accessibilityValue(flashDescription)
            }
            Button {
                viewModel.toggleGrid()
            } label: {
                Image(systemName: "squareshape.split.3x3")
                    .rotationEffect(iconRotation)
                    .frame(width: 24, height: 24)
            }
            .tint(viewModel.isGridVisible ? .yellow : .white)
            .accessibilityLabel("Grid")
            .accessibilityValue(viewModel.isGridVisible ? Text("On") : Text("Off"))
            .accessibilityIdentifier("grid")
            Spacer()
            if let series = viewModel.activeSeries {
                ActiveSeriesChip(name: series.name, end: viewModel.endSeries)
            }
            Spacer()
            if viewModel.reference != nil {
                Button {
                    Task { await viewModel.toggleOverlayStyle() }
                } label: {
                    Image(systemName: viewModel.overlayStyle == .edges ? "scribble.variable" : "photo")
                        .rotationEffect(iconRotation)
                        .frame(width: 24, height: 24)
                }
                .tint(viewModel.overlayStyle == .edges ? Color.accentColor : .white)
                .accessibilityLabel("Outline Mode")
                .accessibilityValue(viewModel.overlayStyle == .edges ? Text("On") : Text("Off"))

                Button {
                    viewModel.toggleOverlayVisibility()
                } label: {
                    Image(systemName: viewModel.isOverlayHidden ? "eye.slash" : "eye")
                        .rotationEffect(iconRotation)
                        .frame(width: 24, height: 24)
                }
                .tint(.white)
                .accessibilityLabel(viewModel.isOverlayHidden ? Text("Show Reference") : Text("Hide Reference"))
            }
        }
        .font(.body)
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .padding(.horizontal)
        .padding(.top, 8)
        .frame(minHeight: Theme.toolButtonSize + 16)
        .animation(.snappy, value: iconRotation)
    }

    private var flashSymbol: String {
        switch viewModel.flashMode {
        case .off: "bolt.slash.fill"
        case .auto: "bolt.badge.automatic.fill"
        case .on: "bolt.fill"
        }
    }

    private var flashDescription: String {
        switch viewModel.flashMode {
        case .off: String(localized: "Off")
        case .auto: String(localized: "Automatic")
        case .on: String(localized: "On")
        }
    }
}

/// Zoom levels, shutter and last photo at the bottom of the camera screen.
struct CameraBottomBar: View {
    let viewModel: CameraViewModel
    let iconRotation: Angle
    var pickReference: () -> Void = {}
    var onThumbnailTap: () -> Void = {}

    var body: some View {
        VStack(spacing: Theme.spacing * 1.5) {
            ZoomControl(levels: viewModel.zoomLevels, current: viewModel.currentZoom, iconRotation: iconRotation) {
                viewModel.selectZoom($0)
            }
            HStack {
                thumbnail
                Spacer()
                ShutterButton(isBusy: viewModel.isCapturing) {
                    Task { await viewModel.capture() }
                }
                .disabled(viewModel.status != .running)
                Spacer()
                ReferenceMenu(viewModel: viewModel, iconRotation: iconRotation, pickReference: pickReference)
            }
            .padding(.horizontal, 28)
        }
        .padding(.bottom, Theme.spacing)
        .animation(.snappy, value: iconRotation)
        .animation(.snappy, value: viewModel.reference?.id)
    }

    private var thumbnail: some View {
        Button(action: onThumbnailTap) {
            Group {
                if let image = viewModel.lastPhotoThumbnail {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color.white.opacity(0.12)
                }
            }
            .frame(width: Theme.thumbnailSize, height: Theme.thumbnailSize)
            .clipShape(.rect(cornerRadius: 8))
            .rotationEffect(iconRotation)
        }
        .accessibilityLabel("Series")
    }
}

/// The round shutter button; the outer ring uses the petrol accent colour.
struct ShutterButton: View {
    let isBusy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(Color.accentColor, lineWidth: 4)
                Circle()
                    .fill(.white)
                    .padding(8)
                    .scaleEffect(isBusy ? 0.85 : 1)
            }
            .frame(width: Theme.shutterSize, height: Theme.shutterSize)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: isBusy) { _, busy in busy }
        .animation(.snappy(duration: 0.15), value: isBusy)
        .accessibilityLabel("Take Photo")
        .accessibilityIdentifier("shutter")
    }
}

/// The row of zoom buttons (0.5×, 1×, 2× …) above the shutter.
struct ZoomControl: View {
    let levels: [ZoomLevel]
    let current: ZoomLevel
    let iconRotation: Angle
    let select: (ZoomLevel) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(levels, id: \.self) { level in
                let isSelected = level == current
                Button {
                    select(level)
                } label: {
                    Text(isSelected ? "\(level.label)×" : level.label)
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(isSelected ? Color.yellow : .white)
                        .rotationEffect(iconRotation)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(.black.opacity(isSelected ? 0.45 : 0.25)))
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Zoom \(level.label)×"))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .glassEffect(.regular, in: .capsule)
        .opacity(levels.count > 1 ? 1 : 0)
    }
}

/// The button next to the shutter for choosing or removing the reference photo.
struct ReferenceMenu: View {
    let viewModel: CameraViewModel
    let iconRotation: Angle
    let pickReference: () -> Void

    var body: some View {
        Menu {
            Button("Choose from Library", systemImage: "photo.on.rectangle", action: pickReference)
            if viewModel.canUseLastPhoto {
                Button("Use Last Photo", systemImage: "clock.arrow.circlepath") {
                    Task { await viewModel.useLastPhotoAsReference() }
                }
            }
            if viewModel.reference != nil {
                Divider()
                Button("Remove Reference", systemImage: "xmark.circle", role: .destructive) {
                    viewModel.removeReference()
                }
            }
        } label: {
            Group {
                if let image = viewModel.reference?.image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: Theme.thumbnailSize, height: Theme.thumbnailSize)
                        .clipShape(.rect(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.accentColor, lineWidth: 2))
                } else {
                    Image(systemName: "square.2.layers.3d")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: Theme.thumbnailSize, height: Theme.thumbnailSize)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
            }
            .rotationEffect(iconRotation)
        }
        .accessibilityLabel("Reference Photo")
        .accessibilityIdentifier("referenceMenu")
    }
}

/// Slider for the opacity of the reference photo.
struct OpacitySlider: View {
    @Binding var opacity: Double

    var body: some View {
        HStack(spacing: Theme.spacing) {
            Image(systemName: "circle.dotted")
                .accessibilityHidden(true)
            Slider(value: $opacity, in: 0...1)
                .tint(.accentColor)
                .accessibilityLabel("Reference Opacity")
                .accessibilityValue(Text(opacity, format: .percent.precision(.fractionLength(0))))
            Image(systemName: "circle.fill")
                .accessibilityHidden(true)
        }
        .font(.footnote)
        .foregroundStyle(.white.opacity(0.8))
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 40)
    }
}

/// Shows which series the next photo is for; the button leaves the series.
struct ActiveSeriesChip: View {
    let name: String
    let end: () -> Void

    var body: some View {
        Button(action: end) {
            HStack(spacing: 6) {
                Image(systemName: "square.stack.3d.up.fill")
                    .foregroundStyle(Color.accentColor)
                Text(name)
                    .lineLimit(1)
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel(Text("Series \(name)"))
        .accessibilityHint("Double-tap to stop adding photos to this series.")
    }
}
