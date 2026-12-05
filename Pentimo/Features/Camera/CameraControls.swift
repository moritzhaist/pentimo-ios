import SwiftUI

/// Tools at the top of the camera screen: flash, grid, the active series and the series overview.
struct CameraTopBar: View {
    let viewModel: CameraViewModel
    let iconRotation: Angle
    var openSeries: () -> Void = {}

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
            Button(action: openSeries) {
                Label {
                    Text("Series")
                } icon: {
                    Image(systemName: "square.stack.3d.up")
                        .rotationEffect(iconRotation)
                }
                .labelStyle(.titleAndIcon)
                .font(.footnote.weight(.semibold))
                .frame(height: 24)
            }
            .tint(.white)
            .buttonBorderShape(.capsule)
            .accessibilityIdentifier("openSeries")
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

/// Zoom, last photo, shutter and reference at the bottom of the camera screen.
struct CameraBottomBar: View {
    let viewModel: CameraViewModel
    let iconRotation: Angle
    var pickReference: () -> Void = {}
    var pickSeriesReference: () -> Void = {}
    var onThumbnailTap: () -> Void = {}

    var body: some View {
        VStack(spacing: Theme.spacing * 1.5) {
            ZoomControl(viewModel: viewModel, iconRotation: iconRotation)
            HStack {
                thumbnail
                Spacer()
                ShutterButton(isBusy: viewModel.isCapturing) {
                    Task { await viewModel.capture() }
                }
                .disabled(viewModel.status != .running)
                Spacer()
                ReferenceMenu(
                    viewModel: viewModel,
                    iconRotation: iconRotation,
                    pickReference: pickReference,
                    pickSeriesReference: pickSeriesReference
                )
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
        .disabled(viewModel.lastPhotoThumbnail == nil)
        .accessibilityLabel("Last Photo")
        .accessibilityIdentifier("lastPhoto")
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

/// The button next to the shutter for choosing or removing the reference photo.
struct ReferenceMenu: View {
    let viewModel: CameraViewModel
    let iconRotation: Angle
    let pickReference: () -> Void
    var pickSeriesReference: () -> Void = {}

    var body: some View {
        Menu {
            Button("Choose from Library", systemImage: "photo.on.rectangle", action: pickReference)
            if viewModel.canUseLastPhoto {
                Button("Use Last Photo", systemImage: "clock.arrow.circlepath") {
                    Task { await viewModel.useLastPhotoAsReference() }
                }
            }
            if !viewModel.seriesLibrary.series.isEmpty {
                Button("From Series…", systemImage: "square.stack.3d.up", action: pickSeriesReference)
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
