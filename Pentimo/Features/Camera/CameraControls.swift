import SwiftUI

/// Tools at the top of the camera screen: flash.
struct CameraTopBar: View {
    let viewModel: CameraViewModel
    let iconRotation: Angle

    var body: some View {
        HStack {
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
            Spacer()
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
                Color.clear.frame(width: Theme.thumbnailSize, height: Theme.thumbnailSize)
            }
            .padding(.horizontal, 28)
        }
        .padding(.bottom, Theme.spacing)
        .animation(.snappy, value: iconRotation)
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

/// The round shutter button.
struct ShutterButton: View {
    let isBusy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(.white, lineWidth: 4)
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
